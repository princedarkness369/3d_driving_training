import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../trainee/readiness_screen.dart';
import '../trainee/trainee_dashboard_screen.dart';
import 'live_session_screen.dart';

void openTrainee(BuildContext context, int traineeId, String name) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TraineeInspectionScreen(traineeId: traineeId, name: name)));

/// S-09, first tab: today's timeline and other open lessons.
class ScheduleView extends ConsumerWidget {
  const ScheduleView({super.key});

  Widget _tile(BuildContext context, WidgetRef ref, TrainingSessionModel s) {
    final started = !s.startsAt.isAfter(DateTime.now());
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(s.traineeName),
      subtitle: Text([
        formatLesson(context, s),
        context.tr(s.status),
        '${context.tr('simRuns')}: ${s.simRunCount}',
        if (s.bestSimScore != null) '${context.tr('bestScore')}: ${s.bestSimScore}',
      ].join('\n')),
      onTap: () => openTrainee(context, s.traineeId, s.traineeName),
      trailing: !s.isScheduled
          ? Icon(s.evaluated ? Icons.task_alt : Icons.block)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (started)
                IconButton.filled(
                  tooltip: context.tr('liveLesson'),
                  icon: const Icon(Icons.play_arrow),
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => LiveSessionScreen(session: s)));
                    if (context.mounted) ref.invalidate(sessionsProvider);
                  },
                ),
              IconButton(
                tooltip: context.tr('cancel'),
                icon: const Icon(Icons.event_busy),
                onPressed: () async {
                  try {
                    await ref.read(sessionRepositoryProvider).cancel(s.sessionId);
                    if (context.mounted) ref.invalidate(sessionsProvider);
                  } catch (error) {
                    if (context.mounted) showMessage(context, '$error');
                  }
                },
              ),
            ]),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
        value: ref.watch(sessionsProvider),
        onRetry: () => ref.invalidate(sessionsProvider),
        builder: (sessions) {
          final now = DateTime.now();
          final today = sessions.where((s) => DateUtils.isSameDay(s.startsAt, now)).toList();
          final open = sessions
              .where((s) => s.isScheduled && !DateUtils.isSameDay(s.startsAt, now))
              .toList();
          Widget list(List<TrainingSessionModel> items) => items.isEmpty
              ? Text(context.tr('noSessions'))
              : Column(children: [for (final s in items) _tile(context, ref, s)]);
          return RefreshIndicator(
            onRefresh: () => ref.refresh(sessionsProvider.future),
            child: CardGrid(children: [
              SectionCard(
                title: '${context.tr('today')} - ${DateFormat.yMMMd(context.lang).format(now)}',
                icon: Icons.today,
                child: list(today),
              ),
              SectionCard(title: context.tr('upcoming'), icon: Icons.upcoming, child: list(open)),
            ]),
          );
        },
      );
}

/// S-09, second tab: trainees who have a lesson with this instructor.
class RosterView extends ConsumerWidget {
  const RosterView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
        value: ref.watch(sessionsProvider),
        onRetry: () => ref.invalidate(sessionsProvider),
        builder: (sessions) {
          final roster = {
            for (final s in sessions)
              if (s.status != 'Cancelled') s.traineeId: s.traineeName,
          };
          if (roster.isEmpty) return Center(child: Text(context.tr('noTrainees')));
          return ListView(children: [
            for (final entry in roster.entries)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(entry.value),
                subtitle: Text(context.tr('inspect')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openTrainee(context, entry.key, entry.value),
              ),
          ]);
        },
      );
}

/// Pre-lesson inspection: readiness report plus 3D simulator runs.
class TraineeInspectionScreen extends ConsumerWidget {
  const TraineeInspectionScreen({super.key, required this.traineeId, required this.name});

  final int traineeId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(name)),
        body: SafeArea(
          child: ReadinessView(traineeId: traineeId, extra: [
            SectionCard(
              title: context.tr('simRuns'),
              icon: Icons.view_in_ar,
              child: AsyncView(
                value: ref.watch(traineeRunsProvider(traineeId)),
                onRetry: () => ref.invalidate(traineeRunsProvider(traineeId)),
                builder: (runs) => runs.isEmpty
                    ? Text(context.tr('noRuns'))
                    : Column(children: [
                        for (final run in runs)
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text('${context.tr('score')}: ${run.score}'),
                            subtitle: Text(
                                '${DateFormat.yMMMd(context.lang).add_Hm().format(run.playedAt)}'
                                '  ${run.scenarioCode}'),
                            children: [
                              if (run.violations.isEmpty) Text(context.tr('noViolations')),
                              for (final v in run.violations)
                                ListTile(
                                  dense: true,
                                  title: Text(context.tr(v.code)),
                                  trailing: Text('${v.atSecond.round()} s'),
                                ),
                            ],
                          ),
                      ]),
              ),
            ),
          ]),
        ),
      );
}
