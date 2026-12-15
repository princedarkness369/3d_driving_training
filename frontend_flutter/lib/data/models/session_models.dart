import 'user_models.dart';

class TrainingSessionModel {
  TrainingSessionModel.fromJson(Json json)
      : sessionId = json['session_id'] as int,
        startsAt = DateTime.parse('${json['session_date']}T${json['start_time']}'),
        endsAt = DateTime.parse('${json['session_date']}T${json['end_time']}'),
        status = json['status'] as String,
        traineeId = json['trainee_id'] as int,
        traineeName = json['trainee_name'] as String,
        instructorId = json['instructor_id'] as int,
        instructorName = json['instructor_name'] as String,
        simRunCount = json['sim_run_count'] as int,
        bestSimScore = json['best_sim_score'] as int?,
        evaluated = json['evaluated'] as bool;

  final int sessionId;

  /// Local wall-clock values of the training school.
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final int traineeId;
  final String traineeName;
  final int instructorId;
  final String instructorName;
  final int simRunCount;
  final int? bestSimScore;
  final bool evaluated;

  bool get isScheduled => status == 'Scheduled';
}

class BookingModel {
  const BookingModel({required this.instructorId, required this.start, required this.minutes});

  final int instructorId;
  final DateTime start;
  final int minutes;

  DateTime get end => start.add(Duration(minutes: minutes));

  /// A lesson cannot run past midnight.
  bool get sameDay => end.day == start.day;

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}:00';

  Json toJson() => {
        'instructor_id': instructorId,
        'session_date': '${start.year}-${_two(start.month)}-${_two(start.day)}',
        'start_time': _time(start),
        'end_time': _time(end),
      };
}

class SkillEvaluationModel {
  const SkillEvaluationModel({
    required this.parkingScore,
    required this.priorityScore,
    required this.steeringControl,
    required this.trafficCompliance,
    this.instructorNotes,
  });

  final int parkingScore;
  final int priorityScore;
  final int steeringControl;
  final int trafficCompliance;
  final String? instructorNotes;

  Json toJson() => {
        'parking_score': parkingScore,
        'priority_score': priorityScore,
        'steering_control': steeringControl,
        'traffic_compliance': trafficCompliance,
        'instructor_notes': ?instructorNotes,
      };
}

class GpsLogModel {
  const GpsLogModel({
    required this.maxSpeedKmh,
    required this.overspeedAlerts,
    required this.suddenBrakes,
    required this.route,
  });

  final double maxSpeedKmh;
  final int overspeedAlerts;
  final int suddenBrakes;

  /// [longitude, latitude] pairs.
  final List<List<double>> route;

  Json toJson() => {
        'max_recorded_speed': double.parse(maxSpeedKmh.clamp(0, 300).toStringAsFixed(2)),
        'overspeed_alerts_count': overspeedAlerts,
        'sudden_brakes_count': suddenBrakes,
        'route_geojson': {'type': 'LineString', 'coordinates': route},
      };
}
