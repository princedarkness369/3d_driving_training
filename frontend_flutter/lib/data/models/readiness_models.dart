import 'user_models.dart';

class ReadinessReportModel {
  ReadinessReportModel.fromJson(Json json)
      : passProbability = (json['predicted_pass_probability'] as num).toDouble(),
        simComponent = (json['sim_component'] as num).toDouble(),
        evalComponent = (json['eval_component'] as num).toDouble(),
        gpsComponent = (json['gps_component'] as num).toDouble(),
        progressComponent = (json['progress_component'] as num).toDouble(),
        recommendation = json['weakness_recommendation'] as String,
        recommendedScenarioCode = json['recommended_scenario_code'] as String?,
        generatedAt = DateTime.parse(json['generated_at'] as String).toLocal();

  final double passProbability;
  final double simComponent;
  final double evalComponent;
  final double gpsComponent;
  final double progressComponent;
  final String recommendation;
  final String? recommendedScenarioCode;
  final DateTime generatedAt;
}
