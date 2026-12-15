import 'dart:convert';

import '../../core/network/api_client.dart';
import '../models/models.dart';

List<T> _list<T>(dynamic data, T Function(Json) parse) =>
    (data as List).map((item) => parse(item as Json)).toList();

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<UserModel> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<UserModel> register(RegistrationModel form) =>
      _authenticate('/auth/register', form.toJson());

  /// Returns null when there is no stored or still-valid session.
  Future<UserModel?> restore() async {
    if (await _api.store.readToken() == null) return null;
    try {
      return UserModel.fromJson(await _api.get('/auth/me') as Json);
    } on ApiException catch (error) {
      if (error.statusCode == 401) return null;
      rethrow;
    }
  }

  Future<void> logout() => _api.store.clear();

  Future<UserModel> _authenticate(String path, Json body) async {
    // Cached data of a previous account must not survive.
    await _api.store.clear();
    final data = await _api.post(path, body) as Json;
    await _api.store.writeToken(data['access_token'] as String);
    final user = UserModel.fromJson(data['user'] as Json);
    await _api.store.write('cache:/auth/me', jsonEncode(user.toJson()));
    return user;
  }
}

class SessionRepository {
  SessionRepository(this._api);

  final ApiClient _api;

  Future<List<InstructorModel>> instructors() async =>
      _list(await _api.get('/instructors'), InstructorModel.fromJson);

  Future<List<TrainingSessionModel>> mine() async =>
      _list(await _api.get('/sessions/my'), TrainingSessionModel.fromJson);

  Future<void> book(BookingModel booking) async => _api.post('/sessions', booking.toJson());

  Future<void> cancel(int sessionId) async =>
      _api.patch('/sessions/$sessionId/status', {'status': 'Cancelled'});

  Future<void> evaluate(int sessionId, SkillEvaluationModel evaluation) async =>
      _api.post('/sessions/$sessionId/evaluate', evaluation.toJson());

  Future<void> uploadGpsLog(int sessionId, GpsLogModel log) async =>
      _api.post('/sessions/$sessionId/gps-log', log.toJson());
}

class SimulatorRepository {
  SimulatorRepository(this._api);

  final ApiClient _api;

  Future<List<SimScenarioModel>> scenarios() async =>
      _list(await _api.get('/simulator/scenarios'), SimScenarioModel.fromJson);

  Future<SimRunModel> submit(RunResultModel result, {int? trainingSessionId}) async =>
      SimRunModel.fromJson(await _api.post(
          '/simulator/runs', result.toJson(trainingSessionId: trainingSessionId)) as Json);

  Future<List<SimRunModel>> runs(int traineeId) async =>
      _list(await _api.get('/simulator/runs?trainee_id=$traineeId'), SimRunModel.fromJson);
}

class AnalyticsRepository {
  AnalyticsRepository(this._api);

  final ApiClient _api;

  static String _query(int? traineeId) => traineeId == null ? '' : '?trainee_id=$traineeId';

  Future<ReadinessReportModel> latest([int? traineeId]) async => ReadinessReportModel.fromJson(
      await _api.get('/readiness/latest${_query(traineeId)}') as Json);

  Future<List<ReadinessReportModel>> history([int? traineeId]) async => _list(
      await _api.get('/readiness/history${_query(traineeId)}'), ReadinessReportModel.fromJson);
}
