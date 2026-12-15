import 'dart:math';

import '../../data/models/models.dart';

/// Turns GPS fixes and accelerometer samples into one telemetry summary.
class TripRecorder {
  TripRecorder({required this.speedLimitKmh, this.brakeThreshold = 4.0});

  final double speedLimitKmh;

  /// Linear acceleration in m/s^2 treated as a sudden brake.
  final double brakeThreshold;

  double speedKmh = 0;
  double maxSpeedKmh = 0;
  double distanceKm = 0;
  int overspeedAlerts = 0;
  int suddenBrakes = 0;
  final List<List<double>> route = [];

  bool _over = false;
  DateTime? _lastBrake;
  List<double>? _previous;
  int _stride = 1;
  int _fixes = 0;

  void addFix(double latitude, double longitude, double speedMetresPerSecond) {
    speedKmh = max(0, speedMetresPerSecond) * 3.6;
    maxSpeedKmh = max(maxSpeedKmh, speedKmh);
    final over = speedKmh > speedLimitKmh;
    if (over && !_over) overspeedAlerts++;
    _over = over;
    if (_previous case final previous?) {
      distanceKm += _distanceKm(previous[1], previous[0], latitude, longitude);
    }
    _previous = [longitude, latitude];
    if (_fixes++ % _stride == 0) route.add([longitude, latitude]);
    // Thin the trace so a long lesson stays within the server limit.
    if (route.length >= 4000) {
      for (var i = route.length - 2; i > 0; i -= 2) {
        route.removeAt(i);
      }
      _stride *= 2;
    }
  }

  void addAcceleration(double x, double y, double z, DateTime at) {
    if (sqrt(x * x + y * y + z * z) < brakeThreshold || speedKmh < 10) return;
    if (_lastBrake != null && at.difference(_lastBrake!) < const Duration(seconds: 3)) return;
    _lastBrake = at;
    suddenBrakes++;
  }

  GpsLogModel toLog() => GpsLogModel(
        maxSpeedKmh: maxSpeedKmh,
        overspeedAlerts: overspeedAlerts,
        suddenBrakes: suddenBrakes,
        route: route,
      );

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const radius = 6378.137;
    double rad(double d) => d * pi / 180;
    final a = pow(sin(rad(lat2 - lat1) / 2), 2) +
        cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lon2 - lon1) / 2), 2);
    return 2 * radius * asin(sqrt(a));
  }
}
