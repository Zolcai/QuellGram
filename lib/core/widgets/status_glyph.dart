import 'package:flutter/material.dart';
import '../data/models.dart';
import '../theme/grove_theme.dart';

/// Shared circular status glyph used in To-Do list items and picker sheets.
class StatusCircleGlyph extends StatelessWidget {
  const StatusCircleGlyph({
    super.key,
    required this.status,
    this.size = 30,
    this.animate = true,
  });

  final EntryStatus status;
  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Widget glyph = _buildGlyph(isDark);
    if (!animate) return glyph;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween<double>(begin: 0.65, end: 1.0).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: KeyedSubtree(key: ValueKey(status), child: glyph),
    );
  }

  Widget _buildGlyph(bool isDark) {
    switch (status) {
      case EntryStatus.done:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: GroveTheme.statusDone.withValues(alpha: 0.20),
            shape: BoxShape.circle,
            border: Border.all(color: GroveTheme.statusDone, width: 1.5),
          ),
          child: Icon(
            Icons.check_rounded,
            size: size * 0.62,
            color: GroveTheme.statusDone,
          ),
        );
      case EntryStatus.notDone:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: GroveTheme.statusNotDone.withValues(alpha: 0.20),
            shape: BoxShape.circle,
            border: Border.all(color: GroveTheme.statusNotDone, width: 1.5),
          ),
          child: Icon(
            Icons.close_rounded,
            size: size * 0.60,
            color: GroveTheme.statusNotDone,
          ),
        );
      case EntryStatus.skipped:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: GroveTheme.statusSkipped.withValues(alpha: 0.20),
            shape: BoxShape.circle,
            border: Border.all(color: GroveTheme.statusSkipped, width: 1.5),
          ),
          child: Icon(
            Icons.remove_rounded,
            size: size * 0.62,
            color: GroveTheme.statusSkipped,
          ),
        );
      case EntryStatus.postponed:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: GroveTheme.statusPostponed.withValues(alpha: 0.18),
            shape: BoxShape.circle,
            border: Border.all(color: GroveTheme.statusPostponed, width: 1.5),
          ),
          child: Center(
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: const BoxDecoration(
                color: GroveTheme.statusPostponed,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      case EntryStatus.unmarked:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.05),
            shape: BoxShape.circle,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.16),
              width: 1.2,
            ),
          ),
        );
    }
  }
}

/// Compact cell mark used inside the Monthly Habit Tracker grid.
class TrackerCellGlyph extends StatelessWidget {
  const TrackerCellGlyph({
    super.key,
    required this.status,
    this.size = 18,
    this.animate = true,
  });

  final EntryStatus status;
  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final Widget glyph;
    switch (status) {
      case EntryStatus.done:
        glyph = Icon(
          Icons.check_rounded,
          size: size,
          color: GroveTheme.statusDone,
        );
        break;
      case EntryStatus.notDone:
        glyph = Icon(
          Icons.close_rounded,
          size: size * 0.92,
          color: GroveTheme.statusNotDone,
        );
        break;
      case EntryStatus.skipped:
        glyph = Container(
          width: size * 0.65,
          height: 2.6,
          decoration: BoxDecoration(
            color: GroveTheme.statusSkipped,
            borderRadius: BorderRadius.circular(2),
          ),
        );
        break;
      case EntryStatus.postponed:
        glyph = Container(
          width: size * 0.42,
          height: size * 0.42,
          decoration: const BoxDecoration(
            color: GroveTheme.statusPostponed,
            shape: BoxShape.circle,
          ),
        );
        break;
      case EntryStatus.unmarked:
        glyph = const SizedBox.shrink();
        break;
    }

    if (!animate) return glyph;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween<double>(begin: 0.55, end: 1.0).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: KeyedSubtree(key: ValueKey(status), child: glyph),
    );
  }
}

/// Bottom sheet letting the user pick Done / Not done / Skip / Postpone / Clear.
Future<EntryStatus?> showStatusPickerSheet(
  BuildContext context, {
  required String title,
  required EntryStatus current,
  bool isCarryOver = false,
}) {
  return showModalBottomSheet<EntryStatus>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(ctx).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isCarryOver)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: GroveTheme.statusPostponed.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'Postponed copy',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: GroveTheme.statusPostponed,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _StatusOptionTile(
                    status: EntryStatus.done,
                    subtitle: 'Counts as done',
                    selected: current == EntryStatus.done,
                    onTap: () => Navigator.pop(ctx, EntryStatus.done),
                  ),
                  _StatusOptionTile(
                    status: EntryStatus.notDone,
                    subtitle: 'Counts as missed',
                    selected: current == EntryStatus.notDone,
                    onTap: () => Navigator.pop(ctx, EntryStatus.notDone),
                  ),
                  _StatusOptionTile(
                    status: EntryStatus.skipped,
                    subtitle: 'Excluded from %',
                    selected: current == EntryStatus.skipped,
                    onTap: () => Navigator.pop(ctx, EntryStatus.skipped),
                  ),
                  _StatusOptionTile(
                    status: EntryStatus.postponed,
                    subtitle: 'Carry to tomorrow',
                    selected: current == EntryStatus.postponed,
                    onTap: () => Navigator.pop(ctx, EntryStatus.postponed),
                  ),
                ],
              ),
              if (current != EntryStatus.unmarked) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(ctx, EntryStatus.unmarked),
                    icon: const Icon(Icons.backspace_outlined, size: 18),
                    label: const Text('Clear mark'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _StatusOptionTile extends StatelessWidget {
  const _StatusOptionTile({
    required this.status,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final EntryStatus status;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = (MediaQuery.sizeOf(context).width - 50) / 2;
    return SizedBox(
      width: width.clamp(136, 220),
      child: Material(
        color: selected
            ? theme.colorScheme.primary.withValues(alpha: 0.14)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                StatusCircleGlyph(status: status, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
