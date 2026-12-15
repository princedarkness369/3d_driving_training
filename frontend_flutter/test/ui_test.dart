import 'dart:math';

import 'package:driving_track_3d/core/storage/session_store.dart';
import 'package:driving_track_3d/core/theme/app_theme.dart';
import 'package:driving_track_3d/main.dart';
import 'package:driving_track_3d/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class MemoryStore extends SessionStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> clear() async => values.clear();
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

Future<void> pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    retry: (_, _) => null,
    overrides: [sessionStoreProvider.overrideWithValue(MemoryStore())],
    child: child,
  ));
}

void main() {
  test('themes meet WCAG AA text contrast', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final c = theme.colorScheme;
      for (final pair in [
        (c.onSurface, c.surface),
        (c.onSurfaceVariant, c.surface),
        (c.onSurface, c.surfaceContainerLow),
        (c.primary, c.surface),
        (c.onPrimary, c.primary),
        (c.onSecondary, c.secondary),
        (c.error, c.surface),
        (c.onError, c.error),
      ]) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
            reason: '${theme.brightness}: ${pair.$1} on ${pair.$2}');
      }
    }
  });

  testWidgets('without a token the app shows the Arabic login', (tester) async {
    await pumpAt(tester, const Size(360, 800), const DrivingTrackApp());
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('تسجيل الدخول'))), TextDirection.rtl);
  });

  testWidgets('both registration forms fit a phone', (tester) async {
    await pumpAt(tester, const Size(360, 800), const DrivingTrackApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('إنشاء حساب'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nationalId')), findsOneWidget);
    await tester.tap(find.text('مدرب'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inviteCode')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, wide) in [(const Size(360, 800), false), (const Size(1024, 768), true)]) {
    testWidgets('navigation adapts at ${size.width.toInt()} px', (tester) async {
      await pumpAt(tester, size, const MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: TraineeShell(),
      ));
      await tester.pump();
      expect(find.byType(NavigationRail), wide ? findsOneWidget : findsNothing);
      expect(find.byType(NavigationBar), wide ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle(const Duration(seconds: 30));
    });
  }
}
