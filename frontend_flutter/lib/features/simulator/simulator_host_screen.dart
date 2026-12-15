import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../trainee/post_run_screen.dart';
import 'control_state.dart';
import 'hud.dart';
import 'sim_asset_server.dart';
import 'sim_bridge.dart';
import 'sim_view.dart';
import 'voice_coach.dart';

/// S-05: landscape WebGL viewport with HUD and unified controls.
class SimulatorHostScreen extends ConsumerStatefulWidget {
  const SimulatorHostScreen({
    super.key,
    required this.scenario,
    required this.cameraMode,
    required this.timeOfDay,
    required this.npcDensity,
    this.trainingSessionId,
  });

  final SimScenarioModel scenario;
  final String cameraMode;
  final String timeOfDay;
  final String npcDensity;
  final int? trainingSessionId;

  @override
  ConsumerState<SimulatorHostScreen> createState() => _SimulatorHostScreenState();
}

class _SimulatorHostScreenState extends ConsumerState<SimulatorHostScreen> {
  final _controls = ControlState();
  final _focus = FocusNode();
  VoiceCoach? _coach;
  ScriptRunner? _run;
  Timer? _ticker;
  Timer? _messageTimer;
  StreamSubscription<AccelerometerEvent>? _tilt;
  Uri? _url;
  String? _error;
  TelemetryUpdate _telemetry = const TelemetryUpdate();
  SimEvent? _event;
  bool _saving = false;
  bool _completed = false;
  bool _allowPop = false;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _controls.cameraMode = widget.cameraMode;
    // A fixed orientation keeps the tilt direction consistent.
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (simulatorSupported) {
      _load();
      // About 30 control frames per second.
      _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) => _sendControls());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_coach == null && simulatorSupported) {
      _coach = VoiceCoach(context.lang)..init();
    }
  }

  Future<void> _load() async {
    try {
      final url = await SimAssetServer.resolve();
      if (!ApiConfig.isAllowed(url)) throw StateError('Insecure simulator address: $url');
      if (mounted) setState(() => _url = url);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _run = null;
      _url = null;
      _attempt++;
    });
    _load();
  }

  void _onReady(ScriptRunner run) {
    _run = run;
    run(SimOutbound.initScenario(
      scenario: widget.scenario,
      cameraMode: _controls.cameraMode,
      npcDensity: widget.npcDensity,
      timeOfDay: widget.timeOfDay,
    ));
  }

  void _sendControls() {
    if (_completed) return;
    _run?.call(SimOutbound.controlInput(
      throttle: _controls.throttle,
      steer: _controls.steer,
      indicator: _controls.indicator,
      cameraMode: _controls.cameraMode,
    ));
  }

  void _onMessage(String raw) {
    if (!mounted || _completed) return;
    switch (SimInbound.parse(raw)) {
      case TelemetryUpdate update:
        setState(() => _telemetry = update);
      case SimEvent event:
        _coach?.speak(event);
        if (event.code == 'CHECKPOINT') return;
        setState(() => _event = event);
        _messageTimer?.cancel();
        _messageTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => _event = null);
        });
      case RunCompleted(:final result):
        _completed = true;
        _save(result);
      case null:
        break;
    }
  }

  Future<void> _save(RunResultModel result) async {
    setState(() => _saving = true);
    while (mounted) {
      try {
        final saved = await ref
            .read(simulatorRepositoryProvider)
            .submit(result, trainingSessionId: widget.trainingSessionId);
        if (!mounted) return;
        _allowPop = true;
        Navigator.of(context)
            .pushReplacement(MaterialPageRoute<void>(builder: (_) => PostRunScreen(run: saved)));
        return;
      } catch (error) {
        if (!mounted) return;
        final retry = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialog) => AlertDialog(
            title: Text(context.tr('saveFailed')),
            content: Text('$error'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(false),
                child: Text(context.tr('discard')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialog).pop(true),
                child: Text(context.tr('retry')),
              ),
            ],
          ),
        );
        if (retry != true) {
          if (mounted) _leave();
          return;
        }
      }
    }
  }

  void _leave() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _confirmLeave() async {
    if (_saving) return;
    _controls.releaseAll();
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(context.tr('leaveRun')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(context.tr('stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(context.tr('leave')),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _leave();
  }

  void _toggleTilt() {
    setState(() => _controls.tiltEnabled = !_controls.tiltEnabled);
    if (!_controls.tiltEnabled) {
      _tilt?.cancel();
      _tilt = null;
      return;
    }
    // In landscape the device Y axis measures the sideways tilt.
    _tilt = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
      (event) => _controls.tilt.add(event.y),
      onError: (Object _) {
        if (mounted) setState(() => _controls.tiltEnabled = false);
      },
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final used = _controls.key(
      event.logicalKey,
      down: event is! KeyUpEvent,
      repeat: event is KeyRepeatEvent,
    );
    if (!used) return KeyEventResult.ignored;
    setState(() {});
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _messageTimer?.cancel();
    _tilt?.cancel();
    _coach?.dispose();
    _focus.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Widget _unsupported() => Scaffold(
        appBar: AppBar(title: Text(context.tr('simulator'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.tr('simUnsupported'), textAlign: TextAlign.center),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!simulatorSupported) return _unsupported();
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        body: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          onFocusChange: (focused) {
            if (!focused) _controls.releaseAll();
          },
          child: Stack(children: [
            if (_url != null && _error == null)
              Positioned.fill(
                child: SimView(
                  key: ValueKey(_attempt),
                  url: _url!,
                  onReady: _onReady,
                  onMessage: _onMessage,
                  onError: (error) => setState(() => _error = error),
                ),
              ),
            if (_error != null)
              ErrorRetry(
                message: '${context.tr('simUnreachable')}\n$_error',
                onRetry: _retry,
              ),
            Positioned.fill(
              child: SafeArea(
                child: SimulatorHud(
                  telemetry: _telemetry,
                  event: _event,
                  controls: _controls,
                  onBack: _confirmLeave,
                  onChanged: () => setState(() {}),
                  onToggleTilt: _toggleTilt,
                ),
              ),
            ),
            if (_saving) const Center(child: CircularProgressIndicator()),
          ]),
        ),
      ),
    );
  }
}
