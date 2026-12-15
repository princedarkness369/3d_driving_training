import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

String formatLesson(BuildContext context, TrainingSessionModel s) =>
    '${DateFormat.yMMMEd(context.lang).format(s.startsAt)}  '
    '${DateFormat.Hm(context.lang).format(s.startsAt)} - ${DateFormat.Hm(context.lang).format(s.endsAt)}';

/// S-03: readiness gauge, upcoming lesson and quick launch.
class TraineeDashboardScreen extends ConsumerWidget {
  const TraineeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authProvider).value?.fullName ?? '';
    return CardGrid(children: [
      SectionCard(
        title: name,
        icon: Icons.speed,
        child: AsyncView(
          value: ref.watch(readinessProvider(null)),
          onRetry: () => ref.invalidate(readinessProvider(null)),
          builder: (report) => Column(children: [
            ReadinessGauge(value: report.passProbability),
            const SizedBox(height: 12),
            Text(context.tr('readiness')),
          ]),
        ),
      ),
      SectionCard(
        title: context.tr('upcomingLesson'),
        icon: Icons.event_available,
        child: AsyncView(
          value: ref.watch(sessionsProvider),
          onRetry: () => ref.invalidate(sessionsProvider),
          builder: (sessions) {
            final next = sessions
                .where((s) => s.isScheduled && s.endsAt.isAfter(DateTime.now()))
                .firstOrNull;
            if (next == null) return Text(context.tr('noLesson'));
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(next.instructorName),
              subtitle: Text(formatLesson(context, next)),
            );
          },
        ),
      ),
      SectionCard(
        title: context.tr('simulator'),
        icon: Icons.view_in_ar,
        child: FilledButton.icon(
          onPressed: () => ref.read(shellTabProvider.notifier).go(1),
          icon: const Icon(Icons.play_arrow),
          label: Text(context.tr('launch')),
        ),
      ),
    ]);
  }
}
