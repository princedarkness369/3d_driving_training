import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import 'evaluation_dialog.dart';
import 'trip_recorder.dart';

/// S-10: live GPS tracking, then the mandatory skill evaluation.
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key, required this.session});

  final TrainingSessionModel session;

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> {
  final _recorder = TripRecorder(speedLimitKmh: ApiConfig.urbanSpeedLimitKmh);
  StreamSubscription<Position>? _positions;
  StreamSubscription<UserAccelerometerEvent>? _motion;
  bool _tracking = false;
  bool _busy = false;
  bool _uploaded = false;
  String? _error;

  Future<void> _start() async {
    setState(() => _error = null);
    final denied = context.tr('gpsDenied');
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final usable = await Geolocator.isLocationServiceEnabled() &&
          permission != LocationPermission.denied &&
          permission != LocationPermission.deniedForever;
      if (!mounted) return;
      if (!usable) {
        setState(() => _error = denied);
        return;
      }
      _positions = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.bestForNavigation),
      ).listen(
        (p) => setState(() => _recorder.addFix(p.latitude, p.longitude, p.speed)),
        onError: (Object _) => setState(() => _error = denied),
      );
      // Devices without an accelerometer simply report no sudden brakes.
      _motion = userAccelerometerEventStream().listen(
        (e) => _recorder.addAcceleration(e.x, e.y, e.z, DateTime.now()),
        onError: (Object _) {},
      );
      setState(() => _tracking = true);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _stop() async {
    await _positions?.cancel();
    await _motion?.cancel();
    _positions = null;
    _motion = null;
    if (mounted) setState(() => _tracking = false);
  }

  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await _stop();
    String? uploadError;
    // Upload once, even if the evaluation is retried later on this screen.
    if (!_uploaded && _recorder.route.isNotEmpty) {
      try {
        await ref
            .read(sessionRepositoryProvider)
            .uploadGpsLog(widget.session.sessionId, _recorder.toLog());
        _uploaded = true;
      } catch (error) {
        uploadError = '$error';
      }
    }
    if (!mounted) return;
    if (uploadError != null) {
      // Keep the recording so that the upload can be tried again.
      setState(() {
        _busy = false;
        _error = uploadError;
      });
      return;
    }
    final saved = await showEvaluationDialog(context, widget.session);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      showMessage(context, context.tr('evaluated'));
      // Wait for PopScope to see that the screen is idle again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  void dispose() {
    _positions?.cancel();
    _motion?.cancel();
    super.dispose();
  }

  Widget _metric(String key, String value, IconData icon) => SectionCard(
        title: context.tr(key),
        icon: icon,
        child: Text(value,
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        // Stop tracking before leaving so a recording is not lost by accident.
        canPop: !_tracking && !_busy,
        child: Scaffold(
          appBar: AppBar(
              title: Text('${context.tr('liveLesson')} - ${widget.session.traineeName}')),
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: CardGrid(children: [
                  _metric('speed', _recorder.speedKmh.toStringAsFixed(0), Icons.speed),
                  _metric('distance', _recorder.distanceKm.toStringAsFixed(2), Icons.route),
                  _metric('maxSpeed', _recorder.maxSpeedKmh.toStringAsFixed(0),
                      Icons.vertical_align_top),
                  _metric('overspeed', '${_recorder.overspeedAlerts}', Icons.warning_amber),
                  _metric('brakes', '${_recorder.suddenBrakes}', Icons.car_crash_outlined),
                ]),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(_error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(spacing: 12, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : (_tracking ? _stop : _start),
                    icon: Icon(_tracking ? Icons.stop : Icons.my_location),
                    label: Text(context.tr(_tracking ? 'stopTracking' : 'startTracking')),
                  ),
                  FilledButton.icon(
                    onPressed: _busy ? null : _finish,
                    icon: const Icon(Icons.grading),
                    label: Text(context.tr('endLesson')),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}
