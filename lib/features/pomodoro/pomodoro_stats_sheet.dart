import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/grove_theme.dart';

enum _StatsRange { day, week, month, year }

/// Strictly monochrome Pomodoro Stats sheet matching reference ul4phb.png.
class PomodoroStatsSheet extends StatefulWidget {
  const PomodoroStatsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: GroveTheme.pomoCardDark,
      showDragHandle: true,
      builder: (_) => const PomodoroStatsSheet(),
    );
  }

  @override
  State<PomodoroStatsSheet> createState() => _PomodoroStatsSheetState();
}

class _PomodoroStatsSheetState extends State<PomodoroStatsSheet> {
  _StatsRange _range = _StatsRange.day;
  DateTime _anchor = DateTime.now();

  void _step(int delta) {
    setState(() {
      switch (_range) {
        case _StatsRange.day:
          _anchor = _anchor.add(Duration(days: delta));
          break;
        case _StatsRange.week:
          _anchor = _anchor.add(Duration(days: delta * 7));
          break;
        case _StatsRange.month:
          _anchor = DateTime(_anchor.year, _anchor.month + delta, 1);
          break;
        case _StatsRange.year:
          _anchor = DateTime(_anchor.year + delta, 1, 1);
          break;
      }
    });
  }

  String _rangeLabel() {
    switch (_range) {
      case _StatsRange.day:
        return DateFormat('EEEE d MMMM').format(_anchor);
      case _StatsRange.week:
        final start = _anchor.subtract(Duration(days: _anchor.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM').format(end)}';
      case _StatsRange.month:
        return DateFormat('MMMM yyyy').format(_anchor);
      case _StatsRange.year:
        return '${_anchor.year}';
    }
  }

  String _formatHm(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return '${h}H ${m.toString().padLeft(2, '0')}M';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final allSessions = state.pomodoroSessions;
    final totalAllSec =
        allSessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    final filtered = allSessions.where((s) {
      final d = s.endedAt;
      switch (_range) {
        case _StatsRange.day:
          return d.year == _anchor.year &&
              d.month == _anchor.month &&
              d.day == _anchor.day;
        case _StatsRange.week:
          final start = DateTime(
            _anchor.year,
            _anchor.month,
            _anchor.day - (_anchor.weekday - 1),
          );
          final end = start.add(const Duration(days: 7));
          return !d.isBefore(start) && d.isBefore(end);
        case _StatsRange.month:
          return d.year == _anchor.year && d.month == _anchor.month;
        case _StatsRange.year:
          return d.year == _anchor.year;
      }
    }).toList();

    final rangeSec = filtered.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    // Build 6-bucket hourly bar chart for Day view (00, 04, 09, 14, 19, 23).
    final buckets = List<double>.filled(6, 0);
    for (final s in filtered) {
      final idx = (s.endedAt.hour / 4).floor().clamp(0, 5);
      buckets[idx] += s.durationSeconds / 60.0;
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Day | Week | Month | Year segmented selector
              Container(
                decoration: BoxDecoration(
                  color: GroveTheme.pomoBlack,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: GroveTheme.pomoBorder),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: _StatsRange.values.map((r) {
                    final selected = _range == r;
                    final label = r.name[0].toUpperCase() + r.name.substring(1);
                    return Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _range = r),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: selected
                                ? GroveTheme.pomoCardLight
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selected
                                  ? GroveTheme.pomoWhite
                                  : GroveTheme.pomoGrey,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),
              // Date stepper
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_left_rounded,
                      color: GroveTheme.pomoWhite,
                    ),
                    onPressed: () => _step(-1),
                  ),
                  Text(
                    _rangeLabel(),
                    style: const TextStyle(
                      color: GroveTheme.pomoWhite,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_right_rounded,
                      color: GroveTheme.pomoWhite,
                    ),
                    onPressed: () => _step(1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // KPI pair: Total duration & Duration
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total duration',
                          style: TextStyle(
                            color: GroveTheme.pomoGrey,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatHm(totalAllSec),
                          style: const TextStyle(
                            color: GroveTheme.pomoWhite,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Duration',
                          style: TextStyle(
                            color: GroveTheme.pomoGrey,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatHm(rangeSec),
                          style: const TextStyle(
                            color: GroveTheme.pomoWhite,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              // Monochrome focus ring gauge
              SizedBox(
                width: 148,
                height: 148,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: rangeSec == 0
                            ? 0.0
                            : (rangeSec / (2 * 3600)).clamp(0.05, 1.0),
                        strokeWidth: 10,
                        backgroundColor: GroveTheme.pomoBorder,
                        color: GroveTheme.pomoDigit,
                      ),
                    ),
                    Text(
                      '${filtered.length}\nsessions',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: GroveTheme.pomoWhite,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Timeline chart (00, 04, 09, 14, 19, 23)
              SizedBox(
                height: 130,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: GroveTheme.pomoBorder,
                        strokeWidth: 1,
                        dashArray: [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          getTitlesWidget: (v, _) => Text(
                            '${v.round()}m',
                            style: const TextStyle(
                              color: GroveTheme.pomoGrey,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, _) {
                            const labels = ['00', '04', '09', '14', '19', '23'];
                            final idx = v.toInt().clamp(0, 5);
                            return Text(
                              labels[idx],
                              style: const TextStyle(
                                color: GroveTheme.pomoGrey,
                                fontSize: 10.5,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(
                      6,
                      (i) => BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: buckets[i],
                            width: 14,
                            color: GroveTheme.pomoDigit,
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
      ),
    );
  }
}
