import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/state/app_state.dart';

/// Represents an active, consent-confirmed device pairing session.
class LinkSession {
  const LinkSession({
    required this.code,
    required this.keyHex,
    required this.createdAt,
    required this.expiresAt,
    this.lanBaseUrl,
    this.isPaired = false,
  });

  final String code;
  final String keyHex;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? lanBaseUrl;
  final bool isPaired;

  bool get isExpired => !isPaired && DateTime.now().isAfter(expiresAt);

  int get unixSeconds => createdAt.millisecondsSinceEpoch ~/ 1000;

  LinkSession copyWith({bool? isPaired, String? lanBaseUrl}) => LinkSession(
        code: code,
        keyHex: keyHex,
        createdAt: createdAt,
        expiresAt: expiresAt,
        lanBaseUrl: lanBaseUrl ?? this.lanBaseUrl,
        isPaired: isPaired ?? this.isPaired,
      );

  /// Safe web/app deep-link QR payload. Secret key stays strictly in `#`.
  String get webQrPayload =>
      'https://zolcai.github.io/QuellGram/link.html'
      '#pair=1&code=${Uri.encodeComponent(code)}'
      '&key=${Uri.encodeComponent(keyHex)}'
      '&t=$unixSeconds';

  /// Native app custom-scheme deep link (`quellgram://pair?...`).
  String get nativeUri =>
      'quellgram://pair?v=1&code=${Uri.encodeComponent(code)}'
      '&key=${Uri.encodeComponent(keyHex)}'
      '&t=$unixSeconds';

  /// Direct offline Wi-Fi QR payload (connects straight to this host device
  /// for instant bidirectional live auto-sync with zero internet required).
  String? get lanQrPayload {
    if (lanBaseUrl == null || lanBaseUrl!.isEmpty) return null;
    return '$lanBaseUrl/#pair=1&code=${Uri.encodeComponent(code)}'
        '&key=${Uri.encodeComponent(keyHex)}'
        '&t=$unixSeconds';
  }
}

/// Parsed pairing parameters from a scanned QR, web fragment, or pasted link.
class ParsedPairLink {
  const ParsedPairLink({
    required this.code,
    required this.keyHex,
    this.origin,
    this.timestampSeconds,
  });

  final String code;
  final String keyHex;
  final String? origin;
  final int? timestampSeconds;
}

/// Summary returned after syncing two devices via smart two-way merge.
class SyncResult {
  const SyncResult({
    required this.habits,
    required this.marks,
    required this.notes,
    required this.sessions,
    this.revision = 0,
  });

  final int habits;
  final int marks;
  final int notes;
  final int sessions;
  final int revision;
}

enum LiveSyncRole { idle, hosting, connected }

/// Offline, zero-cloud bidirectional Link a Device engine.
///
/// - **Host mode (usually Laptop):** Opens a local Wi-Fi HTTP server only after
///   explicit user confirmation. Accepts `POST /api/sync` from a paired phone,
///   merges both devices without ever wiping existing data, persists to SQLite,
///   and bumps `revision` so the phone stays synced live.
/// - **Client mode (usually Mobile):** Scanning the Laptop QR immediately pushes
///   Mobile's notes/habits/marks/Pomodoro to the Laptop via `POST /api/sync`,
///   receives the merged snapshot, and keeps syncing both ways automatically
///   (instant push on edit + 2-second heartbeat pull for Laptop edits).
class LinkService {
  static const sessionDuration = Duration(minutes: 2);
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final _codeRegex = RegExp(r'^QG-[A-Z0-9]{4}-[A-Z0-9]{4}$');
  static final _hexKeyRegex = RegExp(r'^[a-fA-F0-9]{64}$');

  HttpServer? _server;
  LinkSession? _session;
  Timer? _expiryTimer;
  AppState? _hostedState;
  int _revision = 1;
  bool _applyingRemote = false;

  int get revision => _revision;
  LinkSession? get currentSession => _session;
  bool get isHosting => _server != null && _session != null;
  bool get isApplyingRemote => _applyingRemote;

  VoidCallback? onPaired;
  void Function(SyncResult result)? onRemoteMerged;

  void bumpRevision() {
    if (_applyingRemote) return;
    _revision += 1;
  }

  /// Pure generator for unit tests and UI without opening a socket.
  static LinkSession createEphemeralSession({
    DateTime? now,
    String? lanBaseUrl,
  }) {
    final rng = Random.secure();
    final keyBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final keyHex = keyBytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final partA = List.generate(
      4,
      (_) => _alphabet[rng.nextInt(_alphabet.length)],
    ).join();
    final partB = List.generate(
      4,
      (_) => _alphabet[rng.nextInt(_alphabet.length)],
    ).join();
    final created = now ?? DateTime.now();
    return LinkSession(
      code: 'QG-$partA-$partB',
      keyHex: keyHex,
      createdAt: created,
      expiresAt: created.add(sessionDuration),
      lanBaseUrl: lanBaseUrl,
    );
  }

  /// Starts a confirmed local Wi-Fi hosting session and embedded sync server.
  Future<LinkSession> startSession(
    AppState state, {
    void Function()? onExpired,
  }) async {
    await stopSession();
    _hostedState = state;
    _revision = 1;

    String? lanBaseUrl;
    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      _server = server;
      final ip = await _bestLocalIpv4();
      lanBaseUrl = ip != null
          ? 'http://$ip:${server.port}'
          : 'http://127.0.0.1:${server.port}';
      server.listen(
        _handleRequest,
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      _server = null;
      lanBaseUrl = null;
    }

    final session = createEphemeralSession(lanBaseUrl: lanBaseUrl);
    _session = session;

    _expiryTimer = Timer(sessionDuration, () {
      // Only expire an UNPAIRED invite barcode. Once paired, keep live sync ON
      // until the user explicitly taps Disconnect / Revoke.
      if (_session != null && !_session!.isPaired) {
        stopSession();
        onExpired?.call();
      }
    });

    return session;
  }

  /// Immediately wipes session secrets and closes the local Wi-Fi socket.
  Future<void> stopSession() async {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _session = null;
    _hostedState = null;
    final srv = _server;
    _server = null;
    if (srv != null) {
      try {
        await srv.close(force: true);
      } catch (_) {}
    }
  }

  /// Builds a privacy-safe workspace snapshot.
  /// - Hidden notes (`is_hidden == 1`) are ALWAYS excluded.
  /// - For browser read-only previews (`forAppSync == false`), locked notes
  ///   hide their title and plaintext body.
  /// - For app-to-app sync (`forAppSync == true`), locked notes keep their
  ///   encrypted payload & metadata intact so merging never corrupts titles.
  static Future<Map<String, dynamic>> buildSafeSnapshot(
    AppState state, {
    bool forAppSync = false,
  }) async {
    final tables = await state.db.exportAllTables();
    return sanitizeTablesForTransfer(tables, forAppSync: forAppSync);
  }

  static Map<String, dynamic> sanitizeTablesForTransfer(
    Map<String, dynamic> tables, {
    bool forAppSync = false,
  }) {
    final rawNotes = (tables['notes'] as List?) ?? const [];
    final safeNotes = <Map<String, dynamic>>[];

    for (final item in rawNotes) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      if ((map['is_hidden'] as int? ?? 0) == 1) continue;
      if (!forAppSync && (map['is_locked'] as int? ?? 0) == 1) {
        map['title'] = 'Locked note';
        map['body'] = '';
      }
      safeNotes.add(map);
    }

    return {
      'app': 'QuellGram',
      'version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': {
        'habits': tables['habits'] ?? const [],
        'entry_marks': tables['entry_marks'] ?? const [],
        'tracker_meta': tables['tracker_meta'] ?? const [],
        'note_categories': tables['note_categories'] ?? const [],
        'notes': safeNotes,
        'pomodoro_tags': tables['pomodoro_tags'] ?? const [],
        'pomodoro_sessions': tables['pomodoro_sessions'] ?? const [],
      },
    };
  }

  /// Conflict-free bidirectional table merge so syncing an empty laptop with a
  /// populated phone NEVER wipes the phone — and simultaneous ticks on either
  /// device BOTH survive cleanly.
  static Map<String, dynamic> mergeTables(
    Map<String, dynamic> local,
    Map<String, dynamic> incoming,
  ) {
    List<Map<String, dynamic>> asMaps(Object? raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }

    int asInt(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;

    // 1. habits — union by id (keep newer created_at if same id)
    final habitsById = <String, Map<String, dynamic>>{};
    for (final h in asMaps(local['habits'])) {
      final id = h['id']?.toString();
      if (id != null && id.isNotEmpty) habitsById[id] = h;
    }
    for (final h in asMaps(incoming['habits'])) {
      final id = h['id']?.toString();
      if (id == null || id.isEmpty) continue;
      final existing = habitsById[id];
      if (existing == null ||
          asInt(h['created_at']) >= asInt(existing['created_at'])) {
        habitsById[id] = h;
      }
    }

    // 2. entry_marks — union by (habit_id, date_key, slot); newest updated_at wins
    final marksByKey = <String, Map<String, dynamic>>{};
    String markKey(Map<String, dynamic> m) =>
        '${m['habit_id']}|${m['date_key']}|${m['slot'] ?? 0}';
    for (final m in asMaps(local['entry_marks'])) {
      marksByKey[markKey(m)] = m;
    }
    for (final m in asMaps(incoming['entry_marks'])) {
      final k = markKey(m);
      final existing = marksByKey[k];
      if (existing == null ||
          asInt(m['updated_at']) >= asInt(existing['updated_at'])) {
        marksByKey[k] = m;
      }
    }

    // 3. tracker_meta — union by month_key; prefer non-empty values
    final metaByKey = <String, Map<String, dynamic>>{};
    for (final m in asMaps(local['tracker_meta'])) {
      final k = m['month_key']?.toString();
      if (k != null && k.isNotEmpty) metaByKey[k] = m;
    }
    for (final m in asMaps(incoming['tracker_meta'])) {
      final k = m['month_key']?.toString();
      if (k == null || k.isEmpty) continue;
      final existing = metaByKey[k];
      if (existing == null) {
        metaByKey[k] = m;
      } else {
        final merged = Map<String, dynamic>.from(existing);
        for (final field in const [
          'biggest_win',
          'habit_to_simplify',
          'weight_check',
          'mood_vs_last_month',
          'notes',
        ]) {
          final inVal = (m[field] ?? '').toString();
          final locVal = (existing[field] ?? '').toString();
          if (inVal.isNotEmpty && (locVal.isEmpty || inVal.length >= locVal.length)) {
            merged[field] = inVal;
          }
        }
        metaByKey[k] = merged;
      }
    }

    // 4. note_categories — union by id
    final catsById = <String, Map<String, dynamic>>{};
    for (final c in asMaps(local['note_categories'])) {
      final id = c['id']?.toString();
      if (id != null && id.isNotEmpty) catsById[id] = c;
    }
    for (final c in asMaps(incoming['note_categories'])) {
      final id = c['id']?.toString();
      if (id != null && id.isNotEmpty) catsById.putIfAbsent(id, () => c);
    }

    // 5. notes — union by id; latest updated_at wins; HIDDEN notes never imported
    //    and local hidden notes are always preserved safely!
    final notesById = <String, Map<String, dynamic>>{};
    final localHidden = <Map<String, dynamic>>[];
    for (final n in asMaps(local['notes'])) {
      if (asInt(n['is_hidden']) == 1) {
        localHidden.add(n);
        continue;
      }
      final id = n['id']?.toString();
      if (id != null && id.isNotEmpty) notesById[id] = n;
    }
    for (final n in asMaps(incoming['notes'])) {
      if (asInt(n['is_hidden']) == 1) continue;
      final id = n['id']?.toString();
      if (id == null || id.isEmpty) continue;
      final existing = notesById[id];
      if (existing == null ||
          asInt(n['updated_at']) >= asInt(existing['updated_at'])) {
        notesById[id] = n;
      }
    }

    // 6. pomodoro_tags — union by id
    final tagsById = <String, Map<String, dynamic>>{};
    for (final t in asMaps(local['pomodoro_tags'])) {
      final id = t['id']?.toString();
      if (id != null && id.isNotEmpty) tagsById[id] = t;
    }
    for (final t in asMaps(incoming['pomodoro_tags'])) {
      final id = t['id']?.toString();
      if (id != null && id.isNotEmpty) tagsById.putIfAbsent(id, () => t);
    }

    // 7. pomodoro_sessions — append-only union by id
    final sessionsById = <String, Map<String, dynamic>>{};
    for (final s in asMaps(local['pomodoro_sessions'])) {
      final id = s['id']?.toString();
      if (id != null && id.isNotEmpty) sessionsById[id] = s;
    }
    for (final s in asMaps(incoming['pomodoro_sessions'])) {
      final id = s['id']?.toString();
      if (id != null && id.isNotEmpty) sessionsById.putIfAbsent(id, () => s);
    }

    return {
      'habits': habitsById.values.toList(),
      'entry_marks': marksByKey.values.toList(),
      'tracker_meta': metaByKey.values.toList(),
      'note_categories': catsById.values.toList(),
      'notes': [...notesById.values, ...localHidden],
      'pomodoro_tags': tagsById.values.toList(),
      'pomodoro_sessions': sessionsById.values.toList(),
    };
  }

  /// Parses any QuellGram pairing link (`https://...#pair=1...`,
  /// `quellgram://pair?...`, or `http://192.168.x.x:PORT/#pair=1&code=...`).
  static ParsedPairLink? parsePairingInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } catch (_) {
      return null;
    }

    Map<String, String> params = {};
    if (uri.fragment.isNotEmpty) {
      try {
        params = Uri.splitQueryString(uri.fragment);
      } catch (_) {}
    }
    if (params['code'] == null || params['key'] == null) {
      params = {...params, ...uri.queryParameters};
    }

    final code = params['code']?.trim() ?? '';
    final key = params['key']?.trim() ?? '';
    if (!_codeRegex.hasMatch(code) || !_hexKeyRegex.hasMatch(key)) {
      return null;
    }

    final t = int.tryParse(params['t'] ?? '');
    String? origin;
    if ((uri.scheme == 'http' || uri.scheme == 'https') && uri.hasAuthority) {
      origin = '${uri.scheme}://${uri.authority}';
    }

    return ParsedPairLink(
      code: code,
      keyHex: key,
      origin: origin,
      timestampSeconds: t,
    );
  }

  /// Performs a true **bidirectional two-way merge** with a host QuellGram device:
  /// pushes this device's data (notes, habits, marks, Pomodoro) UP to the host
  /// AND pulls any newer changes from the host BACK down — never wiping data!
  static Future<SyncResult> syncWithHost(
    ParsedPairLink peer,
    AppState state, {
    http.Client? client,
  }) async {
    if (peer.origin == null || !peer.origin!.startsWith('http://')) {
      throw const FormatException(
        'To auto-sync over Wi-Fi, scan the Direct Wi-Fi QR on the laptop or paste its http://192.168.x.x link.',
      );
    }

    final endpoint = Uri.parse(
      '${peer.origin}/api/sync?code=${Uri.encodeComponent(peer.code)}',
    );
    final outgoing = await buildSafeSnapshot(state, forAppSync: true);
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final resp = await httpClient
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'X-QG-Key': peer.keyHex,
              'X-QG-Mode': 'app',
            },
            body: jsonEncode(outgoing),
          )
          .timeout(const Duration(seconds: 8));

      if (resp.statusCode == 401 || resp.statusCode == 403 || resp.statusCode == 410) {
        throw const FormatException(
          'Pairing expired or revoked on the laptop. Generate a fresh barcode on the laptop and scan again.',
        );
      }
      if (resp.statusCode != 200) {
        throw FormatException('Device responded with HTTP ${resp.statusCode}.');
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['tables'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid QuellGram sync response.');
      }

      final localTables = await state.db.exportAllTables();
      final merged = mergeTables(
        localTables,
        decoded['tables'] as Map<String, dynamic>,
      );

      await state.db.importAllTables(merged);
      await state.reloadDatabase();

      final visibleMergedNotes = ((merged['notes'] as List?) ?? const [])
          .whereType<Map>()
          .where((n) => (n['is_hidden'] as int? ?? 0) != 1)
          .length;

      return SyncResult(
        habits: ((merged['habits'] as List?) ?? const []).length,
        marks: ((merged['entry_marks'] as List?) ?? const []).length,
        notes: visibleMergedNotes,
        sessions: ((merged['pomodoro_sessions'] as List?) ?? const []).length,
        revision: (decoded['revision'] as int?) ?? 0,
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  /// Backward-compatible wrapper used by Paste Link / scanner callers.
  static Future<SyncResult> pullFromDevice(
    String rawLink,
    AppState state, {
    http.Client? client,
  }) async {
    final parsed = parsePairingInput(rawLink);
    if (parsed == null) {
      throw const FormatException(
        'Enter a valid QuellGram Wi-Fi link (http://192.168.x.x:PORT/#pair=1&code=...&key=...).',
      );
    }
    return syncWithHost(parsed, state, client: client);
  }

  /// Checks host revision lightly; pulls & merges only when the host changed.
  static Future<SyncResult?> pullIfChanged(
    ParsedPairLink peer,
    AppState state,
    int knownRevision, {
    http.Client? client,
  }) async {
    if (peer.origin == null || !peer.origin!.startsWith('http://')) return null;
    final endpoint = Uri.parse(
      '${peer.origin}/api/snapshot?code=${Uri.encodeComponent(peer.code)}&rev=$knownRevision',
    );
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final resp = await httpClient
          .get(endpoint, headers: {
            'X-QG-Key': peer.keyHex,
            'X-QG-Mode': 'app',
          })
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['changed'] == false) return null;
      if (decoded['tables'] is! Map<String, dynamic>) return null;

      final localTables = await state.db.exportAllTables();
      final merged = mergeTables(
        localTables,
        decoded['tables'] as Map<String, dynamic>,
      );

      await state.db.importAllTables(merged);
      await state.reloadDatabase();

      final visibleMergedNotes = ((merged['notes'] as List?) ?? const [])
          .whereType<Map>()
          .where((n) => (n['is_hidden'] as int? ?? 0) != 1)
          .length;

      return SyncResult(
        habits: ((merged['habits'] as List?) ?? const []).length,
        marks: ((merged['entry_marks'] as List?) ?? const []).length,
        notes: visibleMergedNotes,
        sessions: ((merged['pomodoro_sessions'] as List?) ?? const []).length,
        revision: (decoded['revision'] as int?) ?? knownRevision,
      );
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> _handleRequest(HttpRequest req) async {
    try {
      final session = _session;
      final state = _hostedState;
      req.response.headers.set('Cache-Control', 'no-store');
      req.response.headers.set('X-Content-Type-Options', 'nosniff');

      if (session == null || state == null || session.isExpired) {
        req.response.statusCode = HttpStatus.gone;
        req.response.write('Pairing session expired.');
        await req.response.close();
        return;
      }

      if (req.uri.path == '/api/snapshot' || req.uri.path == '/api/sync') {
        final providedKey =
            req.headers.value('x-qg-key') ??
            req.uri.queryParameters['key'] ??
            '';
        final providedCode = req.uri.queryParameters['code'] ?? session.code;
        if (!_constantTimeEquals(providedKey, session.keyHex) ||
            !_constantTimeEquals(providedCode, session.code)) {
          req.response.statusCode = HttpStatus.unauthorized;
          req.response.write('Invalid pairing credentials.');
          await req.response.close();
          return;
        }

        final isApp = req.headers.value('x-qg-mode') == 'app';

        // Mark session as paired on first authenticated request so live sync
        // stays ON even after the 2-minute invite timer passes!
        if (!session.isPaired) {
          _expiryTimer?.cancel();
          _expiryTimer = null;
          _session = session.copyWith(isPaired: true);
          onPaired?.call();
        }

        if (req.uri.path == '/api/sync' && req.method == 'POST') {
          final bodyStr = await utf8.decoder.bind(req).join();
          final decoded = jsonDecode(bodyStr);
          if (decoded is! Map<String, dynamic> ||
              decoded['tables'] is! Map<String, dynamic>) {
            req.response.statusCode = HttpStatus.badRequest;
            req.response.write('Invalid snapshot payload.');
            await req.response.close();
            return;
          }

          final localTables = await state.db.exportAllTables();
          final merged = mergeTables(
            localTables,
            decoded['tables'] as Map<String, dynamic>,
          );

          _applyingRemote = true;
          try {
            await state.db.importAllTables(merged);
            await state.reloadDatabase();
          } finally {
            _applyingRemote = false;
          }

          _revision += 1;
          final visibleNotes = ((merged['notes'] as List?) ?? const [])
              .whereType<Map>()
              .where((n) => (n['is_hidden'] as int? ?? 0) != 1)
              .length;
          onRemoteMerged?.call(
            SyncResult(
              habits: ((merged['habits'] as List?) ?? const []).length,
              marks: ((merged['entry_marks'] as List?) ?? const []).length,
              notes: visibleNotes,
              sessions:
                  ((merged['pomodoro_sessions'] as List?) ?? const []).length,
              revision: _revision,
            ),
          );

          final reply = sanitizeTablesForTransfer(
            merged,
            forAppSync: isApp,
          );
          reply['revision'] = _revision;
          reply['changed'] = true;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(reply));
          await req.response.close();
          return;
        }

        // Fast revision check for live 2-second heartbeat polling.
        final clientRev = int.tryParse(req.uri.queryParameters['rev'] ?? '');
        if (clientRev != null && clientRev == _revision) {
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({'revision': _revision, 'changed': false}),
          );
          await req.response.close();
          return;
        }

        final snap = await buildSafeSnapshot(state, forAppSync: isApp);
        snap['revision'] = _revision;
        snap['changed'] = true;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(snap));
        await req.response.close();
        return;
      }

      // Root route: serve self-contained auto-refreshing QuellGram web companion.
      req.response.headers.contentType = ContentType.html;
      req.response.write(_companionHtml);
      await req.response.close();
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      } catch (_) {}
    }
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static Future<String?> _bestLocalIpv4() async {
    try {
      final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          if (addr.isLoopback) continue;
          final s = addr.address;
          if (s.startsWith('192.168.') ||
              s.startsWith('10.') ||
              s.startsWith('172.')) {
            return s;
          }
          fallback ??= s;
        }
      }
      return fallback;
    } catch (_) {
      return null;
    }
  }

  static const String _companionHtml = r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>QuellGram — Live Local Wi-Fi Sync</title>
<style>
  :root{color-scheme:dark;}
  *{box-sizing:border-box}
  body{margin:0;background:#060A07;color:#F2F0EA;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;padding:20px}
  .shell{max-width:720px;margin:0 auto;border:1px solid rgba(200,180,138,.28);border-radius:20px;overflow:hidden;background:#0C1410}
  .top{display:flex;justify-content:space-between;align-items:center;padding:16px 20px;background:#14281C;border-bottom:1px solid rgba(255,255,255,.08)}
  .title{font-size:20px;font-weight:700;color:#EADFC8}
  .pill{font-size:11px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:#9EE2B9;background:rgba(79,192,123,.14);border:1px solid rgba(79,192,123,.35);padding:5px 10px;border-radius:99px}
  .body{padding:20px}
  .msg{font-size:13px;color:#A3B3A6;margin:0 0 16px}
  .grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px}
  .card{background:#131C17;border:1px solid rgba(255,255,255,.08);border-radius:14px;padding:14px}
  .card h3{margin:0 0 10px;font-size:12px;letter-spacing:.1em;text-transform:uppercase;color:#C8B48A}
  ul{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:7px}
  li{display:flex;justify-content:space-between;gap:8px;font-size:13px;padding:7px 10px;border-radius:8px;background:#0B110E;border:1px solid rgba(255,255,255,.05)}
  span.m{color:#A3B3A6;font-size:11.5px;white-space:nowrap}
</style>
</head>
<body>
<div class="shell">
  <div class="top">
    <div class="title">QuellGram</div>
    <div class="pill" id="status">Syncing…</div>
  </div>
  <div class="body">
    <p class="msg" id="msg">Live two-way local Wi-Fi view — auto-refreshes every 2 seconds. Zero cloud servers.</p>
    <div class="grid" id="grid"></div>
  </div>
</div>
<script>
(function(){
  var params = new URLSearchParams((location.hash || '').replace(/^#/, ''));
  var code = params.get('code') || '';
  var key = params.get('key') || '';
  var statusEl = document.getElementById('status');
  var msgEl = document.getElementById('msg');
  var gridEl = document.getElementById('grid');
  var rev = -1;
  function card(title, rows){
    var c = document.createElement('div'); c.className = 'card';
    var h = document.createElement('h3'); h.textContent = title + ' (' + rows.length + ')';
    c.appendChild(h);
    var ul = document.createElement('ul');
    if(!rows.length){
      var e = document.createElement('li'); e.textContent = 'None yet'; ul.appendChild(e);
    } else {
      rows.slice(0, 20).forEach(function(r){
        var li = document.createElement('li');
        var a = document.createElement('span'); a.textContent = r[0];
        var b = document.createElement('span'); b.className = 'm'; b.textContent = r[1];
        li.appendChild(a); li.appendChild(b); ul.appendChild(li);
      });
    }
    c.appendChild(ul); gridEl.appendChild(c);
  }
  function refresh(){
    if(!code || !key){
      statusEl.textContent = 'Missing key';
      msgEl.textContent = 'Scan a fresh barcode from QuellGram to open a live synced session.';
      return;
    }
    fetch('/api/snapshot?code=' + encodeURIComponent(code) + '&rev=' + rev, { headers: { 'X-QG-Key': key } })
      .then(function(r){ if(!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
      .then(function(data){
        if(data.changed === false) return;
        rev = data.revision || 0;
        statusEl.textContent = 'Live Sync · ' + code;
        var t = data.tables || {};
        var habits = (t.habits || []).map(function(h){ return [h.name || 'Habit', h.type === 'task' ? 'Task' : 'Habit']; });
        var notes = (t.notes || []).map(function(n){ return [n.is_locked ? 'Locked note' : (n.title || 'Note'), n.is_locked ? 'Encrypted' : 'Note']; });
        var pomo = (t.pomodoro_sessions || []).map(function(s){ return [s.tag_name || 'Focus', Math.round((s.duration_seconds || 0) / 60) + 'm']; });
        gridEl.textContent = '';
        card('Habits & Tasks', habits);
        card('Notes', notes);
        card('Focus Sessions', pomo);
      })
      .catch(function(){
        statusEl.textContent = 'Disconnected';
        msgEl.textContent = 'This pairing link expired or was revoked on the host device.';
      });
  }
  refresh();
  setInterval(refresh, 2000);
})();
</script>
</body>
</html>''';
}

/// App-wide singleton keeping bidirectional local Wi-Fi auto-sync alive even
/// after leaving `LinkDeviceScreen` — so ticking a habit or saving a note on
/// Mobile updates Laptop immediately, and ticking on Laptop updates Mobile
/// within ~2 seconds.
class LiveSyncManager extends ChangeNotifier {
  LiveSyncManager._();
  static final LiveSyncManager instance = LiveSyncManager._();

  static const _kPeerPref = 'qg_live_sync_peer_v1';

  final LinkService _host = LinkService();
  AppState? _attachedState;
  LiveSyncRole _role = LiveSyncRole.idle;
  ParsedPairLink? _peer;
  SyncResult? _lastResult;
  int _lastRev = 0;
  Timer? _pollTimer;
  Timer? _pushDebounce;
  bool _busySync = false;
  bool _applyingRemote = false;

  LiveSyncRole get role => _role;
  LinkSession? get hostSession => _host.currentSession;
  ParsedPairLink? get connectedPeer => _peer;
  SyncResult? get lastResult => _lastResult;
  bool get isActive => _role != LiveSyncRole.idle;

  void attachState(AppState state) {
    if (_attachedState == state) return;
    _attachedState?.removeListener(_onLocalStateChanged);
    _attachedState = state;
    state.addListener(_onLocalStateChanged);
  }

  /// Restores a previously paired peer silently if saved locally.
  Future<void> tryRestorePeer(AppState state, SharedPreferences prefs) async {
    attachState(state);
    if (_role != LiveSyncRole.idle) return;
    final raw = prefs.getString(_kPeerPref);
    if (raw == null || raw.isEmpty) return;
    final parsed = LinkService.parsePairingInput(raw);
    if (parsed == null) {
      await prefs.remove(_kPeerPref);
      return;
    }
    _peer = parsed;
    _role = LiveSyncRole.connected;
    _startClientPolling();
    notifyListeners();
  }

  Future<LinkSession> startHosting(
    AppState state, {
    void Function()? onExpired,
  }) async {
    attachState(state);
    _stopClientPolling();
    _peer = null;
    _host.onPaired = () {
      notifyListeners();
    };
    _host.onRemoteMerged = (res) {
      _lastResult = res;
      _lastRev = res.revision;
      notifyListeners();
    };
    final session = await _host.startSession(
      state,
      onExpired: () {
        _role = LiveSyncRole.idle;
        notifyListeners();
        onExpired?.call();
      },
    );
    _role = LiveSyncRole.hosting;
    notifyListeners();
    return session;
  }

  /// Connects as a syncing client (e.g. Mobile scanning Laptop QR):
  /// pushes Mobile's data UP to Laptop, pulls merged state back, and enables
  /// continuous two-way auto-sync!
  Future<SyncResult> connectAndSync(String rawLink, AppState state) async {
    final parsed = LinkService.parsePairingInput(rawLink);
    if (parsed == null) {
      throw const FormatException(
        'Enter a valid QuellGram Wi-Fi link (http://192.168.x.x:PORT/#pair=1&code=...&key=...).',
      );
    }
    attachState(state);
    await _host.stopSession();

    _applyingRemote = true;
    final SyncResult result;
    try {
      result = await LinkService.syncWithHost(parsed, state);
    } finally {
      _applyingRemote = false;
    }

    _peer = parsed;
    _lastResult = result;
    _lastRev = result.revision;
    _role = LiveSyncRole.connected;
    await state.prefs.setString(_kPeerPref, rawLink);
    _startClientPolling();
    notifyListeners();
    return result;
  }

  Future<void> disconnect() async {
    _stopClientPolling();
    _pushDebounce?.cancel();
    _pushDebounce = null;
    await _host.stopSession();
    _peer = null;
    _lastResult = null;
    _lastRev = 0;
    _role = LiveSyncRole.idle;
    await _attachedState?.prefs.remove(_kPeerPref);
    notifyListeners();
  }

  void _onLocalStateChanged() {
    if (_applyingRemote || _host.isApplyingRemote) return;
    if (_role == LiveSyncRole.hosting) {
      _host.bumpRevision();
      return;
    }
    if (_role == LiveSyncRole.connected && _peer != null) {
      _pushDebounce?.cancel();
      _pushDebounce = Timer(const Duration(milliseconds: 300), () {
        unawaited(_pushNow());
      });
    }
  }

  Future<void> _pushNow() async {
    final state = _attachedState;
    final peer = _peer;
    if (state == null || peer == null || _busySync) return;
    _busySync = true;
    _applyingRemote = true;
    try {
      final res = await LinkService.syncWithHost(peer, state);
      _lastResult = res;
      _lastRev = res.revision;
      notifyListeners();
    } catch (_) {
      // Peer temporarily offline — stay paired & retry on next heartbeat/edit.
    } finally {
      _applyingRemote = false;
      _busySync = false;
    }
  }

  void _startClientPolling() {
    _stopClientPolling();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_pollOnce());
    });
  }

  void _stopClientPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _pollOnce() async {
    final state = _attachedState;
    final peer = _peer;
    if (state == null || peer == null || _busySync) return;
    _busySync = true;
    _applyingRemote = true;
    try {
      final res = await LinkService.pullIfChanged(peer, state, _lastRev);
      if (res != null) {
        _lastResult = res;
        _lastRev = res.revision;
        notifyListeners();
      }
    } catch (_) {
      // Ignore transient LAN hiccups.
    } finally {
      _applyingRemote = false;
      _busySync = false;
    }
  }
}
