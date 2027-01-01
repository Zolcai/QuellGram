import 'package:flutter/material.dart';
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
import '../todo/habit_editor_sheet.dart';

/// S2: Monthly Habit Tracker — works cleanly in BOTH portrait and landscape!
/// - Portrait (< 700px): Clean, breathable layout with compact month/year
///   stepper pill (tap month to open full 2x6 grid picker), spacious 38px dark
///   square cells, pinned habit names, and roomy stacked report cards.
/// - Landscape (>= 700px): Editorial paper tracker layout matching reference
///   with full 2x6 month grid beside title and 3-column footer.
/// - Habits ONLY (Tasks stay in To-Do). Marks auto-sync both ways in real time.
class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  static const List<String> _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  late int _year;
  late int _month;
  final ScrollController _hScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollNearToday());
  }

  void _scrollNearToday() {
    if (!_hScrollCtrl.hasClients) return;
    final now = DateTime.now();
    if (_year != now.year || _month != now.month) return;
    final target = ((now.day - 4).clamp(0, 31)) * 38.0;
    _hScrollCtrl.animateTo(
      target.clamp(0.0, _hScrollCtrl.position.maxScrollExtent),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _hScrollCtrl.dispose();
    super.dispose();
  }

  void _stepMonth(int delta) {
    final dt = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = dt.year;
      _month = dt.month;
    });
  }

  Future<void> _showMonthPickerSheet(Color accent, Color onAccent) async {
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Select month', style: theme.textTheme.titleLarge),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () {
                            setState(() => _year--);
                            setSheet(() {});
                          },
                        ),
                        Text(
                          '$_year',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () {
                            setState(() => _year++);
                            setSheet(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.1,
                  ),
                  itemCount: 12,
                  itemBuilder: (_, i) {
                    final m = i + 1;
                    final selected = m == _month;
                    return Material(
                      color: selected
                          ? accent
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() => _month = m);
                          Navigator.pop(ctx);
                        },
                        child: Center(
                          child: Text(
                            _months[i],
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? onAccent
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editTextDialog({
    required String title,
    required String initial,
    required Future<void> Function(String) onSave,
    bool multiline = false,
  }) async {
    final ctrl = TextEditingController(text: initial);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: multiline ? 4 : 1,
          decoration: const InputDecoration(hintText: 'Write here…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (res != null) {
      await onSave(res);
    }
  }

  Future<void> _openHabitEditor(AppState state, {HabitItem? existing}) async {
    final res = await showHabitEditorSheet(
      context,
      existing: existing,
      defaultAccent: state.trackerColor,
      selectedDate: DateTime(_year, _month, 1),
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
        type: ItemType.habit,
        schedule: res.schedule!,
        colorValue: res.colorValue!,
        iconKey: res.iconKey!,
        scheduledHour: res.scheduledHour,
        scheduledMinute: res.scheduledMinute,
      );
    }
  }

  Future<void> _openReorderSheet(AppState state) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer<AppState>(
        builder: (context, s, _) {
          final habitsOnly =
              s.habits.where((h) => h.type == ItemType.habit).toList();
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      Text(
                        'Reorder habits',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    itemCount: habitsOnly.length,
                    onReorder: (oldIdx, newIdx) {
                      final oldGlobal = s.habits.indexOf(habitsOnly[oldIdx]);
                      final adjNew = newIdx > oldIdx ? newIdx - 1 : newIdx;
                      final newGlobal = s.habits.indexOf(habitsOnly[adjNew]);
                      s.reorderHabits(
                        oldGlobal,
                        newGlobal > oldGlobal ? newGlobal + 1 : newGlobal,
                      );
                    },
                    itemBuilder: (_, i) {
                      final h = habitsOnly[i];
                      return ListTile(
                        key: ValueKey('reorder_${h.id}'),
                        leading: CircleAvatar(
                          radius: 8,
                          backgroundColor: Color(h.colorValue),
                        ),
                        title: Text(h.name),
                        trailing: const Icon(Icons.drag_handle_rounded),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = ColorUtils.ensureVisibleAccent(
      state.trackerColor,
      theme.colorScheme.surface,
    );
    final onAccent = ColorUtils.readableOn(accent);
    final today = StatusEngine.dateOnly(DateTime.now());
    final daysCount = StatusEngine.daysInMonth(_year, _month);
    final meta = state.trackerMetaFor(_year, _month);
    final animate = effectiveAnimationsEnabled(context, state);

    // STRICT: Only Habits appear in Monthly Tracker (Tasks stay in To-Do).
    final habitsOnly =
        state.habits.where((h) => h.type == ItemType.habit).toList();
    final monthRatio = StatusEngine.monthCompletion(
      habitsOnly,
      _year,
      _month,
      state.indexedMarks,
      today: today,
    );
    final consistencyPct = (monthRatio * 100).round();
    final highlights = StatusEngine.monthlyHighlights(
      habitsOnly,
      _year,
      _month,
      state.indexedMarks,
      today: today,
    );
    final showTwoDayAlert = StatusEngine.needsTwoDayReminder(
      habitsOnly,
      state.indexedMarks,
      today: today,
    );

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 700;
    final habitColWidth = isWide ? 186.0 : 128.0;
    final cellSize = isWide ? 36.0 : 38.0;
    final resultColWidth = isWide ? 68.0 : 62.0;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header: spacious portrait pill vs landscape editorial 2x6 grid
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, isWide ? 14 : 16, 16, 12),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildTitleAndMotto(
                              state,
                              theme,
                              accent,
                              animate,
                            ),
                          ),
                          const SizedBox(width: 20),
                          _buildLandscapeMonthGrid(
                            theme,
                            accent,
                            onAccent,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTitleAndMotto(state, theme, accent, animate),
                          const SizedBox(height: 14),
                          _buildPortraitMonthBar(theme, accent, onAccent, daysCount),
                        ],
                      ),
              ),
            ),

            // Clean horizontally scrollable action toolbar (never wraps awkwardly!)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ColorUtils.softTint(
                          state.trackerColor,
                          isDark: isDark,
                        ),
                        foregroundColor: accent,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () => _openHabitEditor(state),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add habit'),
                    ),
                    if (habitsOnly.length > 1) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => _openReorderSheet(state),
                        icon: const Icon(Icons.swap_vert_rounded, size: 18),
                        label: const Text('Reorder'),
                      ),
                    ],
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () async {
                        final picked = await showColorWheelDialog(
                          context,
                          initialColor: state.trackerColor,
                          title: 'Tracker theme colour',
                        );
                        if (picked != null) {
                          await state.setSectionColor(AppSection.tracker, picked);
                        }
                      },
                      icon: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: state.trackerColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      label: const Text('Colour'),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sync_rounded, size: 14, color: accent),
                          const SizedBox(width: 5),
                          Text(
                            'Auto-synced with To-Do',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => LinkDeviceScreen.open(context),
                      icon: const Icon(Icons.devices_rounded, size: 17),
                      label: const Text('Link'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => LinkDeviceScreen.open(
                        context,
                        openScannerImmediately: true,
                      ),
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                      label: const Text('Scan QR'),
                    ),
                  ],
                ),
              ),
            ),

            // Micro hint above table in portrait mode
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${habitsOnly.length} ${habitsOnly.length == 1 ? 'habit' : 'habits'} · $daysCount days${StatusEngine.isLeapYear(_year) && _month == 2 ? ' (leap)' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!isWide) ...[
                      const SizedBox(width: 8),
                      Text(
                        'Swipe dates →',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Main Tracker Grid
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: habitsOnly.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 38,
                          ),
                          child: Column(
                            children: [
                              PhoenixMascot(
                                pose: PhoenixPose.watermark,
                                size: 74,
                                color: accent,
                                animate: false,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No habits tracked yet',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Add a Habit here or in To-Do — marks sync automatically on both screens.',
                                style: theme.textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // FIXED LEFT COLUMN: Habit names
                            SizedBox(
                              width: habitColWidth,
                              child: Column(
                                children: [
                                  Container(
                                    height: 50,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    alignment: Alignment.centerLeft,
                                    decoration: BoxDecoration(
                                      color: theme
                                          .colorScheme.surfaceContainerHighest,
                                      border: Border(
                                        right: BorderSide(
                                          color: theme.dividerColor,
                                        ),
                                        bottom: BorderSide(
                                          color: theme.dividerColor,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'HABIT',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.0,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  for (final h in habitsOnly)
                                    InkWell(
                                      onTap: () =>
                                          _openHabitEditor(state, existing: h),
                                      child: Container(
                                        height: cellSize,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        alignment: Alignment.centerLeft,
                                        decoration: BoxDecoration(
                                          border: Border(
                                            right: BorderSide(
                                              color: theme.dividerColor,
                                            ),
                                            bottom: BorderSide(
                                              color: theme.dividerColor
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: Color(h.colorValue),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                h.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: isWide ? 12.5 : 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            // HORIZONTALLY SCROLLABLE DAY COLUMNS
                            Expanded(
                              child: Scrollbar(
                                controller: _hScrollCtrl,
                                thumbVisibility: isWide,
                                child: SingleChildScrollView(
                                  controller: _hScrollCtrl,
                                  scrollDirection: Axis.horizontal,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: List.generate(daysCount, (idx) {
                                          final day = idx + 1;
                                          final dt = DateTime(_year, _month, day);
                                          final isToday =
                                              formatDateKey(dt) ==
                                              formatDateKey(today);
                                          return Container(
                                            width: cellSize,
                                            height: 50,
                                            decoration: BoxDecoration(
                                              color: isToday
                                                  ? accent.withValues(alpha: 0.24)
                                                  : theme.colorScheme
                                                      .surfaceContainerHighest,
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor
                                                      .withValues(alpha: 0.45),
                                                ),
                                                bottom: BorderSide(
                                                  color: theme.dividerColor,
                                                ),
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  formatDayCode(dt.weekday),
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    letterSpacing: 0.2,
                                                    fontWeight: FontWeight.w700,
                                                    color: isToday
                                                        ? accent
                                                        : theme.textTheme
                                                            .bodySmall?.color,
                                                  ),
                                                ),
                                                const SizedBox(height: 1),
                                                Text(
                                                  '$day',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: isToday
                                                        ? accent
                                                        : theme.colorScheme
                                                            .onSurface,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }),
                                      ),

                                      // Dark square tap-cycle cells synced live with To-Do
                                      for (final h in habitsOnly)
                                        Row(
                                          children: List.generate(daysCount, (idx) {
                                            final day = idx + 1;
                                            final dt = DateTime(_year, _month, day);
                                            final dateKey = formatDateKey(dt);
                                            final occs = StatusEngine
                                                .occurrencesForHabitOnDate(
                                              h,
                                              dt,
                                              state.indexedMarks,
                                            );
                                            final isSplit = occs.length == 2;
                                            final isToday =
                                                dateKey == formatDateKey(today);
                                            final cellBg = isDark
                                                ? const Color(0xFF0F1311)
                                                : theme.colorScheme
                                                    .surfaceContainerHighest
                                                    .withValues(alpha: 0.42);

                                            return Container(
                                              key: Key('cell_${h.id}_$dateKey'),
                                              width: cellSize,
                                              height: cellSize,
                                              padding: const EdgeInsets.all(2.5),
                                              decoration: BoxDecoration(
                                                color: isToday
                                                    ? accent.withValues(alpha: 0.14)
                                                    : null,
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor
                                                        .withValues(alpha: 0.35),
                                                  ),
                                                  bottom: BorderSide(
                                                    color: theme.dividerColor
                                                        .withValues(alpha: 0.55),
                                                  ),
                                                ),
                                              ),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: cellBg,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: isToday
                                                        ? accent.withValues(
                                                            alpha: 0.55,
                                                          )
                                                        : theme.dividerColor
                                                            .withValues(
                                                            alpha: 0.45,
                                                          ),
                                                    width: isToday ? 1.2 : 0.7,
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: isSplit
                                                    ? _SplitTrackerCell(
                                                        first: occs[0],
                                                        second: occs[1],
                                                        state: state,
                                                        animate: animate,
                                                        onTapOcc: (occ) => state
                                                            .cycleMarkStatus(
                                                          habitId: h.id,
                                                          dateKey: occ.dateKey,
                                                          slot: occ.slot,
                                                        ),
                                                      )
                                                    : InkWell(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                        onTap: () => state
                                                            .cycleMarkStatus(
                                                          habitId: h.id,
                                                          dateKey: dateKey,
                                                          slot: occs.isNotEmpty
                                                              ? occs.first.slot
                                                              : 0,
                                                        ),
                                                        child: Center(
                                                          child: TrackerCellGlyph(
                                                            status: state
                                                                .visualStatusFor(
                                                              h.id,
                                                              dateKey,
                                                              occs.isNotEmpty
                                                                  ? occs
                                                                      .first.slot
                                                                  : 0,
                                                              occs.isNotEmpty
                                                                  ? occs.first
                                                                      .status
                                                                  : EntryStatus
                                                                      .unmarked,
                                                            ),
                                                            size: 18,
                                                            animate: animate,
                                                          ),
                                                        ),
                                                      ),
                                              ),
                                            );
                                          }),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // FIXED RIGHT COLUMN: Result % + tiny flame feather at 100%
                            SizedBox(
                              width: resultColWidth,
                              child: Column(
                                children: [
                                  Container(
                                    height: 50,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: theme
                                          .colorScheme.surfaceContainerHighest,
                                      border: Border(
                                        left: BorderSide(
                                          color: theme.dividerColor,
                                        ),
                                        bottom: BorderSide(
                                          color: theme.dividerColor,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Result',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  for (final h in habitsOnly)
                                    Builder(
                                      builder: (_) {
                                        final pct = (StatusEngine
                                                    .habitMonthlyCompletion(
                                                  h,
                                                  _year,
                                                  _month,
                                                  state.indexedMarks,
                                                  today: today,
                                                ) *
                                                100)
                                            .round();
                                        return Container(
                                          height: cellSize,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            border: Border(
                                              left: BorderSide(
                                                color: theme.dividerColor,
                                              ),
                                              bottom: BorderSide(
                                                color: theme.dividerColor
                                                    .withValues(alpha: 0.55),
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                '$pct%',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: pct == 100
                                                      ? const Color(0xFFF5B72E)
                                                      : (pct >= 70
                                                          ? GroveTheme.statusDone
                                                          : (pct >= 40
                                                              ? accent
                                                              : theme
                                                                  .textTheme
                                                                  .bodySmall
                                                                  ?.color)),
                                                ),
                                              ),
                                              if (pct == 100) ...[
                                                const SizedBox(width: 2),
                                                const PhoenixFeather(
                                                  key: Key('tracker_flame_feather'),
                                                  size: 13,
                                                  isFlame: true,
                                                ),
                                              ],
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),

            // Footer: roomy 3-column in landscape, crisp stacked cards in portrait
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 30),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _buildMonthlyReportCard(
                              state,
                              meta,
                              consistencyPct,
                              highlights,
                              theme,
                              accent,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 6,
                            child: _buildNotesAndQuoteCard(
                              state,
                              meta,
                              showTwoDayAlert,
                              theme,
                              accent,
                            ),
                          ),
                          const SizedBox(width: 14),
                          _buildPhoenixPanel(theme, accent, animate: animate),
                        ],
                      )
                    : Column(
                        children: [
                          _buildMonthlyReportCard(
                            state,
                            meta,
                            consistencyPct,
                            highlights,
                            theme,
                            accent,
                          ),
                          const SizedBox(height: 12),
                          _buildNotesAndQuoteCard(
                            state,
                            meta,
                            showTwoDayAlert,
                            theme,
                            accent,
                          ),
                          const SizedBox(height: 12),
                          _buildPhoenixPanel(
                            theme,
                            accent,
                            wideBanner: true,
                            animate: animate,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleAndMotto(
    AppState state,
    ThemeData theme,
    Color accent,
    bool animate,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'MONTHLY HABIT TRACKER',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 20,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PhoenixMascot(
              pose: PhoenixPose.full,
              size: 28,
              color: theme.brightness == Brightness.dark
                  ? const Color(0xFFF5EBD5)
                  : GroveTheme.brandGreen,
              accentColor: const Color(0xFFD98A4E),
              animate: animate,
            ),
          ],
        ),
        const SizedBox(height: 4),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _editTextDialog(
            title: 'Edit motto',
            initial: state.trackerMotto,
            multiline: true,
            onSave: state.setTrackerMotto,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    state.trackerMotto,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.edit_outlined, size: 14, color: accent),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Sleek, compact month/year selector for Portrait mode (prevents crowding!).
  Widget _buildPortraitMonthBar(
    ThemeData theme,
    Color accent,
    Color onAccent,
    int daysCount,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => _stepMonth(-1),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _showMonthPickerSheet(accent, onAccent),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${_months[_month - 1]} $_year',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.expand_more_rounded, size: 18, color: accent),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: () => _stepMonth(1),
          ),
        ],
      ),
    );
  }

  /// Classic editorial 2x6 month grid beside year selector for Landscape mode.
  Widget _buildLandscapeMonthGrid(
    ThemeData theme,
    Color accent,
    Color onAccent,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                onPressed: () => setState(() => _year--),
              ),
              Text(
                '$_year',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                onPressed: () => setState(() => _year++),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.dividerColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (int row = 0; row < 2; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(6, (col) {
                    final mIdx = row * 6 + col + 1;
                    final selected = mIdx == _month;
                    return InkWell(
                      onTap: () => setState(() => _month = mIdx),
                      child: Container(
                        width: 48,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? accent : theme.colorScheme.surface,
                          border: Border(
                            right: col < 5
                                ? BorderSide(
                                    color:
                                        theme.dividerColor.withValues(alpha: 0.7),
                                  )
                                : BorderSide.none,
                            bottom: row == 0
                                ? BorderSide(
                                    color:
                                        theme.dividerColor.withValues(alpha: 0.7),
                                  )
                                : BorderSide.none,
                          ),
                        ),
                        child: Text(
                          _months[mIdx - 1],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected
                                ? onAccent
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyReportCard(
    AppState state,
    TrackerMonthMeta meta,
    int consistencyPct,
    ({HabitItem? biggestWin, HabitItem? simplify}) highlights,
    ThemeData theme,
    Color accent,
  ) {
    Widget fieldRow(
      String label,
      String value,
      String placeholder,
      Future<void> Function(String) onSave,
    ) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _editTextDialog(
          title: label,
          initial: value,
          onSave: onSave,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
                    children: [
                      TextSpan(
                        text: '$label: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: value.isNotEmpty ? value : placeholder,
                        style: TextStyle(
                          color: value.isNotEmpty
                              ? theme.colorScheme.onSurface
                              : theme.textTheme.bodySmall?.color,
                          fontStyle: value.isEmpty ? FontStyle.italic : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Icon(Icons.edit_outlined, size: 13, color: accent),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.analytics_outlined, size: 17, color: accent),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Monthly Report · ${_months[_month - 1]} $_year',
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 14.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            fieldRow(
              'Biggest win',
              meta.biggestWin,
              highlights.biggestWin != null
                  ? 'Suggested: ${highlights.biggestWin!.name}'
                  : 'Tap to reflect…',
              (v) => state.saveTrackerMeta(meta.copyWith(biggestWin: v)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Text(
                    'Consistency %: ',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$consistencyPct%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
            fieldRow(
              'Habit to simplify',
              meta.habitToSimplify,
              highlights.simplify != null
                  ? 'Suggested: ${highlights.simplify!.name}'
                  : 'Tap to note…',
              (v) => state.saveTrackerMeta(meta.copyWith(habitToSimplify: v)),
            ),
            fieldRow(
              'Weight check',
              meta.weightCheck,
              'e.g. 68.4 kg',
              (v) => state.saveTrackerMeta(meta.copyWith(weightCheck: v)),
            ),
            fieldRow(
              'How I feel vs last month',
              meta.moodVsLastMonth,
              'Calmer / steadier / tired…',
              (v) => state.saveTrackerMeta(meta.copyWith(moodVsLastMonth: v)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesAndQuoteCard(
    AppState state,
    TrackerMonthMeta meta,
    bool showTwoDayAlert,
    ThemeData theme,
    Color accent,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Notes',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 14.5),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (showTwoDayAlert ? GroveTheme.statusSkipped : accent)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    "Don't skip 2 days in a row",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          showTwoDayAlert ? GroveTheme.statusSkipped : accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _editTextDialog(
                title: 'Monthly notes',
                initial: meta.notes,
                multiline: true,
                onSave: (v) => state.saveTrackerMeta(meta.copyWith(notes: v)),
              ),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 74),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  meta.notes.isNotEmpty
                      ? meta.notes
                      : 'Tap to capture reflections for ${_months[_month - 1]}…',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: meta.notes.isNotEmpty
                        ? theme.colorScheme.onSurface
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _editTextDialog(
                title: 'Edit bottom quote',
                initial: state.trackerQuote,
                onSave: state.setTrackerQuote,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      '"${state.trackerQuote}"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.edit_outlined, size: 13, color: accent),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoenixPanel(
    ThemeData theme,
    Color accent, {
    bool wideBanner = false,
    bool animate = true,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFFF5EBD5) : GroveTheme.brandGreen;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: wideBanner
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PhoenixMascot(
                    pose: PhoenixPose.full,
                    size: 54,
                    color: primary,
                    accentColor: const Color(0xFFD98A4E),
                    animate: animate,
                  ),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Text(
                      'Keep rising — even a tiny check counts.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PhoenixMascot(
                    pose: PhoenixPose.full,
                    size: 76,
                    color: primary,
                    accentColor: const Color(0xFFD98A4E),
                    animate: animate,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Keep rising',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SplitTrackerCell extends StatelessWidget {
  const _SplitTrackerCell({
    required this.first,
    required this.second,
    required this.state,
    required this.animate,
    required this.onTapOcc,
  });

  final DailyOccurrence first;
  final DailyOccurrence second;
  final AppState state;
  final bool animate;
  final Future<void> Function(DailyOccurrence) onTapOcc;

  @override
  Widget build(BuildContext context) {
    final dividerColor = Theme.of(context).dividerColor.withValues(alpha: 0.75);
    final s0 = state.visualStatusFor(
      first.habit.id,
      first.dateKey,
      first.slot,
      first.status,
    );
    final s1 = state.visualStatusFor(
      second.habit.id,
      second.dateKey,
      second.slot,
      second.status,
    );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => onTapOcc(first),
            child: Center(
              child: TrackerCellGlyph(status: s0, size: 12.5, animate: animate),
            ),
          ),
        ),
        Container(width: 1, color: dividerColor),
        Expanded(
          child: Container(
            color: GroveTheme.statusPostponed.withValues(alpha: 0.12),
            child: InkWell(
              onTap: () => onTapOcc(second),
              child: Center(
                child: TrackerCellGlyph(status: s1, size: 12.5, animate: animate),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
