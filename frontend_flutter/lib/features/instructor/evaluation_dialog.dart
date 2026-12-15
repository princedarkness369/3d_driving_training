import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

/// Returns true once the evaluation is stored.
Future<bool> showEvaluationDialog(BuildContext context, TrainingSessionModel session) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EvaluationDialog(session: session),
    ) ??
    false;

/// Mandatory four-skill rubric. It can only be closed without saving after a
/// failed submission, and the lesson then stays open.
class EvaluationDialog extends ConsumerStatefulWidget {
  const EvaluationDialog({super.key, required this.session});

  final TrainingSessionModel session;

  @override
  ConsumerState<EvaluationDialog> createState() => _EvaluationDialogState();
}

class _EvaluationDialogState extends ConsumerState<EvaluationDialog> {
  static const _skills = ['parking', 'priority', 'steering', 'compliance'];
  // Each skill must be set deliberately before submitting.
  final Map<String, int> _scores = {};
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final notes = _notes.text.trim();
      await ref.read(sessionRepositoryProvider).evaluate(
            widget.session.sessionId,
            SkillEvaluationModel(
              parkingScore: _scores['parking']!,
              priorityScore: _scores['priority']!,
              steeringControl: _scores['steering']!,
              trafficCompliance: _scores['compliance']!,
              instructorNotes: notes.isEmpty ? null : notes,
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(context.tr('evaluation')),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final skill in _skills) ...[
                  Row(children: [
                    Expanded(child: Text(context.tr(skill))),
                    Text('${_scores[skill] ?? '-'}'),
                  ]),
                  Slider(
                    value: (_scores[skill] ?? 0).toDouble(),
                    max: 100,
                    divisions: 20,
                    label: '${_scores[skill] ?? 0}',
                    onChanged: (v) => setState(() => _scores[skill] = v.round()),
                  ),
                ],
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: InputDecoration(labelText: context.tr('notes')),
                ),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ]),
            ),
          ),
          actions: [
            if (_error != null)
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(context.tr('later')),
              ),
            FilledButton(
              onPressed: _busy || _scores.length < _skills.length ? null : _submit,
              child: Text(context.tr('submit')),
            ),
          ],
        ),
      );
}
