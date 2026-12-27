import 'dart:convert';

/// Habit or one-off/recurring Task item shared by To-Do and Tracker.
enum ItemType { habit, task }

/// Shared completion status marks across To-Do and Tracker.
enum EntryStatus { unmarked, done, notDone, skipped, postponed }

extension EntryStatusExt on EntryStatus {
  String get code {
    switch (this) {
      case EntryStatus.unmarked:
        return 'unmarked';
      case EntryStatus.done:
        return 'done';
      case EntryStatus.notDone:
        return 'not_done';
      case EntryStatus.skipped:
        return 'skipped';
      case EntryStatus.postponed:
        return 'postponed';
    }
  }

  static EntryStatus fromCode(String? value) {
    switch (value) {
      case 'done':
        return EntryStatus.done;
      case 'not_done':
        return EntryStatus.notDone;
      case 'skipped':
        return EntryStatus.skipped;
      case 'postponed':
        return EntryStatus.postponed;
      default:
        return EntryStatus.unmarked;
    }
  }

  String get label {
    switch (this) {
      case EntryStatus.unmarked:
        return 'Clear mark';
      case EntryStatus.done:
        return 'Done';
      case EntryStatus.notDone:
        return 'Not done';
      case EntryStatus.skipped:
        return 'Skip today';
      case EntryStatus.postponed:
        return 'Postpone';
    }
  }
}

/// Two-letter uppercase weekday codes used across the app (1 = MO .. 7 = SU).
const List<String> kDayCodes = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

/// Returns MO, TU, WE, TH, FR, SA, or SU for an ISO weekday (1..7).
String formatDayCode(int weekday) => kDayCodes[(weekday - 1).clamp(0, 6)];

/// Repeat schedule definition for a Habit or Task.
enum RepeatKind { daily, weekdays, weekly, monthly, once }

class RepeatSchedule {
  const RepeatSchedule({
    this.kind = RepeatKind.daily,
    this.daysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
    this.dayOfMonth,
    this.onceDate,
  });

  final RepeatKind kind;

  /// ISO weekday numbers: 1 = Monday .. 7 = Sunday.
  final List<int> daysOfWeek;

  /// Day of month (1..31) when [kind] is [RepeatKind.monthly].
  final int? dayOfMonth;

  /// YYYY-MM-DD when [kind] is [RepeatKind.once].
  final String? onceDate;

  bool isScheduledOn(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    switch (kind) {
      case RepeatKind.daily:
        return true;
      case RepeatKind.weekdays:
        return normalized.weekday >= 1 && normalized.weekday <= 5;
      case RepeatKind.weekly:
        return daysOfWeek.contains(normalized.weekday);
      case RepeatKind.monthly:
        final target = dayOfMonth ?? 1;
        final lastDay = DateTime(normalized.year, normalized.month + 1, 0).day;
        return normalized.day == target.clamp(1, lastDay);
      case RepeatKind.once:
        return onceDate == formatDateKey(normalized);
    }
  }

  bool get isRecurring => kind != RepeatKind.once;

  String get summary {
    switch (kind) {
      case RepeatKind.daily:
        return 'Every day';
      case RepeatKind.weekdays:
        return 'MO–FR';
      case RepeatKind.weekly:
        final sorted = [...daysOfWeek]..sort();
        if (sorted.length == 7) return 'Every day';
        return sorted.map(formatDayCode).join(', ');
      case RepeatKind.monthly:
        return 'Monthly (day ${dayOfMonth ?? 1})';
      case RepeatKind.once:
        return onceDate ?? 'One-time';
    }
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'daysOfWeek': daysOfWeek,
        'dayOfMonth': dayOfMonth,
        'onceDate': onceDate,
      };

  String encode() => jsonEncode(toJson());

  factory RepeatSchedule.fromJson(Map<String, dynamic> json) {
    final kindStr = json['kind'] as String? ?? 'daily';
    final kind = RepeatKind.values.firstWhere(
      (k) => k.name == kindStr,
      orElse: () => RepeatKind.daily,
    );
    final rawDays = json['daysOfWeek'];
    final days = rawDays is List
        ? rawDays.map((e) => (e as num).toInt()).toList()
        : const [1, 2, 3, 4, 5, 6, 7];
    return RepeatSchedule(
      kind: kind,
      daysOfWeek: days,
      dayOfMonth: (json['dayOfMonth'] as num?)?.toInt(),
      onceDate: json['onceDate'] as String?,
    );
  }

  factory RepeatSchedule.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const RepeatSchedule();
    try {
      return RepeatSchedule.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const RepeatSchedule();
    }
  }
}

/// Core Habit or Task model shared by To-Do, Tracker, Progress, and Pomodoro link.
class HabitItem {
  const HabitItem({
    required this.id,
    required this.name,
    required this.type,
    required this.schedule,
    required this.colorValue,
    required this.iconKey,
    required this.sortOrder,
    required this.createdAt,
    this.scheduledHour,
    this.scheduledMinute,
  });

  final String id;
  final String name;
  final ItemType type;
  final RepeatSchedule schedule;
  final int colorValue;
  final String iconKey;
  final int sortOrder;
  final DateTime createdAt;
  final int? scheduledHour; // 0-23, null when untimed
  final int? scheduledMinute; // 0-59, null when untimed

  bool get hasScheduledTime => scheduledHour != null && scheduledMinute != null;

  int? get timeSortMinutes =>
      hasScheduledTime ? scheduledHour! * 60 + scheduledMinute! : null;

  String? get formattedTime =>
      hasScheduledTime ? formatTime(scheduledHour!, scheduledMinute!) : null;

  /// Formats 24-hour (hour, minute) as 12-hour label, e.g. "7:30 AM".
  static String formatTime(int hour, int minute) {
    final period = hour < 12 ? 'AM' : 'PM';
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    return '$h12:$mm $period';
  }

  HabitItem copyWith({
    String? id,
    String? name,
    ItemType? type,
    RepeatSchedule? schedule,
    int? colorValue,
    String? iconKey,
    int? sortOrder,
    DateTime? createdAt,
    int? scheduledHour,
    int? scheduledMinute,
    bool clearTime = false,
  }) {
    return HabitItem(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      schedule: schedule ?? this.schedule,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      scheduledHour: clearTime ? null : (scheduledHour ?? this.scheduledHour),
      scheduledMinute:
          clearTime ? null : (scheduledMinute ?? this.scheduledMinute),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'schedule': schedule.encode(),
        'color_value': colorValue,
        'icon_key': iconKey,
        'sort_order': sortOrder,
        'created_at': createdAt.millisecondsSinceEpoch,
        'scheduled_hour': scheduledHour,
        'scheduled_minute': scheduledMinute,
      };

  factory HabitItem.fromMap(Map<String, dynamic> map) => HabitItem(
        id: map['id'] as String,
        name: map['name'] as String,
        type: (map['type'] as String?) == 'task' ? ItemType.task : ItemType.habit,
        schedule: RepeatSchedule.decode(map['schedule'] as String?),
        colorValue: (map['color_value'] as num).toInt(),
        iconKey: map['icon_key'] as String? ?? 'checkCircleOutline',
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as num).toInt(),
        ),
        scheduledHour: (map['scheduled_hour'] as num?)?.toInt(),
        scheduledMinute: (map['scheduled_minute'] as num?)?.toInt(),
      );
}

/// A single daily mark for a habit/task.
/// [slot] is 0 for the day's regular occurrence, 1 for the postponed carry-over.
class EntryMark {
  const EntryMark({
    required this.habitId,
    required this.dateKey,
    required this.slot,
    required this.status,
    required this.updatedAt,
  });

  final String habitId;
  final String dateKey;
  final int slot; // 0 = regular, 1 = postponed carry-over (never > 1)
  final EntryStatus status;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => {
        'habit_id': habitId,
        'date_key': dateKey,
        'slot': slot,
        'status': status.code,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory EntryMark.fromMap(Map<String, dynamic> map) => EntryMark(
        habitId: map['habit_id'] as String,
        dateKey: map['date_key'] as String,
        slot: (map['slot'] as num?)?.toInt() ?? 0,
        status: EntryStatusExt.fromCode(map['status'] as String?),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['updated_at'] as num?)?.toInt() ?? 0,
        ),
      );
}

/// Monthly metadata / reflection box for Tracker.
class TrackerMonthMeta {
  const TrackerMonthMeta({
    required this.monthKey,
    this.biggestWin = '',
    this.habitToSimplify = '',
    this.weightCheck = '',
    this.moodVsLastMonth = '',
    this.notes = '',
  });

  final String monthKey; // YYYY-MM
  final String biggestWin;
  final String habitToSimplify;
  final String weightCheck;
  final String moodVsLastMonth;
  final String notes;

  TrackerMonthMeta copyWith({
    String? biggestWin,
    String? habitToSimplify,
    String? weightCheck,
    String? moodVsLastMonth,
    String? notes,
  }) {
    return TrackerMonthMeta(
      monthKey: monthKey,
      biggestWin: biggestWin ?? this.biggestWin,
      habitToSimplify: habitToSimplify ?? this.habitToSimplify,
      weightCheck: weightCheck ?? this.weightCheck,
      moodVsLastMonth: moodVsLastMonth ?? this.moodVsLastMonth,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => {
        'month_key': monthKey,
        'biggest_win': biggestWin,
        'habit_to_simplify': habitToSimplify,
        'weight_check': weightCheck,
        'mood_vs_last_month': moodVsLastMonth,
        'notes': notes,
      };

  factory TrackerMonthMeta.fromMap(Map<String, dynamic> map) =>
      TrackerMonthMeta(
        monthKey: map['month_key'] as String,
        biggestWin: map['biggest_win'] as String? ?? '',
        habitToSimplify: map['habit_to_simplify'] as String? ?? '',
        weightCheck: map['weight_check'] as String? ?? '',
        moodVsLastMonth: map['mood_vs_last_month'] as String? ?? '',
        notes: map['notes'] as String? ?? '',
      );
}

/// Note category chip model.
class NoteCategory {
  const NoteCategory({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final int colorValue;
  final int sortOrder;

  NoteCategory copyWith({
    String? name,
    int? colorValue,
    int? sortOrder,
  }) {
    return NoteCategory(
      id: id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'color_value': colorValue,
        'sort_order': sortOrder,
      };

  factory NoteCategory.fromMap(Map<String, dynamic> map) => NoteCategory(
        id: map['id'] as String,
        name: map['name'] as String,
        colorValue: (map['color_value'] as num).toInt(),
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      );
}

/// Rich formatting metadata stored per note.
class NoteStyle {
  const NoteStyle({
    this.fontFamily = 'System',
    this.fontSize = 15,
    this.textAlign = 'left',
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.highlightColor,
    this.textColor,
  });

  final String fontFamily;
  final double fontSize;
  final String textAlign; // left, center, right
  final bool isBold;
  final bool isItalic;
  final bool isUnderline;
  final int? highlightColor;
  final int? textColor;

  NoteStyle copyWith({
    String? fontFamily,
    double? fontSize,
    String? textAlign,
    bool? isBold,
    bool? isItalic,
    bool? isUnderline,
    int? highlightColor,
    bool clearHighlight = false,
    int? textColor,
    bool clearTextColor = false,
  }) {
    return NoteStyle(
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      textAlign: textAlign ?? this.textAlign,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isUnderline: isUnderline ?? this.isUnderline,
      highlightColor:
          clearHighlight ? null : (highlightColor ?? this.highlightColor),
      textColor: clearTextColor ? null : (textColor ?? this.textColor),
    );
  }

  String encode() => jsonEncode({
        'fontFamily': fontFamily,
        'fontSize': fontSize,
        'textAlign': textAlign,
        'isBold': isBold,
        'isItalic': isItalic,
        'isUnderline': isUnderline,
        'highlightColor': highlightColor,
        'textColor': textColor,
      });

  factory NoteStyle.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const NoteStyle();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return NoteStyle(
        fontFamily: m['fontFamily'] as String? ?? 'System',
        fontSize: (m['fontSize'] as num?)?.toDouble() ?? 15,
        textAlign: m['textAlign'] as String? ?? 'left',
        isBold: m['isBold'] as bool? ?? false,
        isItalic: m['isItalic'] as bool? ?? false,
        isUnderline: m['isUnderline'] as bool? ?? false,
        highlightColor: (m['highlightColor'] as num?)?.toInt(),
        textColor: (m['textColor'] as num?)?.toInt(),
      );
    } catch (_) {
      return const NoteStyle();
    }
  }
}

/// Checklist item inside a note.
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.text,
    this.checked = false,
  });

  final String id;
  final String text;
  final bool checked;

  ChecklistItem copyWith({String? text, bool? checked}) => ChecklistItem(
        id: id,
        text: text ?? this.text,
        checked: checked ?? this.checked,
      );

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'checked': checked};

  factory ChecklistItem.fromJson(Map<String, dynamic> j) => ChecklistItem(
        id: j['id'] as String,
        text: j['text'] as String? ?? '',
        checked: j['checked'] as bool? ?? false,
      );
}

/// Notes sort order.
enum NoteSortMode { editedDesc, createdDesc, titleAsc, color }

/// Note entity. When [isLocked] or [isHidden] is true, [title] and [body]
/// are stored encrypted in SQLite as [encryptedPayload] and kept blank in
/// unencrypted columns.
class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.body,
    this.categoryId,
    required this.colorValue,
    required this.isPinned,
    required this.isLocked,
    required this.isHidden,
    required this.isTrashed,
    this.trashedAt,
    required this.createdAt,
    required this.updatedAt,
    this.style = const NoteStyle(),
    this.checklist = const [],
    this.encryptedPayload,
  });

  final String id;
  final String title;
  final String body;
  final String? categoryId;
  final int colorValue;
  final bool isPinned;
  final bool isLocked;
  final bool isHidden;
  final bool isTrashed;
  final DateTime? trashedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final NoteStyle style;
  final List<ChecklistItem> checklist;
  final String? encryptedPayload;

  bool get isProtected => isLocked || isHidden;

  NoteItem copyWith({
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    int? colorValue,
    bool? isPinned,
    bool? isLocked,
    bool? isHidden,
    bool? isTrashed,
    DateTime? trashedAt,
    bool clearTrashedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    NoteStyle? style,
    List<ChecklistItem>? checklist,
    String? encryptedPayload,
    bool clearEncryptedPayload = false,
  }) {
    return NoteItem(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      colorValue: colorValue ?? this.colorValue,
      isPinned: isPinned ?? this.isPinned,
      isLocked: isLocked ?? this.isLocked,
      isHidden: isHidden ?? this.isHidden,
      isTrashed: isTrashed ?? this.isTrashed,
      trashedAt: clearTrashedAt ? null : (trashedAt ?? this.trashedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      style: style ?? this.style,
      checklist: checklist ?? this.checklist,
      encryptedPayload: clearEncryptedPayload
          ? null
          : (encryptedPayload ?? this.encryptedPayload),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': isProtected ? '' : title,
        'body': isProtected ? '' : body,
        'category_id': categoryId,
        'color_value': colorValue,
        'is_pinned': isPinned ? 1 : 0,
        'is_locked': isLocked ? 1 : 0,
        'is_hidden': isHidden ? 1 : 0,
        'is_trashed': isTrashed ? 1 : 0,
        'trashed_at': trashedAt?.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'style_json': style.encode(),
        'checklist_json': isProtected
            ? '[]'
            : jsonEncode(checklist.map((e) => e.toJson()).toList()),
        'encrypted_payload': encryptedPayload,
      };

  factory NoteItem.fromMap(Map<String, dynamic> map) {
    final rawChecklist = map['checklist_json'] as String? ?? '[]';
    List<ChecklistItem> parsedList = const [];
    try {
      final list = jsonDecode(rawChecklist) as List<dynamic>;
      parsedList = list
          .map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}

    return NoteItem(
      id: map['id'] as String,
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      categoryId: map['category_id'] as String?,
      colorValue: (map['color_value'] as num).toInt(),
      isPinned: (map['is_pinned'] as num?) == 1,
      isLocked: (map['is_locked'] as num?) == 1,
      isHidden: (map['is_hidden'] as num?) == 1,
      isTrashed: (map['is_trashed'] as num?) == 1,
      trashedAt: map['trashed_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (map['trashed_at'] as num).toInt(),
            ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num).toInt(),
      ),
      style: NoteStyle.decode(map['style_json'] as String?),
      checklist: parsedList,
      encryptedPayload: map['encrypted_payload'] as String?,
    );
  }
}

/// Pomodoro tag (strictly monochrome shade).
class PomodoroTag {
  const PomodoroTag({
    required this.id,
    required this.name,
    this.shade = 0xFF8A8A8A,
  });

  final String id;
  final String name;
  final int shade;

  PomodoroTag copyWith({String? name, int? shade}) => PomodoroTag(
        id: id,
        name: name ?? this.name,
        shade: shade ?? this.shade,
      );

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'shade': shade};

  factory PomodoroTag.fromMap(Map<String, dynamic> map) => PomodoroTag(
        id: map['id'] as String,
        name: map['name'] as String,
        shade: (map['shade'] as num?)?.toInt() ?? 0xFF8A8A8A,
      );
}

/// Timer modes supported in S4 Pomodoro.
enum TimerMode { pomodoro, stopwatch, countdown, intervals }

/// Completed focus/timer record.
class PomodoroSession {
  const PomodoroSession({
    required this.id,
    required this.mode,
    required this.tagName,
    required this.durationSeconds,
    required this.startedAt,
    required this.endedAt,
    this.linkedHabitId,
  });

  final String id;
  final TimerMode mode;
  final String tagName;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime endedAt;
  final String? linkedHabitId;

  Map<String, dynamic> toMap() => {
        'id': id,
        'mode': mode.name,
        'tag_name': tagName,
        'duration_seconds': durationSeconds,
        'started_at': startedAt.millisecondsSinceEpoch,
        'ended_at': endedAt.millisecondsSinceEpoch,
        'linked_habit_id': linkedHabitId,
      };

  factory PomodoroSession.fromMap(Map<String, dynamic> map) {
    final modeName = map['mode'] as String? ?? 'pomodoro';
    return PomodoroSession(
      id: map['id'] as String,
      mode: TimerMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => TimerMode.pomodoro,
      ),
      tagName: map['tag_name'] as String? ?? 'Focus',
      durationSeconds: (map['duration_seconds'] as num).toInt(),
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['started_at'] as num).toInt(),
      ),
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['ended_at'] as num).toInt(),
      ),
      linkedHabitId: map['linked_habit_id'] as String?,
    );
  }
}

/// Formatting helper: `DateTime(2026, 2, 5)` -> `'2026-02-05'`.
String formatDateKey(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formatting helper: `DateTime(2026, 2, 5)` -> `'2026-02'`.
String formatMonthKey(int year, int month) {
  final y = year.toString().padLeft(4, '0');
  final m = month.toString().padLeft(2, '0');
  return '$y-$m';
}

/// Parses `'YYYY-MM-DD'` back to a date-only [DateTime].
DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}
