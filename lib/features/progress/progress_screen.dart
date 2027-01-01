import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/data/status_engine.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/color_wheel_dialog.dart';
import '../../core/widgets/motion_helpers.dart';
import '../link/link_device_screen.dart';
import '../notes/hidden_notes_screen.dart';
import '../security/pin_lock_screen.dart';
import '../settings/backup_sheet.dart';

/// S5: Monthly Progress dashboard with editable quote, 3-dot menu (Dark/Light,
/// Hidden Notes -> PIN screen, Change PIN, Colour wheel, Encrypted Backup),
/// daily completion chart, monthly completion chart, and Pomodoro focus time.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  void _stepMonth(int delta) {
    final dt = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = dt.year;
      _month = dt.month;
    });
  }

  Future<void> _editQuote(AppState state) async {
    final ctrl = TextEditingController(text: state.progressQuote);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit quote'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write a personal motto…'),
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
    if (res != null && res.isNotEmpty) {
      await state.setProgressQuote(res);
    }
  }

  Future<void> _openHiddenNotes(AppState state) async {
    final ok = await PinLockScreen.ensureUnlocked(
      context,
      security: state.security,
      forHiddenArea: true,
    );
    if (!ok || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HiddenNotesScreen()),
    );
    // Double-guarantee the area locks immediately on return.
    state.security.lockHiddenArea();
  }

  String _formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h == 0) return '${m}m';
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final accent = ColorUtils.ensureVisibleAccent(
      state.progressColor,
      theme.colorScheme.surface,
    );
    final today = StatusEngine.dateOnly(DateTime.now());
    final daysCount = StatusEngine.daysInMonth(_year, _month);

    final monthlyRatio = StatusEngine.monthCompletion(
      state.habits,
      _year,
      _month,
      state.indexedMarks,
      today: today,
    );
    final monthlyPct = (monthlyRatio * 100).round();
    final focusSec = state.focusSecondsForMonth(_year, _month);

    // Daily completion % across selected month
    final dailySpots = List<double>.generate(daysCount, (idx) {
      final dt = DateTime(_year, _month, idx + 1);
      if (dt.isAfter(today)) return 0.0;
      return StatusEngine.dayCompletion(
            state.habits,
            dt,
            state.indexedMarks,
            today: today,
          ) *
          100.0;
    });

    // Monthly completion % across all 12 months of selected year
    final monthlyBars = List<double>.generate(12, (idx) {
      final m = idx + 1;
      if (DateTime(_year, m, 1).isAfter(today)) return 0.0;
      return StatusEngine.monthCompletion(
            state.habits,
            _year,
            m,
            state.indexedMarks,
            today: today,
          ) *
          100.0;
    });

    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final dailyCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Daily completion',
                  style: theme.textTheme.titleMedium,
                ),
                const Spacer(),
                Text(
                  DateFormat('MMM yyyy').format(DateTime(_year, _month)),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  maxY: 100,
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 25,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: theme.dividerColor.withValues(alpha: 0.45),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: 50,
                        getTitlesWidget: (v, _) => Text(
                          '${v.round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 5,
                        getTitlesWidget: (v, _) {
                          final d = v.toInt() + 1;
                          if (d != 1 &&
                              (d % 5 != 0 || d == daysCount - 1) &&
                              d != daysCount) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            '$d',
                            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(
                    daysCount,
                    (i) => BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: dailySpots[i],
                          width: isWide ? 8 : 5,
                          color: accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final monthlyCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Monthly trend',
                  style: theme.textTheme.titleMedium,
                ),
                const Spacer(),
                Text(
                  '$_year',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  maxY: 100,
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 25,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: theme.dividerColor.withValues(alpha: 0.45),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: 50,
                        getTitlesWidget: (v, _) => Text(
                          '${v.round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          const labels = [
                            'J', 'F', 'M', 'A', 'M', 'J',
                            'J', 'A', 'S', 'O', 'N', 'D',
                          ];
                          final i = v.toInt().clamp(0, 11);
                          return Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: (i + 1) == _month
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: (i + 1) == _month
                                  ? accent
                                  : theme.textTheme.bodySmall?.color,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(
                    12,
                    (i) => BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: monthlyBars[i],
                          width: 14,
                          color: (i + 1) == _month
                              ? accent
                              : accent.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Quote + growing 4-stage Phoenix + 3-dot menu beside it
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
                      child: Row(
                        children: [
                          Tooltip(
                            message:
                                'Phoenix stage: ${phoenixStageForCompletion(monthlyRatio).name}',
                            child: PhoenixMascot(
                              key: const Key('progress_phoenix_stage'),
                              pose: phoenixStageForCompletion(monthlyRatio),
                              size: 46,
                              color: theme.brightness == Brightness.dark
                                  ? const Color(0xFFF5EBD5)
                                  : GroveTheme.brandGreen,
                              accentColor: const Color(0xFFD98A4E),
                              animate: effectiveAnimationsEnabled(context, state),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _editQuote(state),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '"${state.progressQuote}"',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontStyle: FontStyle.italic,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            'Stage: ${phoenixStageForCompletion(monthlyRatio).name[0].toUpperCase()}${phoenixStageForCompletion(monthlyRatio).name.substring(1)} · $monthlyPct%',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            key: const Key('progress_more_menu'),
                            tooltip: 'Options',
                            icon: const Icon(Icons.more_vert_rounded),
                            onSelected: (v) async {
                              if (v == 'theme') {
                                await state.setDarkMode(!state.isDarkMode);
                              } else if (v == 'animation') {
                                await state.setAnimationsEnabled(
                                  !state.animationsEnabled,
                                );
                              } else if (v == 'hidden') {
                                await _openHiddenNotes(state);
                              } else if (v == 'color') {
                                final picked = await showColorWheelDialog(
                                  context,
                                  initialColor: state.progressColor,
                                  title: 'Progress theme colour',
                                );
                                if (picked != null) {
                                  await state.setSectionColor(
                                    AppSection.progress,
                                    picked,
                                  );
                                }
                              } else if (v == 'pin') {
                                if (!mounted) return;
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    fullscreenDialog: true,
                                    builder: (_) => PinLockScreen(
                                      security: state.security,
                                      mode: state.security.hasPin
                                          ? PinScreenMode.change
                                          : PinScreenMode.setup,
                                    ),
                                  ),
                                );
                              } else if (v == 'backup') {
                                if (mounted) await BackupSheet.show(context);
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
                              PopupMenuItem(
                                value: 'theme',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    state.isDarkMode
                                        ? Icons.light_mode_outlined
                                        : Icons.dark_mode_outlined,
                                  ),
                                  title: Text(
                                    state.isDarkMode
                                        ? 'Light theme'
                                        : 'Dark theme',
                                  ),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'animation',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    state.animationsEnabled
                                        ? Icons.motion_photos_on_rounded
                                        : Icons.motion_photos_off_rounded,
                                  ),
                                  title: Text(
                                    state.animationsEnabled
                                        ? 'Animation: On'
                                        : 'Animation: Off',
                                  ),
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'hidden',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(Icons.visibility_off_outlined),
                                  title: Text('Hidden Notes'),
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
                              const PopupMenuDivider(),
                              const PopupMenuItem(
                                value: 'color',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(Icons.palette_outlined),
                                  title: Text('Section colour'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'pin',
                                child: ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.pin_outlined),
                                  title: Text(
                                    state.security.hasPin
                                        ? 'Change PIN'
                                        : 'Set PIN',
                                  ),
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'backup',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(Icons.backup_outlined),
                                  title: Text('Encrypted backup'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header + Month/Year selector
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Monthly Progress',
                        style: theme.textTheme.headlineMedium,
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: () => _stepMonth(-1),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                DateFormat('MMMM yyyy')
                                    .format(DateTime(_year, _month)),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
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
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // KPI Summary cards
                  Row(
                    children: [
                      Expanded(
                        child: _KpiCard(
                          label: 'Completion',
                          value: '$monthlyPct%',
                          icon: Icons.check_circle_outline_rounded,
                          accent: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          label: 'Focus time',
                          value: _formatDuration(focusSec),
                          icon: Icons.timer_outlined,
                          accent: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          label: 'Active items',
                          value: '${state.habits.length}',
                          icon: Icons.spa_outlined,
                          accent: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Charts: side-by-side on wide/laptop, stacked on phone
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: dailyCard),
                        const SizedBox(width: 14),
                        Expanded(child: monthlyCard),
                      ],
                    )
                  else ...[
                    dailyCard,
                    const SizedBox(height: 14),
                    monthlyCard,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
