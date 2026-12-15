import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import 'control_state.dart';
import 'sim_bridge.dart';

/// Speedometer, speed sign, indicators, camera switch and touch controls.
class SimulatorHud extends StatelessWidget {
  const SimulatorHud({
    super.key,
    required this.telemetry,
    required this.event,
    required this.controls,
    required this.onBack,
    required this.onChanged,
    required this.onToggleTilt,
  });

  final TelemetryUpdate telemetry;
  final SimEvent? event;
  final ControlState controls;
  final VoidCallback onBack;
  final VoidCallback onChanged;
  final VoidCallback onToggleTilt;

  Widget _panel(BuildContext context, Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );

  /// Press-and-hold button; a Listener allows several fingers at once.
  Widget _hold(BuildContext context, String button, IconData icon) => Semantics(
        button: true,
        label: context.tr(button),
        child: Listener(
          onPointerDown: (_) => controls.touch(button, true),
          onPointerUp: (_) => controls.touch(button, false),
          onPointerCancel: (_) => controls.touch(button, false),
          child: Container(
            width: 78,
            height: 78,
            margin: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.75),
              border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
            ),
            child: Icon(icon, size: 36),
          ),
        ),
      );

  Widget _indicator(BuildContext context, String side, IconData icon) {
    final on = controls.indicator == side;
    return IconButton.filledTonal(
      tooltip: context.tr(side == 'LEFT' ? 'left' : 'right'),
      isSelected: on,
      color: on ? Colors.amber : null,
      iconSize: 30,
      icon: Icon(icon),
      onPressed: () {
        controls.toggleIndicator(side);
        onChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final speeding = telemetry.speedKmh > telemetry.speedLimit + 3;
    final colors = Theme.of(context).colorScheme;
    // Steering and pedals keep their physical sides in Arabic too.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        Align(
          alignment: Alignment.topLeft,
          child: IconButton.filledTonal(
            tooltip: context.tr('leave'),
            icon: const Icon(Icons.close),
            onPressed: onBack,
          ),
        ),
        Align(
          alignment: Alignment.topRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton.filledTonal(
              tooltip: context.tr('tilt'),
              isSelected: controls.tiltEnabled,
              icon: const Icon(Icons.screen_rotation),
              onPressed: onToggleTilt,
            ),
            if (controls.tiltEnabled)
              IconButton.filledTonal(
                tooltip: context.tr('calibrate'),
                icon: const Icon(Icons.center_focus_strong),
                onPressed: controls.tilt.calibrate,
              ),
            IconButton.filledTonal(
              tooltip: context.tr('camera'),
              icon: const Icon(Icons.cameraswitch_outlined),
              onPressed: () {
                controls.toggleCamera();
                onChanged();
              },
            ),
          ]),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            // Below the cockpit rear-view mirror.
            padding: const EdgeInsets.only(top: 88),
            child: event == null
                ? const SizedBox.shrink()
                : _panel(
                    context,
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        event!.severity == 'VIOLATION'
                            ? Icons.warning_amber
                            : event!.severity == 'POSITIVE'
                                ? Icons.thumb_up_alt_outlined
                                : Icons.info_outline,
                        color: event!.severity == 'VIOLATION' ? colors.error : colors.secondary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          event!.message(context.lang),
                          textDirection:
                              context.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                        ),
                      ),
                    ]),
                  ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _indicator(context, 'LEFT', Icons.arrow_back),
              const SizedBox(width: 8),
              _panel(
                context,
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    telemetry.speedKmh.toStringAsFixed(0),
                    style: Theme.of(context)
                        .textTheme
                        .headlineLarge
                        ?.copyWith(color: speeding ? colors.error : colors.onSurface),
                  ),
                  Text(speeding ? 'km/h  !' : 'km/h'),
                  Text('${telemetry.checkpoint}/${telemetry.totalCheckpoints}'),
                ]),
              ),
              const SizedBox(width: 8),
              // Dynamic speed-limit sign.
              Semantics(
                label: '${context.tr('limit')} ${telemetry.speedLimit}',
                child: Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFC1121F), width: 6),
                  ),
                  child: Text(
                    '${telemetry.speedLimit}',
                    style: const TextStyle(
                        color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _indicator(context, 'RIGHT', Icons.arrow_forward),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.bottomLeft,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _hold(context, 'left', Icons.chevron_left),
            _hold(context, 'right', Icons.chevron_right),
          ]),
        ),
        Align(
          alignment: Alignment.bottomRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _hold(context, 'brake', Icons.keyboard_double_arrow_down),
            _hold(context, 'gas', Icons.keyboard_double_arrow_up),
          ]),
        ),
      ]),
    );
  }
}
