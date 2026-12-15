import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/api_client.dart';
import '../core/storage/session_store.dart';
import '../data/models/models.dart';
import '../data/repositories/repositories.dart';

class AppSettings {
  const AppSettings({this.locale = const Locale('ar'), this.themeMode = ThemeMode.dark});

  final Locale locale;
  final ThemeMode themeMode;
}

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => const AppSettings();

  void toggleLanguage() => state = AppSettings(
        locale: Locale(state.locale.languageCode == 'ar' ? 'en' : 'ar'),
        themeMode: state.themeMode,
      );

  void toggleTheme() => state = AppSettings(
        locale: state.locale,
        themeMode: state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
      );
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final sessionStoreProvider = Provider<SessionStore>((ref) => SecureSessionStore());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(
      ref.watch(sessionStoreProvider),
      onSessionExpired: () => ref.read(authProvider.notifier).expire(),
    ));

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.watch(apiClientProvider)));
final sessionRepositoryProvider =
    Provider((ref) => SessionRepository(ref.watch(apiClientProvider)));
final simulatorRepositoryProvider =
    Provider((ref) => SimulatorRepository(ref.watch(apiClientProvider)));
final analyticsRepositoryProvider =
    Provider((ref) => AnalyticsRepository(ref.watch(apiClientProvider)));

/// The signed-in user, or null. Login errors are thrown to the caller so the
/// form stays on screen.
class AuthController extends AsyncNotifier<UserModel?> {
  @override
  Future<UserModel?> build() => ref.read(authRepositoryProvider).restore();

  Future<void> login(String email, String password) async {
    state = AsyncData(await ref.read(authRepositoryProvider).login(email, password));
  }

  Future<void> register(RegistrationModel form) async {
    state = AsyncData(await ref.read(authRepositoryProvider).register(form));
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  void expire() => state = const AsyncData(null);
}

final authProvider = AsyncNotifierProvider<AuthController, UserModel?>(AuthController.new);

/// Scenario preselected from a recommendation.
class SelectedScenario extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? code) => state = code;
}

final selectedScenarioProvider =
    NotifierProvider<SelectedScenario, String?>(SelectedScenario.new);

/// Current tab of the signed-in shell.
class ShellTab extends Notifier<int> {
  @override
  int build() => 0;

  void go(int index) => state = index;
}

final shellTabProvider = NotifierProvider<ShellTab, int>(ShellTab.new);

final sessionsProvider =
    FutureProvider.autoDispose((ref) => ref.watch(sessionRepositoryProvider).mine());
final instructorsProvider =
    FutureProvider.autoDispose((ref) => ref.watch(sessionRepositoryProvider).instructors());
final scenariosProvider =
    FutureProvider.autoDispose((ref) => ref.watch(simulatorRepositoryProvider).scenarios());
// A null id means the signed-in trainee.
final readinessProvider = FutureProvider.autoDispose.family(
    (ref, int? id) => ref.watch(analyticsRepositoryProvider).latest(id));
final historyProvider = FutureProvider.autoDispose.family(
    (ref, int? id) => ref.watch(analyticsRepositoryProvider).history(id));
final traineeRunsProvider = FutureProvider.autoDispose.family(
    (ref, int id) => ref.watch(simulatorRepositoryProvider).runs(id));
