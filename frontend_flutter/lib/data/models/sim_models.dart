import 'user_models.dart';

class SimScenarioModel {
  SimScenarioModel.fromJson(Json json)
      : scenarioId = json['scenario_id'] as int,
        code = json['code'] as String,
        titleEn = json['title_en'] as String,
        titleAr = json['title_ar'] as String,
        descriptionEn = json['description_en'] as String,
        descriptionAr = json['description_ar'] as String,
        areaName = json['area_name'] as String,
        difficulty = json['difficulty'] as String,
        speedLimitKmh = json['speed_limit_kmh'] as int,
        worldFile = json['world_file'] as String;

  final int scenarioId;
  final String code;
  final String titleEn;
  final String titleAr;
  final String descriptionEn;
  final String descriptionAr;
  final String areaName;
  final String difficulty;
  final int speedLimitKmh;
  final String worldFile;

  String title(String lang) => lang == 'ar' ? titleAr : titleEn;

  String description(String lang) => lang == 'ar' ? descriptionAr : descriptionEn;
}

class ViolationModel {
  ViolationModel.fromJson(Json json)
      : code = json['code'] as String,
        atSecond = (json['at_second'] as num).toDouble(),
        speedKmh = (json['speed_kmh'] as num?)?.toDouble(),
        zone = json['zone'] as String?,
        penalty = (json['penalty'] as num?)?.toInt() ?? 0;

  final String code;
  final double atSecond;
  final double? speedKmh;
  final String? zone;
  final int penalty;

  Json toJson() => {
        'code': code,
        'at_second': atSecond,
        'speed_kmh': ?speedKmh,
        'zone': ?zone,
        'penalty': penalty,
      };
}

List<ViolationModel> _violations(Object? value) =>
    (value as List).map((v) => ViolationModel.fromJson(v as Json)).toList();

/// The RUN_COMPLETED payload, ready to post to the API.
class RunResultModel {
  RunResultModel.fromJson(Json json)
      : scenarioCode = json['scenario_code'] as String,
        score = (json['score'] as num).toInt(),
        durationSeconds = (json['duration_seconds'] as num).toInt(),
        collisionsCount = (json['collisions_count'] as num).toInt(),
        rulesViolated = (json['rules_violated'] as num).toInt(),
        violations = _violations(json['violations_detail']);

  final String scenarioCode;
  final int score;
  final int durationSeconds;
  final int collisionsCount;
  final int rulesViolated;
  final List<ViolationModel> violations;

  Json toJson({int? trainingSessionId}) => {
        'scenario_code': scenarioCode,
        'training_session_id': ?trainingSessionId,
        'score': score,
        'duration_seconds': durationSeconds,
        'collisions_count': collisionsCount,
        'rules_violated': rulesViolated,
        'violations_detail': [for (final v in violations) v.toJson()],
      };
}

class SimRunModel {
  SimRunModel.fromJson(Json json)
      : scenarioCode = json['scenario_code'] as String,
        score = json['score'] as int,
        durationSeconds = json['duration_seconds'] as int,
        collisionsCount = json['collisions_count'] as int,
        rulesViolated = json['rules_violated'] as int,
        violations = _violations(json['violations_detail']),
        playedAt = DateTime.parse(json['played_at'] as String).toLocal(),
        readinessBefore = (json['readiness_before'] as num?)?.toDouble(),
        readinessAfter = (json['readiness_after'] as num?)?.toDouble();

  final String scenarioCode;
  final int score;
  final int durationSeconds;
  final int collisionsCount;
  final int rulesViolated;
  final List<ViolationModel> violations;
  final DateTime playedAt;
  final double? readinessBefore;
  final double? readinessAfter;
}
