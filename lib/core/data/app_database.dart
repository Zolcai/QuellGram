import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'models.dart';

/// Offline SQLite database working identically on Android, iOS, Linux, macOS,
/// and Windows.
class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;
  Database get raw => _db;

  static Future<AppDatabase> open({bool inMemory = false}) async {
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String dbPath;
    if (inMemory) {
      dbPath = inMemoryDatabasePath;
    } else {
      final dir = await getApplicationDocumentsDirectory();
      dbPath = p.join(dir.path, 'grove_offline.db');
    }

    final db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE habits ADD COLUMN scheduled_hour INTEGER');
      await db.execute('ALTER TABLE habits ADD COLUMN scheduled_minute INTEGER');
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE habits (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        schedule TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        icon_key TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        scheduled_hour INTEGER,
        scheduled_minute INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE entry_marks (
        habit_id TEXT NOT NULL,
        date_key TEXT NOT NULL,
        slot INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (habit_id, date_key, slot),
        FOREIGN KEY (habit_id) REFERENCES habits (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE tracker_meta (
        month_key TEXT PRIMARY KEY,
        biggest_win TEXT NOT NULL DEFAULT '',
        habit_to_simplify TEXT NOT NULL DEFAULT '',
        weight_check TEXT NOT NULL DEFAULT '',
        mood_vs_last_month TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE note_categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL DEFAULT '',
        body TEXT NOT NULL DEFAULT '',
        category_id TEXT,
        color_value INTEGER NOT NULL,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_locked INTEGER NOT NULL DEFAULT 0,
        is_hidden INTEGER NOT NULL DEFAULT 0,
        is_trashed INTEGER NOT NULL DEFAULT 0,
        trashed_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        style_json TEXT NOT NULL DEFAULT '{}',
        checklist_json TEXT NOT NULL DEFAULT '[]',
        encrypted_payload TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE pomodoro_tags (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        shade INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pomodoro_sessions (
        id TEXT PRIMARY KEY,
        mode TEXT NOT NULL,
        tag_name TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        ended_at INTEGER NOT NULL,
        linked_habit_id TEXT
      )
    ''');

    await _seedDefaults(db);
  }

  static Future<void> _seedDefaults(Database db) async {
    // Default note categories matching S3 spec (All is virtual, Home & Work real).
    await db.insert('note_categories', {
      'id': 'cat_home',
      'name': 'Home',
      'color_value': 0xFF4F8A68,
      'sort_order': 0,
    });
    await db.insert('note_categories', {
      'id': 'cat_work',
      'name': 'Work',
      'color_value': 0xFF6B9AC4,
      'sort_order': 1,
    });

    // Default monochrome Pomodoro tags.
    final tags = [
      ('tag_focus', 'Focus', 0xFFD9D9D9),
      ('tag_study', 'Study', 0xFFA6A6A6),
      ('tag_read', 'Read', 0xFF737373),
      ('tag_work', 'Deep Work', 0xFF595959),
    ];
    for (final t in tags) {
      await db.insert('pomodoro_tags', {
        'id': t.$1,
        'name': t.$2,
        'shade': t.$3,
      });
    }
  }

  // --- Habits ---
  Future<List<HabitItem>> getHabits() async {
    final rows = await _db.query('habits', orderBy: 'sort_order ASC, created_at ASC');
    return rows.map(HabitItem.fromMap).toList();
  }

  Future<void> upsertHabit(HabitItem habit) => _db.insert(
        'habits',
        habit.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> deleteHabit(String id) async {
    await _db.delete('entry_marks', where: 'habit_id = ?', whereArgs: [id]);
    await _db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> reorderHabits(List<HabitItem> ordered) async {
    final batch = _db.batch();
    for (int i = 0; i < ordered.length; i++) {
      batch.update(
        'habits',
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [ordered[i].id],
      );
    }
    await batch.commit(noResult: true);
  }

  // --- Entry marks ---
  Future<List<EntryMark>> getAllMarks() async {
    final rows = await _db.query('entry_marks');
    return rows.map(EntryMark.fromMap).toList();
  }

  Future<void> upsertMark(EntryMark mark) => _db.insert(
        'entry_marks',
        mark.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> deleteMark(String habitId, String dateKey, int slot) =>
      _db.delete(
        'entry_marks',
        where: 'habit_id = ? AND date_key = ? AND slot = ?',
        whereArgs: [habitId, dateKey, slot],
      );

  // --- Tracker Month Meta ---
  Future<List<TrackerMonthMeta>> getAllTrackerMeta() async {
    final rows = await _db.query('tracker_meta');
    return rows.map(TrackerMonthMeta.fromMap).toList();
  }

  Future<void> upsertTrackerMeta(TrackerMonthMeta meta) => _db.insert(
        'tracker_meta',
        meta.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // --- Note Categories ---
  Future<List<NoteCategory>> getNoteCategories() async {
    final rows = await _db.query('note_categories', orderBy: 'sort_order ASC');
    return rows.map(NoteCategory.fromMap).toList();
  }

  Future<void> upsertNoteCategory(NoteCategory cat) => _db.insert(
        'note_categories',
        cat.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Deleting a category preserves its notes by clearing their `category_id`.
  Future<void> deleteNoteCategory(String id) async {
    await _db.update(
      'notes',
      {'category_id': null},
      where: 'category_id = ?',
      whereArgs: [id],
    );
    await _db.delete('note_categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> reorderCategories(List<NoteCategory> ordered) async {
    final batch = _db.batch();
    for (int i = 0; i < ordered.length; i++) {
      batch.update(
        'note_categories',
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [ordered[i].id],
      );
    }
    await batch.commit(noResult: true);
  }

  // --- Notes ---
  Future<List<NoteItem>> getAllNotes() async {
    final rows = await _db.query('notes', orderBy: 'updated_at DESC');
    return rows.map(NoteItem.fromMap).toList();
  }

  Future<void> upsertNote(NoteItem note) => _db.insert(
        'notes',
        note.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> deleteNotePermanently(String id) =>
      _db.delete('notes', where: 'id = ?', whereArgs: [id]);

  // --- Pomodoro ---
  Future<List<PomodoroTag>> getPomodoroTags() async {
    final rows = await _db.query('pomodoro_tags');
    return rows.map(PomodoroTag.fromMap).toList();
  }

  Future<void> upsertPomodoroTag(PomodoroTag tag) => _db.insert(
        'pomodoro_tags',
        tag.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> deletePomodoroTag(String id) =>
      _db.delete('pomodoro_tags', where: 'id = ?', whereArgs: [id]);

  Future<List<PomodoroSession>> getPomodoroSessions() async {
    final rows = await _db.query('pomodoro_sessions', orderBy: 'ended_at DESC');
    return rows.map(PomodoroSession.fromMap).toList();
  }

  Future<void> insertPomodoroSession(PomodoroSession s) => _db.insert(
        'pomodoro_sessions',
        s.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // --- Backup helpers ---
  Future<Map<String, dynamic>> exportAllTables() async {
    return {
      'habits': await _db.query('habits'),
      'entry_marks': await _db.query('entry_marks'),
      'tracker_meta': await _db.query('tracker_meta'),
      'note_categories': await _db.query('note_categories'),
      'notes': await _db.query('notes'),
      'pomodoro_tags': await _db.query('pomodoro_tags'),
      'pomodoro_sessions': await _db.query('pomodoro_sessions'),
    };
  }

  Future<void> importAllTables(Map<String, dynamic> data) async {
    await _db.transaction((txn) async {
      for (final table in const [
        'entry_marks',
        'habits',
        'tracker_meta',
        'notes',
        'note_categories',
        'pomodoro_sessions',
        'pomodoro_tags',
      ]) {
        await txn.delete(table);
      }

      Future<void> insertList(String table) async {
        final raw = data[table];
        if (raw is! List) return;
        for (final row in raw) {
          if (row is Map<String, dynamic>) {
            await txn.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }

      await insertList('habits');
      await insertList('entry_marks');
      await insertList('tracker_meta');
      await insertList('note_categories');
      await insertList('notes');
      await insertList('pomodoro_tags');
      await insertList('pomodoro_sessions');
    });
  }

  Future<void> close() => _db.close();
}
