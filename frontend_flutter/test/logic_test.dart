import 'dart:convert';

import 'package:driving_track_3d/core/config/api_config.dart';
import 'package:driving_track_3d/data/models/models.dart';
import 'package:driving_track_3d/features/instructor/trip_recorder.dart';
import 'package:driving_track_3d/features/simulator/control_state.dart';
import 'package:driving_track_3d/features/simulator/sim_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plain HTTP is refused for public hosts and in release builds', () {
    bool allowed(String url, bool release) =>
        ApiConfig.isAllowed(Uri.parse(url), release: release);
    expect(allowed('https://api.example.com', true), isTrue);
    expect(allowed('http://api.example.com', false), isFalse);
    expect(allowed('http://192.168.1.5:8000', false), isTrue);
    expect(allowed('http://192.168.1.5:8000', true), isFalse);
    expect(allowed('http://127.0.0.1:4000', true), isTrue);
  });

  test('tilt filter smooths, has a dead zone and calibrates', () {
    final tilt = TiltFilter();
    tilt.add(4.5);
    expect(tilt.steer, closeTo((0.2 - 0.08) / 0.92, 1e-9));
    for (var i = 0; i < 60; i++) {
      tilt.add(1.0);
    }
    tilt.calibrate();
    expect(tilt.steer, 0);
  });

  test('keyboard drives, indicators toggle and brake overrides gas', () {
    final controls = ControlState();
    controls.key(LogicalKeyboardKey.keyW, down: true);
    controls.key(LogicalKeyboardKey.arrowLeft, down: true);
    expect(controls.throttle, 1);
    expect(controls.steer, -1);
    controls.key(LogicalKeyboardKey.keyE, down: true);
    expect(controls.indicator, 'RIGHT');
    controls.key(LogicalKeyboardKey.keyE, down: true, repeat: true);
    expect(controls.indicator, 'RIGHT');
    controls.touch('brake', true);
    expect(controls.throttle, -1);
  });

  test('bridge parses the specification messages and rejects junk', () {
    final completed = SimInbound.parse(jsonEncode({
      'type': 'RUN_COMPLETED',
      'payload': {
        'scenario_code': 'aqaba_hammamat_ayla',
        'score': 80,
        'duration_seconds': 118,
        'collisions_count': 0,
        'rules_violated': 1,
        'violations_detail': [
          {'code': 'OVERSPEED', 'at_second': 19, 'speed_kmh': 47.5, 'penalty': 10}
        ],
      },
    }));
    expect(completed, isA<RunCompleted>());
    final body = (completed! as RunCompleted).result.toJson(trainingSessionId: 7);
    expect(body['training_session_id'], 7);
    expect((body['violations_detail'] as List).single['code'], 'OVERSPEED');
    expect(SimInbound.parse('not json'), isNull);
    expect(SimInbound.parse('{"type":"SIM_EVENT","payload":{}}'), isNull);
  });

  test('outbound scripts keep quotes inside the string literal', () {
    final script = SimOutbound.controlInput(
        throttle: 5, steer: -0.25, indicator: '");alert(1);//', cameraMode: 'CHASE');
    expect(script, contains(r'\\\");alert(1)'));
    expect(script, contains(r'\"throttle\":1.0'));
  });

  test('booking is sent as local date and times', () {
    final booking = BookingModel(instructorId: 3, start: DateTime(2027, 1, 5, 9, 30), minutes: 60);
    expect(booking.toJson(), {
      'instructor_id': 3,
      'session_date': '2027-01-05',
      'start_time': '09:30:00',
      'end_time': '10:30:00',
    });
    expect(
        BookingModel(instructorId: 3, start: DateTime(2027, 1, 5, 23, 30), minutes: 60).sameDay,
        isFalse);
  });

  test('trip recorder counts rising edges only', () {
    final trip = TripRecorder(speedLimitKmh: 50);
    for (final speed in [10.0, 15.0, 15.5, 10.0, 15.0]) {
      trip.addFix(29.53, 35.00, speed);
    }
    expect(trip.overspeedAlerts, 2);
    final now = DateTime(2027);
    trip.addAcceleration(0, 5, 0, now);
    trip.addAcceleration(0, 5, 0, now.add(const Duration(seconds: 1)));
    expect(trip.suddenBrakes, 1);
  });
}
