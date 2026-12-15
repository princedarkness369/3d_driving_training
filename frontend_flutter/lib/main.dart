import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n/strings.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/common.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/instructor/instructor_dashboard_screen.dart';
import 'features/simulator/scenario_hub_screen.dart';
import 'features/trainee/booking_screen.dart';
import 'features/trainee/readiness_screen.dart';
import 'features/trainee/trainee_dashboard_screen.dart';
import 'state/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Errors are shown with a retry button instead of being retried silently.
  runApp(ProviderScope(retry: (_, _) => null, child: const DrivingTrackApp()));
}

class DrivingTrackApp extends ConsumerStatefulWidget {
  const DrivingTrackApp({super.key});

  @override
  ConsumerState<DrivingTrackApp> createState() => _DrivingTrackAppState();
}

class _DrivingTrackAppState extends ConsumerState<DrivingTrackApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    // On sign-in, sign-out or expiry, drop every screen of the old session.
    ref.listen(authProvider, (previous, next) {
      if (previous?.value?.userId != next.value?.userId) {
        _navigator.currentState?.popUntil((route) => route.isFirst);
        ref.read(shellTabProvider.notifier).go(0);
        ref.read(selectedScenarioProvider.notifier).select(null);
      }
    });
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      navigatorKey: _navigator,
      onGenerateTitle: (context) => context.tr('appName'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AuthGate(),
    );
  }
}

/// Routes to the splash, login or role home.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(authProvider).when(
          loading: () => const SplashScreen(),
          error: (error, _) => SplashScreen(
            error: '$error',
            onRetry: () => ref.invalidate(authProvider),
          ),
          data: (user) {
            if (user == null) return const LoginScreen();
            return user.isInstructor ? const InstructorShell() : const TraineeShell();
          },
        );
  }
}

class TraineeShell extends StatelessWidget {
  const TraineeShell({super.key});

  @override
  Widget build(BuildContext context) => const AdaptiveShell(destinations: [
        ShellDestination('home', Icons.dashboard_outlined, TraineeDashboardScreen()),
        ShellDestination('simulator', Icons.directions_car_outlined, ScenarioHubScreen()),
        ShellDestination('booking', Icons.event_outlined, BookingScreen()),
        ShellDestination('readiness', Icons.insights_outlined, ReadinessView()),
      ]);
}

class InstructorShell extends StatelessWidget {
  const InstructorShell({super.key});

  @override
  Widget build(BuildContext context) => const AdaptiveShell(destinations: [
        ShellDestination('schedule', Icons.today_outlined, ScheduleView()),
        ShellDestination('trainees', Icons.groups_outlined, RosterView()),
      ]);
}
