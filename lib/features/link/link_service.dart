import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../core/state/app_state.dart';

/// Represents an active, short-lived, consent-confirmed device pairing session.
class LinkSession {
  const LinkSession({
    required this.code,
    required this.keyHex,
    required this.createdAt,
    required this.expiresAt,
    this.lanBaseUrl,
  });

  final String code;
  final String keyHex;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// Direct local Wi-Fi server origin (e.g. `http://192.168.1.24:48210`).
  /// Null if the OS restricted binding a local socket.
  final String? lanBaseUrl;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  int get unixSeconds => createdAt.millisecondsSinceEpoch ~/ 1000;

  /// Safe web/app deep-link QR payload. The 256-bit secret key sits strictly
  /// inside the URL fragment (`#`) so web servers and proxies never receive it.
  String get webQrPayload =>
      'https://zolcai.github.io/QuiteGram/link.html'
      '#pair=1&code=${Uri.encodeComponent(code)}'
      '&key=${Uri.encodeComponent(keyHex)}'
      '&t=$unixSeconds';

  /// Native app custom-scheme deep link (`quietgram://pair?...`).
  String get nativeUri =>
      'quietgram://pair?v=1&code=${Uri.encodeComponent(code)}'
      '&key=${Uri.encodeComponent(keyHex)}'
      '&t=$unixSeconds';

  /// Direct offline Wi-Fi QR payload (opens Quiet Gram web companion straight
  /// from the host device with zero internet required).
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

/// Summary returned after pulling a synced snapshot from another device.
class SyncResult {
  const SyncResult({
    required this.habits,
    required this.marks,
    required this.notes,
    required this.sessions,
  });

  final int habits;
  final int marks;
  final int notes;
  final int sessions;
}

/// Offline, zero-cloud Link a Device engine.
///
/// Hosts a temporary local Wi-Fi HTTP server only after the user explicitly
/// confirms barcode generation, authenticates snapshot requests with a
/// 256-bit ephemeral key, excludes hidden notes completely, and closes the
/// socket immediately on revoke, expiry, or screen exit.
class LinkService {
  static const sessionDuration = Duration(minutes: 2);
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final _codeRegex = RegExp(r'^QG-[A-Z0-9]{4}-[A-Z0-9]{4}$');
  static final _hexKeyRegex = RegExp(r'^[a-fA-F0-9]{64}$');

  HttpServer? _server;
  LinkSession? _session;
  Timer? _expiryTimer;
  AppState? _hostedState;

  LinkSession? get currentSession => _session;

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

  /// Starts a confirmed local Wi-Fi pairing session and embedded web server.
  Future<LinkSession> startSession(
    AppState state, {
    void Function()? onExpired,
  }) async {
    await stopSession();
    _hostedState = state;

    String? lanBaseUrl;
    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      _server = server;
      final ip = await _bestLocalIpv4();
      if (ip != null) {
        lanBaseUrl = 'http://$ip:${server.port}';
      } else {
        lanBaseUrl = 'http://127.0.0.1:${server.port}';
      }
      server.listen(
        _handleRequest,
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      // Even if socket binding is restricted (sandbox/firewall), web QR works.
      _server = null;
      lanBaseUrl = null;
    }

    final session = createEphemeralSession(lanBaseUrl: lanBaseUrl);
    _session = session;

    _expiryTimer = Timer(sessionDuration, () {
      stopSession();
      onExpired?.call();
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
  /// Hidden notes are strictly excluded; locked notes omit plaintext previews.
  static Future<Map<String, dynamic>> buildSafeSnapshot(AppState state) async {
    final tables = await state.db.exportAllTables();
    final rawNotes = (tables['notes'] as List?) ?? const [];
    final safeNotes = <Map<String, dynamic>>[];

    for (final item in rawNotes) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      if ((map['is_hidden'] as int? ?? 0) == 1) continue;
      if ((map['is_locked'] as int? ?? 0) == 1) {
        map['title'] = 'Locked note';
      }
      safeNotes.add(map);
    }

    return {
      'app': 'Quiet Gram',
      'version': 1,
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

  /// Parses any Quiet Gram pairing link (`https://...#pair=1...`,
  /// `quietgram://pair?...`, or `http://192.168.x.x:PORT/#code=...&key=...`).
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

  /// Fetches a workspace snapshot from another Quiet Gram device over local
  /// Wi-Fi and applies it safely while preserving this device's hidden notes.
  static Future<SyncResult> pullFromDevice(
    String rawLink,
    AppState state, {
    http.Client? client,
  }) async {
    final parsed = parsePairingInput(rawLink);
    if (parsed == null) {
      throw const FormatException(
        'Enter a valid Quiet Gram Wi-Fi link (http://192.168.x.x:PORT/#pair=1&code=...&key=...).',
      );
    }
    if (parsed.origin == null || !parsed.origin!.startsWith('http://')) {
      throw const FormatException(
        'To sync data directly over Wi-Fi, paste the direct http://192.168.x.x link shown on the other device.',
      );
    }

    final endpoint = Uri.parse(
      '${parsed.origin}/api/snapshot?code=${Uri.encodeComponent(parsed.code)}',
    );
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final resp = await httpClient
          .get(endpoint, headers: {'X-QG-Key': parsed.keyHex})
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        throw const FormatException(
          'Pairing key expired or invalid. Regenerate the barcode on the other device.',
        );
      }
      if (resp.statusCode != 200) {
        throw FormatException('Device responded with HTTP ${resp.statusCode}.');
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['tables'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid Quiet Gram snapshot payload.');
      }

      final incomingTables = Map<String, dynamic>.from(
        decoded['tables'] as Map<String, dynamic>,
      );

      // Preserve existing hidden notes on the receiving device so syncing never
      // wipes the user's private hidden vault.
      final localTables = await state.db.exportAllTables();
      final localHidden = ((localTables['notes'] as List?) ?? const [])
          .whereType<Map>()
          .where((n) => (n['is_hidden'] as int? ?? 0) == 1)
          .map((n) => Map<String, dynamic>.from(n))
          .toList();
      final incomingNotes = ((incomingTables['notes'] as List?) ?? const [])
          .whereType<Map>()
          .where((n) => (n['is_hidden'] as int? ?? 0) != 1)
          .map((n) => Map<String, dynamic>.from(n))
          .toList();
      incomingTables['notes'] = [...incomingNotes, ...localHidden];

      await state.db.importAllTables(incomingTables);
      await state.reloadDatabase();

      return SyncResult(
        habits: ((incomingTables['habits'] as List?) ?? const []).length,
        marks: ((incomingTables['entry_marks'] as List?) ?? const []).length,
        notes: incomingNotes.length,
        sessions:
            ((incomingTables['pomodoro_sessions'] as List?) ?? const []).length,
      );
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

      if (req.uri.path == '/api/snapshot') {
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
        final snap = await buildSafeSnapshot(state);
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(snap));
        await req.response.close();
        return;
      }

      // Root route: serve self-contained dark-green/beige Quiet Gram companion.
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
<title>Quiet Gram — Local Wi-Fi Sync</title>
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
    <div class="title">Quiet Gram</div>
    <div class="pill" id="status">Syncing…</div>
  </div>
  <div class="body">
    <p class="msg" id="msg">Reading directly from your linked device over local Wi-Fi — zero cloud servers.</p>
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
  function card(title, rows){
    var c = document.createElement('div'); c.className = 'card';
    var h = document.createElement('h3'); h.textContent = title + ' (' + rows.length + ')';
    c.appendChild(h);
    var ul = document.createElement('ul');
    if(!rows.length){
      var e = document.createElement('li'); e.textContent = 'None yet'; ul.appendChild(e);
    } else {
      rows.slice(0, 14).forEach(function(r){
        var li = document.createElement('li');
        var a = document.createElement('span'); a.textContent = r[0];
        var b = document.createElement('span'); b.className = 'm'; b.textContent = r[1];
        li.appendChild(a); li.appendChild(b); ul.appendChild(li);
      });
    }
    c.appendChild(ul); gridEl.appendChild(c);
  }
  if(!code || !key){
    statusEl.textContent = 'Missing key';
    msgEl.textContent = 'Scan a fresh barcode from Quiet Gram to open a synced session.';
    return;
  }
  fetch('/api/snapshot?code=' + encodeURIComponent(code), { headers: { 'X-QG-Key': key } })
    .then(function(r){ if(!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
    .then(function(data){
      statusEl.textContent = 'Sync ON · ' + code;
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
      statusEl.textContent = 'Expired';
      msgEl.textContent = 'This pairing link expired or was revoked on the host device.';
    });
})();
</script>
</body>
</html>''';
}
