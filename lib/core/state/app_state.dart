import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../data/app_database.dart';
import '../data/models.dart';
import '../data/status_engine.dart';
import '../security/crypto_service.dart';
import '../security/security_controller.dart';
import '../theme/grove_theme.dart';

/// Unified offline state container shared across all 5 Grove sections.
class AppState extends ChangeNotifier {
  AppState({
    required this.db,
    required this.prefs,
    required this.crypto,
    required this.security,
  });

  final AppDatabase db;
  final SharedPreferences prefs;
  final CryptoService crypto;
  final SecurityController security;
  final Uuid _uuid = const Uuid();

  // Preferences keys
  static const _kDarkMode = 'grove_dark_mode';
  static const _kAnimationsEnabled = 'qg_animations_enabled';
  static const _kHasSeenTutorial = 'qg_has_seen_tutorial';
  static const _kTodoColor = 'grove_color_todo';
  static const _kTrackerColor = 'grove_color_tracker';
  static const _kNotesColor = 'grove_color_notes';
  static const _kProgressColor = 'grove_color_progress';
  static const _kTrackerMotto = 'grove_tracker_motto';
  static const _kTrackerQuote = 'grove_tracker_quote';
  static const _kProgressQuote = 'qg_progress_quote';
  static const _kPomoThemeId = 'qg_pomo_theme_id';
  static const _kPomoCustomImage = 'qg_pomo_custom_image';
  static const _kPomoFontOverride = 'qg_pomo_font_override';
  static const _kPomoAutoFont = 'qg_pomo_auto_font';

  // Theme & customizable section colours (Pomodoro uses its own theme picker).
  bool _isDarkMode = true;
  bool _animationsEnabled = true;
  bool _hasSeenTutorial = false;
  Color _todoColor = GroveTheme.defaultTodoColor;
  Color _trackerColor = GroveTheme.defaultTrackerColor;
  Color _notesColor = GroveTheme.defaultNotesColor;
  Color _progressColor = GroveTheme.defaultProgressColor;

  String _pomoThemeId = 'monochrome';
  String? _pomoCustomImagePath;
  int? _pomoFontColorOverride;
  int _pomoAutoFontColor = 0xFFD9D9D9;

  String _trackerMotto =
      'Small steady steps compound quietly.\nShowing up beats perfection.';
  String _trackerQuote = 'A small attempt today beats waiting for tomorrow.';
  String _progressQuote = 'Rise from the ashes like a Phoenix.';

  // Domain state
  List<HabitItem> _habits = [];
  List<EntryMark> _marks = [];
  Map<String, EntryMark> _indexedMarks = {};
  final Map<String, Timer> _postponeTimers = {};
  final Map<String, EntryStatus> _pendingVisualStatus = {};
  Map<String, TrackerMonthMeta> _trackerMeta = {};
  List<NoteCategory> _categories = [];
  List<NoteItem> _notes = [];
  List<PomodoroTag> _pomoTags = [];
  List<PomodoroSession> _pomoSessions = [];
  bool _initialized = false;

  // Getters
  bool get isInitialized => _initialized;
  bool get isDarkMode => _isDarkMode;
  bool get animationsEnabled => _animationsEnabled;
  bool get hasSeenTutorial => _hasSeenTutorial;
  Color get todoColor => _todoColor;
  Color get trackerColor => _trackerColor;
  Color get notesColor => _notesColor;
  Color get progressColor => _progressColor;
  String get trackerMotto => _trackerMotto;
  String get trackerQuote => _trackerQuote;
  String get progressQuote => _progressQuote;
  String get pomoThemeId => _pomoThemeId;
  String? get pomoCustomImagePath => _pomoCustomImagePath;
  int? get pomoFontColorOverride => _pomoFontColorOverride;
  int get pomoAutoFontColor => _pomoAutoFontColor;

  List<HabitItem> get habits => List.unmodifiable(_habits);
  /// Committed marks used for carry-over (blue dot) & completion % math.
  Map<String, EntryMark> get indexedMarks => _indexedMarks;
  List<NoteCategory> get categories => List.unmodifiable(_categories);
  List<NoteItem> get allNotes => List.unmodifiable(_notes);
  List<PomodoroTag> get pomodoroTags => List.unmodifiable(_pomoTags);
  List<PomodoroSession> get pomodoroSessions => List.unmodifiable(_pomoSessions);

  /// Visual status shown on the tapped circle/cell (reflects pending blue dot
  /// immediately without prematurely triggering tomorrow's carry-over).
  EntryStatus visualStatusFor(
    String habitId,
    String dateKey,
    int slot,
    EntryStatus fallback,
  ) {
    final key = StatusEngine.markKey(habitId, dateKey, slot);
    return _pendingVisualStatus[key] ?? _indexedMarks[key]?.status ?? fallback;
  }

  Color accentForSection(AppSection section) {
    switch (section) {
      case AppSection.todo:
        return _todoColor;
      case AppSection.tracker:
        return _trackerColor;
      case AppSection.notes:
        return _notesColor;
      case AppSection.pomodoro:
        return GroveTheme.pomoDigit;
      case AppSection.progress:
        return _progressColor;
    }
  }

  /// Normal (non-hidden, non-trashed) notes only. Hidden notes NEVER appear here.
  List<NoteItem> get visibleNotes =>
      _notes.where((n) => !n.isHidden && !n.isTrashed).toList();

  /// Trashed non-hidden notes.
  List<NoteItem> get trashedNotes =>
      _notes.where((n) => n.isTrashed && !n.isHidden).toList();

  /// Hidden non-trashed notes (only shown inside the PIN-gated Hidden area).
  List<NoteItem> get hiddenNotes =>
      _notes.where((n) => n.isHidden && !n.isTrashed).toList();

  Future<void> init() async {
    _loadPrefs();
    await security.load();
    await reloadDatabase();
    _initialized = true;
    notifyListeners();
  }

  void _loadPrefs() {
    _isDarkMode = prefs.getBool(_kDarkMode) ?? true;
    _animationsEnabled = prefs.getBool(_kAnimationsEnabled) ?? true;
    _hasSeenTutorial = prefs.getBool(_kHasSeenTutorial) ?? false;
    _todoColor = Color(prefs.getInt(_kTodoColor) ?? GroveTheme.defaultTodoColor.toARGB32());
    _trackerColor = Color(prefs.getInt(_kTrackerColor) ?? GroveTheme.defaultTrackerColor.toARGB32());
    _notesColor = Color(prefs.getInt(_kNotesColor) ?? GroveTheme.defaultNotesColor.toARGB32());
    _progressColor = Color(prefs.getInt(_kProgressColor) ?? GroveTheme.defaultProgressColor.toARGB32());
    _trackerMotto = prefs.getString(_kTrackerMotto) ?? _trackerMotto;
    _trackerQuote = prefs.getString(_kTrackerQuote) ?? _trackerQuote;
    _progressQuote = prefs.getString(_kProgressQuote) ?? _progressQuote;
    _pomoThemeId = prefs.getString(_kPomoThemeId) ?? 'monochrome';
    _pomoCustomImagePath = prefs.getString(_kPomoCustomImage);
    _pomoFontColorOverride = prefs.getInt(_kPomoFontOverride);
    _pomoAutoFontColor = prefs.getInt(_kPomoAutoFont) ?? 0xFFD9D9D9;
  }

  Future<void> reloadDatabase() async {
    _habits = await db.getHabits();
    _marks = await db.getAllMarks();
    _indexedMarks = StatusEngine.indexMarks(_marks);
    final metas = await db.getAllTrackerMeta();
    _trackerMeta = {for (final m in metas) m.monthKey: m};
    _categories = await db.getNoteCategories();
    _notes = await db.getAllNotes();
    _pomoTags = await db.getPomodoroTags();
    _pomoSessions = await db.getPomodoroSessions();
    notifyListeners();
  }

  // --- Theme & quotes ---
  Future<void> setDarkMode(bool dark) async {
    _isDarkMode = dark;
    await prefs.setBool(_kDarkMode, dark);
    notifyListeners();
  }

  Future<void> setAnimationsEnabled(bool enabled) async {
    _animationsEnabled = enabled;
    await prefs.setBool(_kAnimationsEnabled, enabled);
    notifyListeners();
  }

  Future<void> markTutorialSeen() async {
    if (_hasSeenTutorial) return;
    _hasSeenTutorial = true;
    await prefs.setBool(_kHasSeenTutorial, true);
    notifyListeners();
  }

  Future<void> setPomodoroTheme({
    required String themeId,
    String? customImagePath,
    bool clearCustomImage = false,
    int? autoFontColor,
    int? fontOverride,
    bool clearFontOverride = false,
  }) async {
    _pomoThemeId = themeId;
    await prefs.setString(_kPomoThemeId, themeId);
    if (clearCustomImage) {
      _pomoCustomImagePath = null;
      await prefs.remove(_kPomoCustomImage);
    } else if (customImagePath != null) {
      _pomoCustomImagePath = customImagePath;
      await prefs.setString(_kPomoCustomImage, customImagePath);
    }
    if (autoFontColor != null) {
      _pomoAutoFontColor = autoFontColor;
      await prefs.setInt(_kPomoAutoFont, autoFontColor);
    }
    if (clearFontOverride) {
      _pomoFontColorOverride = null;
      await prefs.remove(_kPomoFontOverride);
    } else if (fontOverride != null) {
      _pomoFontColorOverride = fontOverride;
      await prefs.setInt(_kPomoFontOverride, fontOverride);
    }
    notifyListeners();
  }

  Future<void> setSectionColor(AppSection section, Color color) async {
    switch (section) {
      case AppSection.todo:
        _todoColor = color;
        await prefs.setInt(_kTodoColor, color.toARGB32());
        break;
      case AppSection.tracker:
        _trackerColor = color;
        await prefs.setInt(_kTrackerColor, color.toARGB32());
        break;
      case AppSection.notes:
        _notesColor = color;
        await prefs.setInt(_kNotesColor, color.toARGB32());
        break;
      case AppSection.progress:
        _progressColor = color;
        await prefs.setInt(_kProgressColor, color.toARGB32());
        break;
      case AppSection.pomodoro:
        // Strictly monochrome — ignore custom colours.
        return;
    }
    notifyListeners();
  }

  Future<void> setTrackerMotto(String value) async {
    _trackerMotto = value;
    await prefs.setString(_kTrackerMotto, value);
    notifyListeners();
  }

  Future<void> setTrackerQuote(String value) async {
    _trackerQuote = value;
    await prefs.setString(_kTrackerQuote, value);
    notifyListeners();
  }

  Future<void> setProgressQuote(String value) async {
    _progressQuote = value;
    await prefs.setString(_kProgressQuote, value);
    notifyListeners();
  }

  Map<String, dynamic> exportSettingsMap() => {
        'isDarkMode': _isDarkMode,
        'animationsEnabled': _animationsEnabled,
        'hasSeenTutorial': _hasSeenTutorial,
        'todoColor': _todoColor.toARGB32(),
        'trackerColor': _trackerColor.toARGB32(),
        'notesColor': _notesColor.toARGB32(),
        'progressColor': _progressColor.toARGB32(),
        'trackerMotto': _trackerMotto,
        'trackerQuote': _trackerQuote,
        'progressQuote': _progressQuote,
        'pomoThemeId': _pomoThemeId,
        'pomoFontColorOverride': _pomoFontColorOverride,
      };

  Future<void> importSettingsMap(Map<String, dynamic>? s) async {
    if (s == null) return;
    if (s['isDarkMode'] is bool) await setDarkMode(s['isDarkMode'] as bool);
    if (s['animationsEnabled'] is bool) {
      await setAnimationsEnabled(s['animationsEnabled'] as bool);
    }
    if (s['hasSeenTutorial'] == true) {
      await markTutorialSeen();
    }
    if (s['todoColor'] is int) await setSectionColor(AppSection.todo, Color(s['todoColor'] as int));
    if (s['trackerColor'] is int) await setSectionColor(AppSection.tracker, Color(s['trackerColor'] as int));
    if (s['notesColor'] is int) await setSectionColor(AppSection.notes, Color(s['notesColor'] as int));
    if (s['progressColor'] is int) await setSectionColor(AppSection.progress, Color(s['progressColor'] as int));
    if (s['trackerMotto'] is String) await setTrackerMotto(s['trackerMotto'] as String);
    if (s['trackerQuote'] is String) await setTrackerQuote(s['trackerQuote'] as String);
    if (s['progressQuote'] is String) await setProgressQuote(s['progressQuote'] as String);
    if (s['pomoThemeId'] is String) {
      await setPomodoroTheme(
        themeId: s['pomoThemeId'] as String,
        fontOverride: s['pomoFontColorOverride'] is int
            ? s['pomoFontColorOverride'] as int
            : null,
      );
    }
  }

  // --- Habits & Marks (shared by To-Do, Tracker, Progress) ---
  Future<HabitItem> addHabit({
    required String name,
    required ItemType type,
    required RepeatSchedule schedule,
    required int colorValue,
    required String iconKey,
    int? scheduledHour,
    int? scheduledMinute,
  }) async {
    final item = HabitItem(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      schedule: schedule,
      colorValue: colorValue,
      iconKey: iconKey,
      sortOrder: _habits.length,
      createdAt: DateTime.now(),
      scheduledHour: scheduledHour,
      scheduledMinute: scheduledMinute,
    );
    await db.upsertHabit(item);
    _habits = [..._habits, item];
    notifyListeners();
    return item;
  }

  Future<void> updateHabit(HabitItem item) async {
    await db.upsertHabit(item);
    final idx = _habits.indexWhere((h) => h.id == item.id);
    if (idx != -1) {
      _habits = [..._habits]..[idx] = item;
    }
    notifyListeners();
  }

  Future<void> deleteHabit(String id) async {
    await db.deleteHabit(id);
    _habits = _habits.where((h) => h.id != id).toList();
    _marks = _marks.where((m) => m.habitId != id).toList();
    _indexedMarks = StatusEngine.indexMarks(_marks);
    notifyListeners();
  }

  Future<void> reorderHabits(int oldIndex, int newIndex) async {
    final list = [..._habits];
    if (newIndex > oldIndex) newIndex--;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _habits = [
      for (int i = 0; i < list.length; i++) list[i].copyWith(sortOrder: i),
    ];
    await db.reorderHabits(_habits);
    notifyListeners();
  }

  /// Exact tap cycle:
  /// empty -> green tick (done) -> red cross (notDone) -> yellow dash (skipped)
  /// -> blue dot (postponed) -> empty.
  static EntryStatus nextCycleStatus(EntryStatus current) {
    switch (current) {
      case EntryStatus.unmarked:
        return EntryStatus.done;
      case EntryStatus.done:
        return EntryStatus.notDone;
      case EntryStatus.notDone:
        return EntryStatus.skipped;
      case EntryStatus.skipped:
        return EntryStatus.postponed;
      case EntryStatus.postponed:
        return EntryStatus.unmarked;
    }
  }

  /// Cycles an entry to the next status. Postponing (blue dot) only commits to
  /// tomorrow after [postponeDelay] so tapping through it never postpones.
  Future<void> cycleMarkStatus({
    required String habitId,
    required String dateKey,
    required int slot,
    Duration postponeDelay = const Duration(milliseconds: 650),
  }) async {
    final safeSlot = slot.clamp(0, 1);
    final key = StatusEngine.markKey(habitId, dateKey, safeSlot);
    final current = _pendingVisualStatus[key] ??
        _indexedMarks[key]?.status ??
        EntryStatus.unmarked;
    final next = nextCycleStatus(current);

    // Cancel any previous pending postpone timer for this entry.
    _postponeTimers.remove(key)?.cancel();

    if (next == EntryStatus.postponed) {
      // Show blue dot immediately WITHOUT committing carry-over yet!
      _pendingVisualStatus[key] = EntryStatus.postponed;
      notifyListeners();
      _postponeTimers[key] = Timer(postponeDelay, () {
        _postponeTimers.remove(key);
        _pendingVisualStatus.remove(key);
        setMarkStatus(
          habitId: habitId,
          dateKey: dateKey,
          slot: safeSlot,
          status: EntryStatus.postponed,
        );
      });
      return;
    }

    _pendingVisualStatus.remove(key);
    await setMarkStatus(
      habitId: habitId,
      dateKey: dateKey,
      slot: safeSlot,
      status: next,
    );
  }

  /// Sets or clears a mark immediately. Changes automatically show in both
  /// To-Do and Tracker (for Habits).
  Future<void> setMarkStatus({
    required String habitId,
    required String dateKey,
    required int slot,
    required EntryStatus status,
  }) async {
    final now = DateTime.now();
    final safeSlot = slot.clamp(0, 1);
    final key = StatusEngine.markKey(habitId, dateKey, safeSlot);
    _postponeTimers.remove(key)?.cancel();
    _pendingVisualStatus.remove(key);

    if (status == EntryStatus.unmarked) {
      _marks.removeWhere(
        (m) => m.habitId == habitId && m.dateKey == dateKey && m.slot == safeSlot,
      );
      _indexedMarks = StatusEngine.indexMarks(_marks);
      notifyListeners();
      await db.deleteMark(habitId, dateKey, safeSlot);
    } else {
      final mark = EntryMark(
        habitId: habitId,
        dateKey: dateKey,
        slot: safeSlot,
        status: status,
        updatedAt: now,
      );
      _marks.removeWhere(
        (m) => m.habitId == habitId && m.dateKey == dateKey && m.slot == safeSlot,
      );
      _marks.add(mark);
      _indexedMarks = StatusEngine.indexMarks(_marks);
      notifyListeners();
      await db.upsertMark(mark);
    }
  }

  // --- Tracker Month Meta ---
  TrackerMonthMeta trackerMetaFor(int year, int month) {
    final key = formatMonthKey(year, month);
    return _trackerMeta[key] ?? TrackerMonthMeta(monthKey: key);
  }

  Future<void> saveTrackerMeta(TrackerMonthMeta meta) async {
    await db.upsertTrackerMeta(meta);
    _trackerMeta[meta.monthKey] = meta;
    notifyListeners();
  }

  // --- Note Categories ---
  Future<NoteCategory> addCategory(String name, int colorValue) async {
    final cat = NoteCategory(
      id: _uuid.v4(),
      name: name.trim(),
      colorValue: colorValue,
      sortOrder: _categories.length,
    );
    await db.upsertNoteCategory(cat);
    _categories = [..._categories, cat];
    notifyListeners();
    return cat;
  }

  Future<void> updateCategory(NoteCategory cat) async {
    await db.upsertNoteCategory(cat);
    final idx = _categories.indexWhere((c) => c.id == cat.id);
    if (idx != -1) {
      _categories = [..._categories]..[idx] = cat;
    }
    notifyListeners();
  }

  Future<void> reorderCategories(int oldIndex, int newIndex) async {
    final list = [..._categories];
    if (newIndex > oldIndex) newIndex--;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _categories = [
      for (int i = 0; i < list.length; i++) list[i].copyWith(sortOrder: i),
    ];
    await db.reorderCategories(_categories);
    notifyListeners();
  }

  /// Deleting a category preserves its notes (sets their categoryId to null).
  Future<void> deleteCategory(String id) async {
    await db.deleteNoteCategory(id);
    _categories = _categories.where((c) => c.id != id).toList();
    _notes = _notes
        .map((n) => n.categoryId == id ? n.copyWith(clearCategory: true) : n)
        .toList();
    notifyListeners();
  }

  // --- Notes & Encryption ---
  Future<NoteItem> _sealNoteIfProtected(NoteItem note) async {
    if (!note.isProtected) {
      return note.copyWith(clearEncryptedPayload: true);
    }
    final dek = security.dek;
    if (dek == null) {
      throw StateError('PIN must be unlocked before encrypting a note.');
    }
    final plainJson = jsonEncode({
      'title': note.title,
      'body': note.body,
      'checklist': note.checklist.map((e) => e.toJson()).toList(),
    });
    final encrypted = await crypto.encryptString(plainJson, dek);
    return note.copyWith(encryptedPayload: encrypted);
  }

  /// Decrypts a locked/hidden note into an editable copy in memory.
  Future<NoteItem> decryptNote(NoteItem note) async {
    if (!note.isProtected || note.encryptedPayload == null) return note;
    final dek = security.dek;
    if (dek == null) {
      throw StateError('PIN must be unlocked before reading encrypted notes.');
    }
    final raw = await crypto.decryptString(note.encryptedPayload!, dek);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['checklist'] as List<dynamic>? ?? const [])
        .map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return note.copyWith(
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      checklist: list,
    );
  }

  Future<NoteItem> saveNote(NoteItem note) async {
    final sealed = await _sealNoteIfProtected(note);
    await db.upsertNote(sealed);
    final idx = _notes.indexWhere((n) => n.id == sealed.id);
    if (idx == -1) {
      _notes = [sealed, ..._notes];
    } else {
      _notes = [..._notes]..[idx] = sealed;
    }
    notifyListeners();
    return sealed;
  }

  NoteItem newDraftNote({String? categoryId, int? colorValue}) {
    final now = DateTime.now();
    return NoteItem(
      id: _uuid.v4(),
      title: '',
      body: '',
      categoryId: categoryId,
      colorValue: colorValue ??
          (_isDarkMode ? const Color(0xFF1F2622).toARGB32() : const Color(0xFFF3E6B8).toARGB32()),
      isPinned: false,
      isLocked: false,
      isHidden: false,
      isTrashed: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> trashNote(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final updated = _notes[idx].copyWith(
      isTrashed: true,
      isPinned: false,
      trashedAt: DateTime.now(),
    );
    await db.upsertNote(updated);
    _notes = [..._notes]..[idx] = updated;
    notifyListeners();
  }

  Future<void> restoreNote(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final updated = _notes[idx].copyWith(
      isTrashed: false,
      clearTrashedAt: true,
      updatedAt: DateTime.now(),
    );
    await db.upsertNote(updated);
    _notes = [..._notes]..[idx] = updated;
    notifyListeners();
  }

  Future<void> deleteNotePermanently(String id) async {
    await db.deleteNotePermanently(id);
    _notes = _notes.where((n) => n.id != id).toList();
    notifyListeners();
  }

  // --- Pomodoro ---
  Future<PomodoroTag> addPomodoroTag(String name, int shade) async {
    final tag = PomodoroTag(
      id: _uuid.v4(),
      name: name.trim(),
      shade: shade,
    );
    await db.upsertPomodoroTag(tag);
    _pomoTags = [..._pomoTags, tag];
    notifyListeners();
    return tag;
  }

  Future<void> updatePomodoroTag(PomodoroTag tag) async {
    await db.upsertPomodoroTag(tag);
    final idx = _pomoTags.indexWhere((t) => t.id == tag.id);
    if (idx != -1) {
      _pomoTags = [..._pomoTags]..[idx] = tag;
    }
    notifyListeners();
  }

  Future<void> deletePomodoroTag(String id) async {
    await db.deletePomodoroTag(id);
    _pomoTags = _pomoTags.where((t) => t.id != id).toList();
    notifyListeners();
  }

  Future<void> recordPomodoroSession(PomodoroSession session) async {
    await db.insertPomodoroSession(session);
    _pomoSessions = [session, ..._pomoSessions];
    notifyListeners();
  }

  /// Total Pomodoro focus seconds inside a specific [year]/[month].
  int focusSecondsForMonth(int year, int month) {
    int total = 0;
    for (final s in _pomoSessions) {
      if (s.endedAt.year == year && s.endedAt.month == month) {
        total += s.durationSeconds;
      }
    }
    return total;
  }
}
