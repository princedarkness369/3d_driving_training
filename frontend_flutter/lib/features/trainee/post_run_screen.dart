import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';

/// S-06: score, timestamped violations and readiness change.
class PostRunScreen extends StatelessWidget {
  const PostRunScreen({super.key, required this.run});

  final SimRunModel run;

  static String _clock(double seconds) {
    final s = seconds.round();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final totals = <String, int>{};
    for (final v in run.violations) {
      totals[v.code] = (totals[v.code] ?? 0) + v.penalty;
    }
    final before = run.readinessBefore, after = run.readinessAfter;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('results'))),
      body: SafeArea(
        child: CardGrid(children: [
          SectionCard(
            title: context.tr('score'),
            icon: Icons.emoji_events_outlined,
            child: Column(children: [
              Text('${run.score}/100',
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.displaySmall),
              Text('${context.tr('duration')}: ${_clock(run.durationSeconds.toDouble())}'),
              Text('${context.tr('collisions')}: ${run.collisionsCount}'),
              Text('${context.tr('violations')}: ${run.rulesViolated}'),
            ]),
          ),
          SectionCard(
            title: context.tr('breakdown'),
            icon: Icons.pie_chart_outline,
            child: totals.isEmpty
                ? Text(context.tr('noViolations'))
                : Column(children: [
                    for (final entry in totals.entries)
                      Row(children: [
                        Expanded(child: Text(context.tr(entry.key))),
                        Text('-${entry.value}', textDirection: TextDirection.ltr),
                      ]),
                  ]),
          ),
          if (before != null && after != null)
            SectionCard(
              title: context.tr('impact'),
              icon: after >= before ? Icons.trending_up : Icons.trending_down,
              child: Text(
                '${before.toStringAsFixed(1)}%  >  ${after.toStringAsFixed(1)}%',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          SectionCard(
            title: context.tr('violations'),
            icon: Icons.report_outlined,
            child: run.violations.isEmpty
                ? Text(context.tr('noViolations'))
                : Column(children: [
                    for (final v in run.violations)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(_clock(v.atSecond)),
                        title: Text(context.tr(v.code)),
                        subtitle: v.speedKmh == null ? null : Text('${v.speedKmh!.round()} km/h'),
                        trailing: Text('-${v.penalty}', textDirection: TextDirection.ltr),
                      ),
                  ]),
          ),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.check),
        label: Text(context.tr('done')),
      ),
    );
  }
}
