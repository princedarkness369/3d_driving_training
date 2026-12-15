import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import 'trainee_dashboard_screen.dart';

/// S-07: conflict-free booking. The server enforces the overlap rule.
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key});

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  int? _instructorId;
  DateTime? _date;
  TimeOfDay? _time;
  int _minutes = 60;
  bool _busy = false;
  String? _error;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _book() async {
    final booking = BookingModel(
      instructorId: _instructorId!,
      start: DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute),
      minutes: _minutes,
    );
    if (!booking.sameDay) {
      setState(() => _error = context.tr('invalid'));
      return;
    }
    await _run(() => ref.read(sessionRepositoryProvider).book(booking), context.tr('booked'));
  }

  Future<void> _run(Future<void> Function() action, [String? success]) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      ref.invalidate(sessionsProvider);
      if (success != null) showMessage(context, success);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _instructorId != null && _date != null && _time != null && !_busy;
    return CardGrid(children: [
      SectionCard(
        title: context.tr('bookLesson'),
        icon: Icons.edit_calendar,
        child: AsyncView(
          value: ref.watch(instructorsProvider),
          onRetry: () => ref.invalidate(instructorsProvider),
          builder: (instructors) {
            if (instructors.isEmpty) return Text(context.tr('noInstructors'));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _instructorId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('instructor')),
                  items: [
                    for (final i in instructors)
                      DropdownMenuItem(
                        value: i.instructorId,
                        child: Text(
                          [i.fullName, ?i.vehiclePlate].join(' - '),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _instructorId = value),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(_date == null
                      ? context.tr('date')
                      : DateFormat.yMMMEd(context.lang).format(_date!)),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(_time?.format(context) ?? context.tr('time')),
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: [
                    for (final m in const [45, 60, 90])
                      ButtonSegment(value: m, label: Text('$m ${context.tr('minutes')}')),
                  ],
                  selected: {_minutes},
                  onSelectionChanged: (v) => setState(() => _minutes = v.first),
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                FilledButton.icon(
                  onPressed: ready ? _book : null,
                  icon: const Icon(Icons.check),
                  label: Text(context.tr('confirm')),
                ),
              ],
            );
          },
        ),
      ),
      SectionCard(
        title: context.tr('myLessons'),
        icon: Icons.list_alt,
        child: AsyncView(
          value: ref.watch(sessionsProvider),
          onRetry: () => ref.invalidate(sessionsProvider),
          builder: (sessions) => sessions.isEmpty
              ? Text(context.tr('noSessions'))
              : Column(children: [
                  for (final s in sessions.reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.instructorName),
                      subtitle: Text('${formatLesson(context, s)}\n${context.tr(s.status)}'),
                      trailing: s.isScheduled && s.startsAt.isAfter(DateTime.now())
                          ? IconButton(
                              tooltip: context.tr('cancel'),
                              icon: const Icon(Icons.event_busy),
                              onPressed: _busy
                                  ? null
                                  : () => _run(() => ref
                                      .read(sessionRepositoryProvider)
                                      .cancel(s.sessionId)),
                            )
                          : null,
                    ),
                ]),
        ),
      ),
    ]);
  }
}
