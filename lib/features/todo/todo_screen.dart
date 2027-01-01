import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/data/models.dart';
import '../../core/data/status_engine.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/color_wheel_dialog.dart';
import '../../core/widgets/motion_helpers.dart';
import '../../core/widgets/status_glyph.dart';
import '../link/link_device_screen.dart';
import '../tutorial/quiet_gram_tutorial.dart';
import 'habit_editor_sheet.dart';
import 'mdi_icon_picker.dart';

enum _TodoFilter { all, habits, tasks, pending, done }

/// S1: To-Do List screen matching the reference layout.
class TodoScreen extends StatefulWidget {
  const TodoScreen({super.key});

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  late DateTime _selectedDate;
  late final ScrollController _dateScrollCtrl;
  bool _searching = false;
  final TextEditingController _searchCtrl = TextEditingController();
  _TodoFilter _filter = _TodoFilter.all;

  // Date strip spans 60 days back and 60 days forward from today.
  static const int _rangeDays = 60;
  static const double _chipWidth = 54;
  static const double _chipSpacing = 8;

  @override
  void initState() {
    super.initState();
    _selectedDate = StatusEngine.dateOnly(DateTime.now());
    _dateScrollCtrl = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerOnSelected());
  }

  void _centerOnSelected() {
    if (!_dateScrollCtrl.hasClients) return;
    final today = StatusEngine.dateOnly(DateTime.now());
    final idx = _rangeDays + _selectedDate.difference(today).inDays;
    final viewWidth = _dateScrollCtrl.position.viewportDimension;
    final target = (idx * (_chipWidth + _chipSpacing)) - (viewWidth - _chipWidth) / 2;
    _dateScrollCtrl.animateTo(
      target.clamp(0.0, _dateScrollCtrl.position.maxScrollExtent),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _dateScrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _headerTitle(DateTime date) {
    final today = StatusEngine.dateOnly(DateTime.now());
    final diff = date.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == -1) return 'Yesterday';
    if (diff == 1) return 'Tomorrow';
    return '${formatDayCode(date.weekday)}, ${DateFormat('d MMM').format(date)}';
  }

  void _showHelpDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Status marks guide'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _helpRow(EntryStatus.done, 'Completed — counts toward %.'),
            _helpRow(EntryStatus.notDone, 'Missed — counts in denominator.'),
            _helpRow(EntryStatus.skipped, 'Skip today — excluded from %.'),
            _helpRow(
              EntryStatus.postponed,
              'Postpone — appears twice tomorrow (never stacks > 2). Excluded from %.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Tap any circle to cycle:\nEmpty → Tick → Cross → Dash → Blue dot → Empty.\nBlue dot only postpones when left selected.',
              style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 6),
            const Text(
              'Habits sync automatically with the Monthly Tracker (tasks stay in To-Do).',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuietGramTutorialScreen(
                    isReplay: true,
                    onComplete: () => Navigator.of(context).pop(),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
            label: const Text('Replay tutorial'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _helpRow(EntryStatus s, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          StatusCircleGlyph(status: s, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Future<void> _openEditor(AppState state, {HabitItem? existing}) async {
    final res = await showHabitEditorSheet(
      context,
      existing: existing,
      defaultAccent: state.todoColor,
      selectedDate: _selectedDate,
    );
    if (res == null) return;
    if (res.deleted && existing != null) {
      await state.deleteHabit(existing.id);
    } else if (existing != null) {
      await state.updateHabit(
        existing.copyWith(
          name: res.name,
          type: res.type,
          schedule: res.schedule,
          colorValue: res.colorValue,
          iconKey: res.iconKey,
          scheduledHour: res.scheduledHour,
          scheduledMinute: res.scheduledMinute,
          clearTime: res.clearTime,
        ),
      );
    } else {
      await state.addHabit(
        name: res.name!,
        type: res.type!,
        schedule: res.schedule!,
        colorValue: res.colorValue!,
        iconKey: res.iconKey!,
        scheduledHour: res.scheduledHour,
        scheduledMinute: res.scheduledMinute,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = ColorUtils.ensureVisibleAccent(
      state.todoColor,
      theme.colorScheme.surface,
    );
    final onAccent = ColorUtils.readableOn(accent);
    final today = StatusEngine.dateOnly(DateTime.now());
    final query = _searchCtrl.text.trim().toLowerCase();
    final animate = effectiveAnimationsEnabled(context, state);

    // Collect shared occurrences (includes postponed carry-over copies!).
    final occurrences = <DailyOccurrence>[];
    for (final h in state.habits) {
      if (query.isNotEmpty && !h.name.toLowerCase().contains(query)) continue;
      if (_filter == _TodoFilter.habits && h.type != ItemType.habit) continue;
      if (_filter == _TodoFilter.tasks && h.type != ItemType.task) continue;
      for (final occ in StatusEngine.occurrencesForHabitOnDate(
        h,
        _selectedDate,
        state.indexedMarks,
      )) {
        if (_filter == _TodoFilter.pending && occ.status != EntryStatus.unmarked) {
          continue;
        }
        if (_filter == _TodoFilter.done && occ.status != EntryStatus.done) {
          continue;
        }
        occurrences.add(occ);
      }
    }

    // Sort timed items chronologically first, untimed items after; preserve tie order.
    final indexed = occurrences.indexed.toList()
      ..sort((a, b) {
        final ta = a.$2.habit.timeSortMinutes;
        final tb = b.$2.habit.timeSortMinutes;
        if (ta != null && tb != null) {
          final cmp = ta.compareTo(tb);
          return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
        }
        if (ta != null) return -1;
        if (tb != null) return 1;
        return a.$1.compareTo(b.$1);
      });
    occurrences
      ..clear()
      ..addAll(indexed.map((e) => e.$2));

    final completionPct = (StatusEngine.completionRatio(
              occurrences,
              today: today,
            ) *
            100)
        .round();
    final allItemsDone = occurrences.isNotEmpty &&
        occurrences.every(
          (o) =>
              state.visualStatusFor(o.habit.id, o.dateKey, o.slot, o.status) ==
              EntryStatus.done,
        );

    return Scaffold(
      appBar: AppBar(
        leading: PopupMenuButton<String>(
          tooltip: 'To-Do options',
          icon: Icon(Icons.notes_rounded, color: accent),
          onSelected: (v) async {
            if (v == 'color') {
              final picked = await showColorWheelDialog(
                context,
                initialColor: state.todoColor,
                title: 'To-Do theme colour',
              );
              if (picked != null) {
                await state.setSectionColor(AppSection.todo, picked);
              }
            } else if (v == 'today') {
              setState(() => _selectedDate = today);
              _centerOnSelected();
            } else if (v == 'link') {
              if (mounted) await LinkDeviceScreen.open(context);
            } else if (v == 'scan_qr') {
              if (mounted) {
                await LinkDeviceScreen.open(
                  context,
                  openScannerImmediately: true,
                );
              }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'color',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.palette_outlined),
                title: Text('Section colour'),
              ),
            ),
            const PopupMenuItem(
              value: 'today',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.today_rounded),
                title: Text('Jump to today'),
              ),
            ),
            const PopupMenuItem(
              value: 'link',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.devices_rounded),
                title: Text('Link a Device'),
              ),
            ),
            const PopupMenuItem(
              value: 'scan_qr',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.qr_code_scanner_rounded),
                title: Text('Scan barcode / QR'),
              ),
            ),
          ],
        ),
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search habits & tasks…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onChanged: (_) => setState(() {}),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _headerTitle(_selectedDate),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 7),
                  PhoenixFeather(
                    size: 18,
                    color: accent,
                    opacity: 0.42,
                    isFlame: allItemsDone,
                  ),
                ],
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) _searchCtrl.clear();
              });
            },
          ),
          PopupMenuButton<_TodoFilter>(
            tooltip: 'Filter',
            icon: Icon(
              Icons.filter_list_rounded,
              color: _filter != _TodoFilter.all ? accent : null,
            ),
            initialValue: _filter,
            onSelected: (f) => setState(() => _filter = f),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _TodoFilter.all, child: Text('All items')),
              PopupMenuItem(value: _TodoFilter.habits, child: Text('Habits only')),
              PopupMenuItem(value: _TodoFilter.tasks, child: Text('Tasks only')),
              PopupMenuItem(value: _TodoFilter.pending, child: Text('Unmarked')),
              PopupMenuItem(value: _TodoFilter.done, child: Text('Done')),
            ],
          ),
          IconButton(
            tooltip: 'Calendar',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked != null && mounted) {
                setState(() => _selectedDate = StatusEngine.dateOnly(picked));
                _centerOnSelected();
              }
            },
          ),
          IconButton(
            tooltip: 'Help',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                children: [
                  // Horizontal scrollable date strip matching reference screenshot.
                  SizedBox(
                    height: 78,
                    child: ListView.separated(
                      controller: _dateScrollCtrl,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      itemCount: _rangeDays * 2 + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: _chipSpacing),
                      itemBuilder: (ctx, i) {
                        final date = today.add(Duration(days: i - _rangeDays));
                        final isSelected =
                            formatDateKey(date) == formatDateKey(_selectedDate);
                        final isToday = formatDateKey(date) == formatDateKey(today);

                        return Material(
                          color: isSelected
                              ? accent
                              : (isDark
                                  ? theme.colorScheme.surface
                                  : theme.colorScheme.surfaceContainerHighest),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => _selectedDate = date),
                            child: Container(
                              width: _chipWidth,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? accent
                                      : (isToday
                                          ? accent.withValues(alpha: 0.65)
                                          : theme.dividerColor.withValues(alpha: 0.5)),
                                  width: isToday && !isSelected ? 1.4 : 0.8,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    formatDayCode(date.weekday),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      letterSpacing: 0.3,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? onAccent.withValues(alpha: 0.85)
                                          : theme.textTheme.bodySmall?.color,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${date.day}',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: isSelected
                                          ? onAccent
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: 16,
                                    height: 2.5,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? onAccent.withValues(alpha: 0.9)
                                          : (isToday ? accent : Colors.transparent),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (occurrences.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                '${occurrences.length} ${occurrences.length == 1 ? 'item' : 'items'}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                allItemsDone
                                    ? '· All done!'
                                    : '· $completionPct%',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: allItemsDone
                                      ? GroveTheme.statusDone
                                      : accent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              if (!allItemsDone)
                                InkWell(
                                  borderRadius: BorderRadius.circular(99),
                                  onTap: () async {
                                    for (final occ in occurrences) {
                                      final cur = state.visualStatusFor(
                                        occ.habit.id,
                                        occ.dateKey,
                                        occ.slot,
                                        occ.status,
                                      );
                                      if (cur == EntryStatus.unmarked) {
                                        await state.setMarkStatus(
                                          habitId: occ.habit.id,
                                          dateKey: occ.dateKey,
                                          slot: occ.slot,
                                          status: EntryStatus.done,
                                        );
                                      }
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ColorUtils.softTint(
                                        state.todoColor,
                                        isDark: isDark,
                                      ),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.done_all_rounded,
                                          size: 14,
                                          color: accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Mark all done',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0.0,
                                end: (completionPct / 100.0).clamp(0.0, 1.0),
                              ),
                              duration: animate
                                  ? const Duration(milliseconds: 380)
                                  : Duration.zero,
                              curve: Curves.easeOutCubic,
                              builder: (_, val, _) => LinearProgressIndicator(
                                value: val,
                                minHeight: 5,
                                backgroundColor:
                                    theme.colorScheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  allItemsDone
                                      ? GroveTheme.statusDone
                                      : accent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: occurrences.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PhoenixMascot(
                                    pose: PhoenixPose.watermark,
                                    size: 86,
                                    color: accent,
                                    animate: false,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    state.habits.isEmpty
                                        ? 'No habits or tasks yet'
                                        : 'Nothing scheduled for this filter',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap + to add a Habit or Task. Habits automatically sync with your Monthly Tracker.',
                                    style: theme.textTheme.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                            itemCount: occurrences.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 9),
                            itemBuilder: (ctx, i) {
                              final occ = occurrences[i];
                              final h = occ.habit;
                              final rawColor = Color(h.colorValue);
                              final itemColor = ColorUtils.ensureVisibleAccent(
                                rawColor,
                                theme.colorScheme.surface,
                              );
                              final displayStatus = state.visualStatusFor(
                                h.id,
                                occ.dateKey,
                                occ.slot,
                                occ.status,
                              );
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: displayStatus == EntryStatus.done
                                        ? GroveTheme.statusDone
                                            .withValues(alpha: 0.35)
                                        : theme.dividerColor
                                            .withValues(alpha: 0.65),
                                  ),
                                ),
                                child: InkWell(
                                  onTap: () => _openEditor(state, existing: h),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: ColorUtils.softTint(
                                            rawColor,
                                            isDark: isDark,
                                          ),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          resolveMdiIcon(h.iconKey),
                                          color: itemColor,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              h.name,
                                              style: theme.textTheme.titleMedium?.copyWith(
                                                fontSize: 15.5,
                                                decoration: displayStatus == EntryStatus.done
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                                color: displayStatus == EntryStatus.done
                                                    ? theme.textTheme.bodySmall?.color
                                                    : theme.colorScheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: ColorUtils.softTint(
                                                      rawColor,
                                                      isDark: isDark,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    h.type == ItemType.habit
                                                        ? 'Habit'
                                                        : 'Task',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: itemColor,
                                                    ),
                                                  ),
                                                ),
                                                if (h.hasScheduledTime)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: theme.colorScheme
                                                          .surfaceContainerHighest,
                                                      borderRadius:
                                                          BorderRadius.circular(6),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.schedule_rounded,
                                                          size: 11.5,
                                                          color: itemColor,
                                                        ),
                                                        const SizedBox(width: 3),
                                                        Text(
                                                          h.formattedTime!,
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: theme
                                                                .colorScheme
                                                                .onSurface,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                if (h.schedule.isRecurring)
                                                  Container(
                                                    padding: const EdgeInsets.all(3),
                                                    decoration: BoxDecoration(
                                                      color: theme.colorScheme
                                                          .surfaceContainerHighest,
                                                      borderRadius:
                                                          BorderRadius.circular(5),
                                                    ),
                                                    child: Icon(
                                                      Icons.repeat_rounded,
                                                      size: 12,
                                                      color: theme
                                                          .textTheme.bodySmall?.color,
                                                    ),
                                                  ),
                                                if (occ.isCarryOver)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: GroveTheme.statusPostponed
                                                          .withValues(alpha: 0.16),
                                                      borderRadius:
                                                          BorderRadius.circular(6),
                                                    ),
                                                    child: const Text(
                                                      'Postponed',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w700,
                                                        color: GroveTheme
                                                            .statusPostponed,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      InkResponse(
                                        key: Key('status_${h.id}_${occ.slot}'),
                                        radius: 24,
                                        onTap: () => state.cycleMarkStatus(
                                          habitId: h.id,
                                          dateKey: occ.dateKey,
                                          slot: occ.slot,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: StatusCircleGlyph(
                                            status: displayStatus,
                                            size: 32,
                                            animate: animate,
                                          ),
                                        ),
                                      ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
          // Subtle non-blocking flying Phoenix when all day's items are done!
          if (allItemsDone)
            Positioned(
              right: 20,
              bottom: 88,
              child: IgnorePointer(
                key: const Key('todo_phoenix_flight'),
                child: animate
                    ? TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutCubic,
                        builder: (ctx, val, child) => Transform.translate(
                          offset: Offset(-val * 36, -val * 54),
                          child: Opacity(
                            opacity: (1.0 - (val - 0.55).clamp(0.0, 0.45) * 1.4)
                                .clamp(0.35, 1.0),
                            child: child,
                          ),
                        ),
                        child: PhoenixMascot(
                          pose: PhoenixPose.flying,
                          size: 46,
                          color: const Color(0xFFF5EBD5),
                          accentColor: const Color(0xFFE86A33),
                          animate: animate,
                        ),
                      )
                    : PhoenixMascot(
                        pose: PhoenixPose.flying,
                        size: 40,
                        color: const Color(0xFFF5EBD5),
                        accentColor: const Color(0xFFE86A33),
                        animate: false,
                      ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'todo_fab',
        backgroundColor: accent,
        foregroundColor: onAccent,
        onPressed: () => _openEditor(state),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
    );
  }
}
