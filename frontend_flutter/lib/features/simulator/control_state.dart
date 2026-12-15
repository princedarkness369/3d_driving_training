import 'package:flutter/services.dart';

/// Exponential moving average of the accelerometer, with dead zone and
/// one-tap calibration (specification 10.1).
class TiltFilter {
  TiltFilter({this.alpha = 0.2, this.deadZone = 0.08, this.fullLock = 4.5});

  final double alpha;
  final double deadZone;

  /// Sideways gravity in m/s^2 that means full steering lock.
  final double fullLock;

  double _filtered = 0;
  double _centre = 0;

  void add(double sample) => _filtered += alpha * (sample - _filtered);

  void calibrate() => _centre = _filtered;

  double get steer {
    final value = ((_filtered - _centre) / fullLock).clamp(-1.0, 1.0);
    if (value.abs() <= deadZone) return 0;
    // Rescale so steering starts smoothly at the edge of the dead zone.
    return value.sign * (value.abs() - deadZone) / (1 - deadZone);
  }
}

/// Merges keyboard, touch and tilt into one control stream. Gamepads are read
/// by the simulator page itself.
class ControlState {
  final TiltFilter tilt = TiltFilter();
  bool tiltEnabled = false;
  String indicator = 'NONE';
  String cameraMode = 'CHASE';

  final Set<String> _touch = {};
  final Set<LogicalKeyboardKey> _keys = {};

  /// [button] is one of: left, right, gas, brake.
  void touch(String button, bool down) => down ? _touch.add(button) : _touch.remove(button);

  void toggleIndicator(String side) => indicator = indicator == side ? 'NONE' : side;

  void toggleCamera() => cameraMode = cameraMode == 'CHASE' ? 'COCKPIT' : 'CHASE';

  static final Set<LogicalKeyboardKey> _drivingKeys = {
    LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight,
  };

  /// Returns true when the key is one the simulator uses.
  bool key(LogicalKeyboardKey key, {required bool down, bool repeat = false}) {
    if (_drivingKeys.contains(key)) {
      down ? _keys.add(key) : _keys.remove(key);
      return true;
    }
    final action = key == LogicalKeyboardKey.keyQ
        ? () => toggleIndicator('LEFT')
        : key == LogicalKeyboardKey.keyE
            ? () => toggleIndicator('RIGHT')
            : key == LogicalKeyboardKey.keyC
                ? toggleCamera
                : null;
    if (action == null) return false;
    if (down && !repeat) action();
    return true;
  }

  void releaseAll() {
    _keys.clear();
    _touch.clear();
  }

  double _axis(bool negative, bool positive) => (positive ? 1.0 : 0.0) - (negative ? 1.0 : 0.0);

  double get throttle {
    final keys = _axis(
      _keys.contains(LogicalKeyboardKey.keyS) || _keys.contains(LogicalKeyboardKey.arrowDown),
      _keys.contains(LogicalKeyboardKey.keyW) || _keys.contains(LogicalKeyboardKey.arrowUp),
    );
    // The brake wins when both pedals are touched.
    if (_touch.contains('brake')) return -1;
    if (_touch.contains('gas')) return 1;
    return keys;
  }

  double get steer {
    final keys = _axis(
      _keys.contains(LogicalKeyboardKey.keyA) || _keys.contains(LogicalKeyboardKey.arrowLeft),
      _keys.contains(LogicalKeyboardKey.keyD) || _keys.contains(LogicalKeyboardKey.arrowRight),
    );
    if (keys != 0) return keys;
    final touch = _axis(_touch.contains('left'), _touch.contains('right'));
    if (touch != 0) return touch;
    return tiltEnabled ? tilt.steer : 0;
  }
}
