import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

/// S-08: AI readiness report. A null [traineeId] shows the signed-in trainee.
class ReadinessView extends ConsumerWidget {
  const ReadinessView({super.key, this.traineeId, this.extra = const []});

  final int? traineeId;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView<ReadinessReportModel>(
      value: ref.watch(readinessProvider(traineeId)),
      onRetry: () => ref.invalidate(readinessProvider(traineeId)),
      builder: (report) => CardGrid(children: [
        SectionCard(
          title: context.tr('readiness'),
          icon: Icons.speed,
          child: ReadinessGauge(value: report.passProbability),
        ),
        SectionCard(
          title: context.tr('breakdown'),
          icon: Icons.bar_chart,
          child: Column(children: [
            ScoreBar(label: context.tr('simScore'), value: report.simComponent),
            ScoreBar(label: context.tr('evalScore'), value: report.evalComponent),
            ScoreBar(label: context.tr('gpsScore'), value: report.gpsComponent),
            ScoreBar(label: context.tr('progressScore'), value: report.progressComponent),
            if (report.evalComponent == 0)
              Text(context.tr('coldStart'), style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        SectionCard(
          title: context.tr('trend'),
          icon: Icons.show_chart,
          child: AsyncView(
            value: ref.watch(historyProvider(traineeId)),
            onRetry: () => ref.invalidate(historyProvider(traineeId)),
            builder: (history) => history.isEmpty
                ? Text(context.tr('noData'))
                : Semantics(
                    label: history.map((r) => '${r.passProbability.round()}%').join(', '),
                    child: SizedBox(
                      height: 160,
                      child: CustomPaint(
                        painter: TrendPainter(
                          [for (final r in history) r.passProbability],
                          Theme.of(context).colorScheme.primary,
                          Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        SectionCard(
          title: context.tr('recommended'),
          icon: Icons.tips_and_updates_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // The engine of specification chapter 9 writes this text in English.
            Text(report.recommendation, textDirection: TextDirection.ltr),
            if (traineeId == null && report.recommendedScenarioCode != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  ref
                      .read(selectedScenarioProvider.notifier)
                      .select(report.recommendedScenarioCode);
                  ref.read(shellTabProvider.notifier).go(1);
                },
                icon: const Icon(Icons.play_arrow),
                label: Text(context.tr('launch')),
              ),
            ],
          ]),
        ),
        ...extra,
      ]),
    );
  }
}

/// Line chart of values from 0 to 100, oldest on the left.
class TrendPainter extends CustomPainter {
  TrendPainter(this.values, this.line, this.grid);

  final List<double> values;
  final Color line;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    Offset point(int i) => Offset(
          values.length == 1 ? size.width / 2 : 4 + (size.width - 8) * i / (values.length - 1),
          size.height * (1 - values[i].clamp(0, 100) / 100),
        );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(point(i), 4, Paint()..color = line);
    }
  }

  @override
  bool shouldRepaint(TrendPainter old) => old.values != values || old.line != line;
}
