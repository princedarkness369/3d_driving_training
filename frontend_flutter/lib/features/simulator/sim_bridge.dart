import 'dart:convert';

import '../../data/models/models.dart';

/// The five JSON contracts of specification chapter 8.
sealed class SimInbound {
  const SimInbound();

  static const int _maxLength = 200000;

  /// Returns null for anything that is not a well-formed message.
  static SimInbound? parse(String raw) {
    if (raw.length > _maxLength) return null;
    try {
      final message = jsonDecode(raw) as Json;
      final payload = message['payload'] as Json;
      return switch (message['type']) {
        'TELEMETRY_UPDATE' => TelemetryUpdate.fromJson(payload),
        'SIM_EVENT' => SimEvent.fromJson(payload),
        'RUN_COMPLETED' => RunCompleted(RunResultModel.fromJson(payload)),
        _ => null,
      };
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

class TelemetryUpdate extends SimInbound {
  const TelemetryUpdate({
    this.speedKmh = 0,
    this.speedLimit = 40,
    this.zone = 'STREET',
    this.checkpoint = 0,
    this.totalCheckpoints = 0,
    this.elapsedSeconds = 0,
  });

  TelemetryUpdate.fromJson(Json json)
      : speedKmh = (json['speed_kmh'] as num).toDouble(),
        speedLimit = (json['active_speed_limit'] as num).toInt(),
        zone = json['zone'] as String,
        checkpoint = (json['checkpoint_index'] as num).toInt(),
        totalCheckpoints = (json['total_checkpoints'] as num).toInt(),
        elapsedSeconds = (json['elapsed_seconds'] as num).toDouble();

  final double speedKmh;
  final int speedLimit;
  final String zone;
  final int checkpoint;
  final int totalCheckpoints;
  final double elapsedSeconds;
}

class SimEvent extends SimInbound {
  SimEvent.fromJson(Json json)
      : severity = json['severity'] as String,
        code = json['code'] as String,
        messageEn = json['message_en'] as String,
        messageAr = json['message_ar'] as String,
        penalty = (json['penalty'] as num).toInt();

  final String severity;
  final String code;
  final String messageEn;
  final String messageAr;
  final int penalty;

  String message(String lang) => lang == 'ar' ? messageAr : messageEn;
}

class RunCompleted extends SimInbound {
  const RunCompleted(this.result);

  final RunResultModel result;
}

class SimOutbound {
  static String initScenario({
    required SimScenarioModel scenario,
    required String cameraMode,
    required String npcDensity,
    required String timeOfDay,
  }) =>
      _script('INIT_SCENARIO', {
        'scenario_code': scenario.code,
        'speed_limit_kmh': scenario.speedLimitKmh,
        'camera_mode': cameraMode,
        'npc_density': npcDensity,
        'time_of_day': timeOfDay,
        'world_file': scenario.worldFile,
      });

  static String controlInput({
    required double throttle,
    required double steer,
    required String indicator,
    required String cameraMode,
  }) =>
      _script('CONTROL_INPUT', {
        'throttle': throttle.clamp(-1.0, 1.0),
        'steer': steer.clamp(-1.0, 1.0),
        'indicator': indicator,
        'camera_mode': cameraMode,
      });

  /// Encoding twice yields a safely escaped JavaScript string literal.
  static String _script(String type, Json payload) {
    final literal = jsonEncode(jsonEncode({'type': type, 'payload': payload}));
    return 'window.dtBridge && window.dtBridge.receive($literal);';
  }
}
