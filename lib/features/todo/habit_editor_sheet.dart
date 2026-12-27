import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/data/models.dart';
import '../../core/theme/color_utils.dart';
import '../../core/widgets/color_wheel_dialog.dart';
import 'mdi_icon_picker.dart';

/// Result returned when saving or deleting a Habit/Task.
class HabitEditorResult {
  const HabitEditorResult({
    this.deleted = false,
    this.name,
    this.type,
    this.schedule,
    this.colorValue,
    this.iconKey,
    this.scheduledHour,
    this.scheduledMinute,
    this.clearTime = false,
  });

  final bool deleted;
  final String? name;
  final ItemType? type;
  final RepeatSchedule? schedule;
  final int? colorValue;
  final String? iconKey;
  final int? scheduledHour;
  final int? scheduledMinute;
  final bool clearTime;
}

Future<HabitEditorResult?> showHabitEditorSheet(
  BuildContext context, {
  HabitItem? existing,
  required Color defaultAccent,
  required DateTime selectedDate,
}) {
  return showModalBottomSheet<HabitEditorResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HabitEditorSheet(
      existing: existing,
      defaultAccent: defaultAccent,
      selectedDate: selectedDate,
    ),
  );
}

class _HabitEditorSheet extends StatefulWidget {
  const _HabitEditorSheet({
    this.existing,
    required this.defaultAccent,
    required this.selectedDate,
  });

  final HabitItem? existing;
  final Color defaultAccent;
  final DateTime selectedDate;

  @override
  State<_HabitEditorSheet> createState() => _HabitEditorSheetState();
}

class _HabitEditorSheetState extends State<_HabitEditorSheet> {
  late final TextEditingController _nameCtrl;
  late ItemType _type;
  late RepeatKind _repeatKind;
  late Set<int> _daysOfWeek;
  late int _dayOfMonth;
  late DateTime _onceDate;
  late Color _color;
  late String _iconKey;
  int? _scheduledHour;
  int? _scheduledMinute;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _type = e?.type ?? ItemType.habit;
    _repeatKind = e?.schedule.kind ?? RepeatKind.daily;
    _daysOfWeek = Set<int>.from(e?.schedule.daysOfWeek ?? [1, 2, 3, 4, 5, 6, 7]);
    _dayOfMonth = e?.schedule.dayOfMonth ?? widget.selectedDate.day;
    _onceDate = e?.schedule.onceDate != null
        ? parseDateKey(e!.schedule.onceDate!)
        : widget.selectedDate;
    _color = e != null ? Color(e.colorValue) : widget.defaultAccent;
    _iconKey = e?.iconKey ?? 'checkCircleOutline';
    _scheduledHour = e?.scheduledHour;
    _scheduledMinute = e?.scheduledMinute;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final initial = (_scheduledHour != null && _scheduledMinute != null)
        ? TimeOfDay(hour: _scheduledHour!, minute: _scheduledMinute!)
        : TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledHour = picked.hour;
        _scheduledMinute = picked.minute;
      });
    }
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a name.');
      return;
    }
    final schedule = RepeatSchedule(
      kind: _repeatKind,
      daysOfWeek: _repeatKind == RepeatKind.weekly
          ? (_daysOfWeek.isEmpty ? [widget.selectedDate.weekday] : _daysOfWeek.toList())
          : (_repeatKind == RepeatKind.weekdays
              ? const [1, 2, 3, 4, 5]
              : const [1, 2, 3, 4, 5, 6, 7]),
      dayOfMonth: _repeatKind == RepeatKind.monthly ? _dayOfMonth : null,
      onceDate: _repeatKind == RepeatKind.once ? formatDateKey(_onceDate) : null,
    );
    final hasTime = _scheduledHour != null && _scheduledMinute != null;
    Navigator.pop(
      context,
      HabitEditorResult(
        name: name,
        type: _type,
        schedule: schedule,
        colorValue: _color.toARGB32(),
        iconKey: _iconKey,
        scheduledHour: _scheduledHour,
        scheduledMinute: _scheduledMinute,
        clearTime: !hasTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existing != null;
    final fgOnColor = ColorUtils.readableOn(_color);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  isEdit ? 'Edit item' : 'New habit or task',
                  style: theme.textTheme.titleLarge,
                ),
                const Spacer(),
                if (isEdit)
                  IconButton(
                    tooltip: 'Delete item',
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: Colors.redAccent,
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete item?'),
                          content: Text(
                            'Delete "${widget.existing!.name}" and all its marks from both To-Do and Tracker?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true && context.mounted) {
                        Navigator.pop(
                          context,
                          const HabitEditorResult(deleted: true),
                        );
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                // Icon picker button
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final picked = await showMdiIconPicker(
                      context,
                      selectedKey: _iconKey,
                      accentColor: _color,
                    );
                    if (picked != null && mounted) {
                      setState(() => _iconKey = picked);
                    }
                  },
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: ColorUtils.softTint(_color, isDark: isDark),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _color.withValues(alpha: 0.6)),
                    ),
                    child: Icon(
                      resolveMdiIcon(_iconKey),
                      color: ColorUtils.ensureVisibleAccent(
                        _color,
                        theme.colorScheme.surface,
                      ),
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      hintText: 'e.g. Morning walk, Physics study',
                      errorText: _error,
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showMdiIconPicker(
                        context,
                        selectedKey: _iconKey,
                        accentColor: _color,
                      );
                      if (picked != null && mounted) {
                        setState(() => _iconKey = picked);
                      }
                    },
                    icon: const Icon(Icons.apps_rounded, size: 18),
                    label: const Text('Pick icon'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showColorWheelDialog(
                        context,
                        initialColor: _color,
                        title: 'Item colour',
                      );
                      if (picked != null && mounted) {
                        setState(() => _color = picked);
                      }
                    },
                    icon: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black26),
                      ),
                    ),
                    label: const Text('Colour wheel'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Type', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            SegmentedButton<ItemType>(
              segments: const [
                ButtonSegment(
                  value: ItemType.habit,
                  icon: Icon(Icons.repeat_rounded, size: 18),
                  label: Text('Habit'),
                ),
                ButtonSegment(
                  value: ItemType.task,
                  icon: Icon(Icons.task_alt_rounded, size: 18),
                  label: Text('Task'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            Text('Repeat schedule', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in const [
                  (RepeatKind.daily, 'Daily'),
                  (RepeatKind.weekdays, 'Weekdays'),
                  (RepeatKind.weekly, 'Weekly'),
                  (RepeatKind.monthly, 'Monthly'),
                  (RepeatKind.once, 'Once'),
                ])
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _repeatKind == entry.$1,
                    onSelected: (_) => setState(() => _repeatKind = entry.$1),
                  ),
              ],
            ),
            if (_repeatKind == RepeatKind.weekly) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text(
                        formatDayCode(day),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      selected: _daysOfWeek.contains(day),
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _daysOfWeek.add(day);
                          } else if (_daysOfWeek.length > 1) {
                            _daysOfWeek.remove(day);
                          }
                        });
                      },
                    ),
                ],
              ),
            ],
            if (_repeatKind == RepeatKind.monthly) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('Day of month:'),
                  const SizedBox(width: 12),
                  DropdownButton<int>(
                    value: _dayOfMonth,
                    items: [
                      for (int d = 1; d <= 31; d++)
                        DropdownMenuItem(value: d, child: Text('$d')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dayOfMonth = v);
                    },
                  ),
                ],
              ),
            ],
            if (_repeatKind == RepeatKind.once) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _onceDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null && mounted) {
                    setState(() => _onceDate = picked);
                  }
                },
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text(
                  '${formatDayCode(_onceDate.weekday)}, ${DateFormat('d MMM yyyy').format(_onceDate)}',
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Time (optional)', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('habit_time_picker_btn'),
                    onPressed: _pickTime,
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      side: BorderSide(
                        color: (_scheduledHour != null && _scheduledMinute != null)
                            ? _color.withValues(alpha: 0.7)
                            : theme.dividerColor,
                      ),
                      backgroundColor:
                          (_scheduledHour != null && _scheduledMinute != null)
                              ? ColorUtils.softTint(_color, isDark: isDark)
                              : null,
                    ),
                    icon: Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: (_scheduledHour != null && _scheduledMinute != null)
                          ? ColorUtils.ensureVisibleAccent(
                              _color,
                              theme.colorScheme.surface,
                            )
                          : theme.textTheme.bodySmall?.color,
                    ),
                    label: Text(
                      (_scheduledHour != null && _scheduledMinute != null)
                          ? HabitItem.formatTime(
                              _scheduledHour!,
                              _scheduledMinute!,
                            )
                          : 'Set a time',
                      style: TextStyle(
                        fontWeight:
                            (_scheduledHour != null && _scheduledMinute != null)
                                ? FontWeight.w700
                                : FontWeight.w500,
                        color:
                            (_scheduledHour != null && _scheduledMinute != null)
                                ? ColorUtils.ensureVisibleAccent(
                                    _color,
                                    theme.colorScheme.surface,
                                  )
                                : theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ),
                ),
                if (_scheduledHour != null && _scheduledMinute != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('habit_time_clear_btn'),
                    tooltip: 'Clear time',
                    onPressed: () => setState(() {
                      _scheduledHour = null;
                      _scheduledMinute = null;
                    }),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _color,
                  foregroundColor: fgOnColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
                child: Text(
                  isEdit ? 'Save changes' : 'Add item',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
