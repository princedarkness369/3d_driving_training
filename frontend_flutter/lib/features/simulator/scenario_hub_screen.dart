import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../trainee/trainee_dashboard_screen.dart';
import 'simulator_host_screen.dart';

/// S-04: choose a scenario, environment and optional linked lesson.
class ScenarioHubScreen extends ConsumerStatefulWidget {
  const ScenarioHubScreen({super.key});

  @override
  ConsumerState<ScenarioHubScreen> createState() => _ScenarioHubScreenState();
}

class _ScenarioHubScreenState extends ConsumerState<ScenarioHubScreen> {
  String _camera = 'CHASE';
  String _time = 'DAY';
  String _density = 'MEDIUM';
  int? _lessonId;

  Widget _choice(String labelKey, List<String> values, String selected, ValueChanged<String> set) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr(labelKey)),
          const SizedBox(height: 4),
          SegmentedButton<String>(
            segments: [
              for (final v in values) ButtonSegment(value: v, label: Text(context.tr(v))),
            ],
            selected: {selected},
            onSelectionChanged: (s) => setState(() => set(s.first)),
          ),
        ]),
      );

  Future<void> _start(SimScenarioModel scenario, int? lessonId) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SimulatorHostScreen(
        scenario: scenario,
        cameraMode: _camera,
        timeOfDay: _time,
        npcDensity: _density,
        trainingSessionId: lessonId,
      ),
    ));
    if (!mounted) return;
    ref.invalidate(readinessProvider(null));
    ref.invalidate(sessionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final lessons = (ref.watch(sessionsProvider).value ?? const <TrainingSessionModel>[])
        .where((s) => s.isScheduled)
        .toList();
    final lessonId = lessons.any((s) => s.sessionId == _lessonId) ? _lessonId : null;
    final preselected = ref.watch(selectedScenarioProvider);

    return AsyncView(
      value: ref.watch(scenariosProvider),
      onRetry: () => ref.invalidate(scenariosProvider),
      builder: (scenarios) {
        if (scenarios.isEmpty) return Center(child: Text(context.tr('noScenarios')));
        final selected = scenarios.where((s) => s.code == preselected).firstOrNull ?? scenarios.first;
        return CardGrid(children: [
          SectionCard(
            title: context.tr('chooseScenario'),
            icon: Icons.map_outlined,
            child: Column(children: [
              for (final s in scenarios)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  selected: s.code == selected.code,
                  leading: Icon(s.code == selected.code
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked),
                  title: Text(s.title(context.lang)),
                  subtitle: Text('${context.tr(s.difficulty)}  |  ${s.speedLimitKmh} km/h\n'
                      '${s.description(context.lang)}'),
                  onTap: () => ref.read(selectedScenarioProvider.notifier).select(s.code),
                ),
            ]),
          ),
          SectionCard(
            title: selected.title(context.lang),
            icon: Icons.tune,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _choice('camera', const ['CHASE', 'COCKPIT'], _camera, (v) => _camera = v),
              _choice('timeOfDay', const ['DAY', 'SUNSET'], _time, (v) => _time = v),
              _choice('traffic', const ['NONE', 'LOW', 'MEDIUM'], _density, (v) => _density = v),
              DropdownButtonFormField<int?>(
                key: ValueKey(lessonId),
                initialValue: lessonId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('linkLesson')),
                items: [
                  DropdownMenuItem(child: Text(context.tr('freePractice'))),
                  for (final s in lessons)
                    DropdownMenuItem(
                      value: s.sessionId,
                      child: Text(formatLesson(context, s), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _lessonId = v),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _start(selected, lessonId),
                icon: const Icon(Icons.play_arrow),
                label: Text(context.tr('start')),
              ),
              const SizedBox(height: 8),
              Text(context.tr('keysHint'), style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ]);
      },
    );
  }
}
