import 'models.dart';

/// Represents a single occurrence of a habit/task on a specific date.
class DailyOccurrence {
  const DailyOccurrence({
    required this.habit,
    required this.dateKey,
    required this.slot, // 0 = regular/primary, 1 = postponed carry-over
    required this.status,
    required this.isCarryOver,
  });

  final HabitItem habit;
  final String dateKey;
  final int slot;
  final EntryStatus status;
  final bool isCarryOver;
}

/// Pure, deterministic status rules shared by To-Do, Tracker, and Progress.
class StatusEngine {
  StatusEngine._();

  /// Exact number of days in a month, handling Gregorian leap years properly.
  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static bool isLeapYear(int year) {
    return (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
  }

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Lookup key used inside mark maps.
  static String markKey(String habitId, String dateKey, int slot) =>
      '$habitId|$dateKey|$slot';

  /// Indexes marks for O(1) lookup.
  static Map<String, EntryMark> indexMarks(Iterable<EntryMark> marks) {
    final map = <String, EntryMark>{};
    for (final m in marks) {
      map[markKey(m.habitId, m.dateKey, m.slot)] = m;
    }
    return map;
  }

  /// True when the previous day has at least one postponed mark for [habitId].
  static bool hasCarryOverFromPreviousDay(
    String habitId,
    DateTime date,
    Map<String, EntryMark> indexedMarks,
  ) {
    final prev = dateOnly(date).subtract(const Duration(days: 1));
    final prevKey = formatDateKey(prev);
    final slot0 = indexedMarks[markKey(habitId, prevKey, 0)];
    final slot1 = indexedMarks[markKey(habitId, prevKey, 1)];
    return (slot0?.status == EntryStatus.postponed) ||
        (slot1?.status == EntryStatus.postponed);
  }

  /// Returns all occurrences of [habit] on [date].
  /// Strictly caps occurrences at **2** (never stacks more than 2).
  ///
  /// Rules:
  /// - If [habit] is scheduled on [date] AND there is a carry-over from the
  ///   previous day -> returns 2 entries: slot 0 (day's own) + slot 1 (postponed).
  /// - If [habit] is scheduled on [date] with no carry-over -> slot 0.
  /// - If NOT scheduled on [date] BUT has a carry-over from yesterday -> slot 1.
  /// - If an explicit mark exists on [date] (e.g. one-off habit marked directly
  ///   in the Tracker grid) -> includes that slot (capped at 2 total).
  static List<DailyOccurrence> occurrencesForHabitOnDate(
    HabitItem habit,
    DateTime date,
    Map<String, EntryMark> indexedMarks,
  ) {
    final d = dateOnly(date);
    final key = formatDateKey(d);
    final scheduled = habit.schedule.isScheduledOn(d);
    final carryOver = hasCarryOverFromPreviousDay(habit.id, d, indexedMarks);
    final m0 = indexedMarks[markKey(habit.id, key, 0)];
    final m1 = indexedMarks[markKey(habit.id, key, 1)];

    final result = <DailyOccurrence>[];

    if (scheduled || m0 != null) {
      result.add(
        DailyOccurrence(
          habit: habit,
          dateKey: key,
          slot: 0,
          status: m0?.status ?? EntryStatus.unmarked,
          isCarryOver: false,
        ),
      );
    }

    if (carryOver || m1 != null) {
      // Never stack more than 2 entries per day.
      if (result.length < 2) {
        result.add(
          DailyOccurrence(
            habit: habit,
            dateKey: key,
            slot: 1,
            status: m1?.status ?? EntryStatus.unmarked,
            isCarryOver: true,
          ),
        );
      }
    }

    return result;
  }

  /// Completion % formula:
  ///   done / (done + notDone + unmarkedPast)
  /// Skipped, postponed, and future entries are excluded from the denominator.
  static double completionRatio(
    Iterable<DailyOccurrence> occurrences, {
    required DateTime today,
  }) {
    final todayOnly = dateOnly(today);
    int done = 0;
    int counted = 0;

    for (final occ in occurrences) {
      final occDate = parseDateKey(occ.dateKey);
      final isFuture = occDate.isAfter(todayOnly);

      switch (occ.status) {
        case EntryStatus.done:
          done++;
          counted++;
          break;
        case EntryStatus.notDone:
          counted++;
          break;
        case EntryStatus.skipped:
        case EntryStatus.postponed:
          // Never count skipped or postponed in numerator or denominator.
          break;
        case EntryStatus.unmarked:
          if (!isFuture) {
            counted++;
          }
          break;
      }
    }

    if (counted == 0) return 0.0;
    return (done / counted).clamp(0.0, 1.0);
  }

  /// Computes completion % for a single [habit] across a full [year]/[month].
  static double habitMonthlyCompletion(
    HabitItem habit,
    int year,
    int month,
    Map<String, EntryMark> indexedMarks, {
    required DateTime today,
  }) {
    final days = daysInMonth(year, month);
    final occs = <DailyOccurrence>[];
    for (int day = 1; day <= days; day++) {
      occs.addAll(
        occurrencesForHabitOnDate(
          habit,
          DateTime(year, month, day),
          indexedMarks,
        ),
      );
    }
    return completionRatio(occs, today: today);
  }

  /// Computes completion % across all [habits] on a single [date].
  static double dayCompletion(
    List<HabitItem> habits,
    DateTime date,
    Map<String, EntryMark> indexedMarks, {
    required DateTime today,
  }) {
    final occs = <DailyOccurrence>[];
    for (final h in habits) {
      occs.addAll(occurrencesForHabitOnDate(h, date, indexedMarks));
    }
    return completionRatio(occs, today: today);
  }

  /// Computes overall completion % across all [habits] for a month.
  static double monthCompletion(
    List<HabitItem> habits,
    int year,
    int month,
    Map<String, EntryMark> indexedMarks, {
    required DateTime today,
  }) {
    final days = daysInMonth(year, month);
    final occs = <DailyOccurrence>[];
    for (final h in habits) {
      for (int day = 1; day <= days; day++) {
        occs.addAll(
          occurrencesForHabitOnDate(
            h,
            DateTime(year, month, day),
            indexedMarks,
          ),
        );
      }
    }
    return completionRatio(occs, today: today);
  }

  /// Returns true if a habit has at least one skipped/notDone yesterday AND
  /// isn't done today — powers the gentle "Don't skip 2 days in a row" nudge.
  static bool needsTwoDayReminder(
    List<HabitItem> habits,
    Map<String, EntryMark> indexedMarks, {
    required DateTime today,
  }) {
    final yesterday = dateOnly(today).subtract(const Duration(days: 1));
    for (final h in habits) {
      final yOccs = occurrencesForHabitOnDate(h, yesterday, indexedMarks);
      final missedYesterday = yOccs.any(
        (o) =>
            o.status == EntryStatus.skipped ||
            o.status == EntryStatus.notDone ||
            o.status == EntryStatus.unmarked,
      );
      if (!missedYesterday) continue;
      final tOccs = occurrencesForHabitOnDate(h, today, indexedMarks);
      final pendingToday = tOccs.any((o) => o.status == EntryStatus.unmarked);
      if (pendingToday) return true;
    }
    return false;
  }

  /// Suggests biggest win (highest monthly %) and habit to simplify (lowest %).
  static ({HabitItem? biggestWin, HabitItem? simplify}) monthlyHighlights(
    List<HabitItem> habits,
    int year,
    int month,
    Map<String, EntryMark> indexedMarks, {
    required DateTime today,
  }) {
    if (habits.isEmpty) return (biggestWin: null, simplify: null);

    HabitItem? best;
    double bestScore = -1;
    HabitItem? worst;
    double worstScore = 2;

    for (final h in habits) {
      final score = habitMonthlyCompletion(
        h,
        year,
        month,
        indexedMarks,
        today: today,
      );
      if (score > bestScore) {
        bestScore = score;
        best = h;
      }
      if (score < worstScore) {
        worstScore = score;
        worst = h;
      }
    }

    if (habits.length == 1) {
      return (biggestWin: best, simplify: null);
    }
    return (biggestWin: best, simplify: worst);
  }
}
