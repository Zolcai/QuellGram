/* Quiet Gram — Secure Consent-First QR Pairing & App-Matched Web Companion */
(function () {
  'use strict';

  var SESSION_SECONDS = 120;
  var MAX_AGE_SECONDS = 180;
  var ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  var DAY_CODES = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
  var CYCLE_STATES = ['empty', 'done', 'cross', 'skip', 'postpone'];
  var CYCLE_GLYPHS = { empty: '\u25CB', done: '\u2713', cross: '\u00D7', skip: '\u2212', postpone: '\u2022' };
  var CYCLE_LABELS = {
    empty: 'Unmarked',
    done: 'Done',
    cross: 'Not done',
    skip: 'Skipped today',
    postpone: 'Postponed to tomorrow',
  };

  var gateShell = document.getElementById('gate-shell');
  var viewGate = document.getElementById('view-gate');
  var viewSession = document.getElementById('view-session');
  var viewLinked = document.getElementById('view-linked');
  var sessionAlert = document.getElementById('session-alert');
  var qrContainer = document.getElementById('qr-container');
  var qrTimerEl = document.getElementById('qr-timer');
  var pairCodeEl = document.getElementById('pair-code');
  var linkedSyncLabel = document.getElementById('linked-sync-label');
  var btnOpenNativeApp = document.getElementById('btn-open-native-app');
  var toastEl = document.getElementById('toast');

  var toastTimer = null;
  var countdownTimer = null;
  var remaining = SESSION_SECONDS;
  var activeSession = null;

  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () {
      toastEl.classList.remove('show');
    }, 2200);
  }

  function showAlert(msg) {
    if (!sessionAlert) return;
    if (!msg) {
      sessionAlert.hidden = true;
      sessionAlert.textContent = '';
      return;
    }
    sessionAlert.textContent = msg;
    sessionAlert.hidden = false;
  }

  function copyText(text, label) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(
        function () { showToast(label + ' copied'); },
        function () { showToast('Select and copy manually'); }
      );
    } else {
      showToast('Select and copy manually');
    }
  }

  function randomHex(byteCount) {
    var bytes = new Uint8Array(byteCount);
    window.crypto.getRandomValues(bytes);
    var hex = '';
    for (var i = 0; i < bytes.length; i++) {
      hex += bytes[i].toString(16).padStart(2, '0');
    }
    return hex;
  }

  function randomCode() {
    var raw = new Uint8Array(8);
    window.crypto.getRandomValues(raw);
    var a = '';
    var b = '';
    for (var i = 0; i < 4; i++) a += ALPHABET[raw[i] % ALPHABET.length];
    for (var j = 4; j < 8; j++) b += ALPHABET[raw[j] % ALPHABET.length];
    return 'QG-' + a + '-' + b;
  }

  function stopCountdown() {
    if (countdownTimer) {
      clearInterval(countdownTimer);
      countdownTimer = null;
    }
  }

  function renderTimer() {
    var m = Math.floor(remaining / 60);
    var s = remaining % 60;
    if (qrTimerEl) qrTimerEl.textContent = m + ':' + String(s).padStart(2, '0');
  }

  function clearUrlHash() {
    if (window.location.hash && window.history && window.history.replaceState) {
      window.history.replaceState(null, '', window.location.pathname + window.location.search);
    }
  }

  function buildNativeUri(session) {
    return (
      'quietgram://pair?v=1&code=' +
      encodeURIComponent(session.code) +
      '&key=' +
      encodeURIComponent(session.key) +
      '&t=' +
      encodeURIComponent(String(session.t))
    );
  }

  function buildQrWebUrl(session) {
    // Secret key lives strictly in the URL fragment (#) so servers never receive or log it.
    var base = window.location.origin + window.location.pathname;
    return (
      base +
      '#pair=1&code=' +
      encodeURIComponent(session.code) +
      '&key=' +
      encodeURIComponent(session.key) +
      '&t=' +
      encodeURIComponent(String(session.t))
    );
  }

  function showGate(alertMessage) {
    stopCountdown();
    activeSession = null;
    if (qrContainer) qrContainer.textContent = '';
    gateShell.hidden = false;
    viewGate.hidden = false;
    viewSession.hidden = true;
    viewLinked.hidden = true;
    showAlert(alertMessage || '');
  }

  function startSession() {
    showAlert('');
    stopCountdown();
    var session = {
      code: randomCode(),
      key: randomHex(32), // 256-bit ephemeral key
      t: Math.floor(Date.now() / 1000),
    };
    activeSession = session;

    var qrUrl = buildQrWebUrl(session);
    if (pairCodeEl) pairCodeEl.textContent = session.code;

    if (qrContainer && window.QuietGramQR && typeof window.QuietGramQR.toSVG === 'function') {
      qrContainer.innerHTML = window.QuietGramQR.toSVG(qrUrl, {
        margin: 3,
        fg: '#0A140E',
        bg: '#F2F0EA',
      });
    } else if (qrContainer) {
      qrContainer.textContent = 'QR encoder unavailable.';
    }

    gateShell.hidden = false;
    viewGate.hidden = true;
    viewSession.hidden = false;
    viewLinked.hidden = true;

    remaining = SESSION_SECONDS;
    renderTimer();
    countdownTimer = setInterval(function () {
      remaining -= 1;
      if (remaining <= 0) {
        showGate('That pairing barcode expired after 2 minutes for security. Click "Yes, generate barcode" when you are ready for a fresh one.');
      } else {
        renderTimer();
      }
    }, 1000);
  }

  function parsePairFragment(hashStr) {
    if (!hashStr || hashStr.indexOf('#pair=1') !== 0) return null;
    var params = new URLSearchParams(hashStr.slice(1));
    var code = params.get('code') || '';
    var key = params.get('key') || '';
    var t = Number(params.get('t') || '0');
    if (!/^QG-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(code)) return { error: 'invalid' };
    if (!/^[a-f0-9]{64}$/i.test(key)) return { error: 'invalid' };
    var age = Math.floor(Date.now() / 1000) - t;
    if (!Number.isFinite(t) || age > MAX_AGE_SECONDS || age < -60) {
      return { error: 'expired' };
    }
    return { code: code, key: key, t: t };
  }

  /* ---------------- App-Matched Companion Workspace ---------------- */
  var workspace = {
    habits: [
      { id: 'h1', name: 'Morning Run', type: 'habit', time: '06:30 AM', state: 'done' },
      { id: 'h2', name: 'Deep Study', type: 'habit', time: '09:00 AM', state: 'done' },
      { id: 'h3', name: 'Hydrate 2L', type: 'habit', time: 'All day', state: 'empty' },
      { id: 't1', name: 'Pick up groceries', type: 'task', time: '05:15 PM', state: 'empty' },
      { id: 'h4', name: 'Evening Stretch', type: 'habit', time: '08:30 PM', state: 'skip' },
    ],
    notes: [
      { title: 'Weekend Reset', body: 'Clean desk, review monthly tracker, prepare Monday plan.', tag: 'Pinned · Home', pinned: true, locked: false },
      { title: 'Reading Notes', body: 'Consistency beats intensity. Never skip two days in a row.', tag: 'Work', pinned: false, locked: false },
      { title: 'Private Journal', body: 'Preview hidden — unlock inside the native Quiet Gram app with your PIN.', tag: 'Locked · Encrypted', pinned: false, locked: true },
    ],
  };

  function calcStats() {
    var done = 0;
    var denom = 0;
    workspace.habits.forEach(function (h) {
      if (h.state === 'done') {
        done += 1;
        denom += 1;
      } else if (h.state === 'cross' || h.state === 'empty') {
        denom += 1;
      }
    });
    var pct = denom === 0 ? 0 : Math.round((done / denom) * 100);
    return { done: done, denom: denom, pct: pct };
  }

  function renderDayStrip() {
    var strip = document.getElementById('mo-su-strip');
    if (!strip) return;
    strip.textContent = '';
    var now = new Date();
    var jsDay = now.getDay(); // 0=Sun..6=Sat
    var mondayOffset = jsDay === 0 ? -6 : 1 - jsDay;
    for (var i = 0; i < 7; i++) {
      var d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + mondayOffset + i);
      var chip = document.createElement('div');
      chip.className = 'day-chip' + (d.toDateString() === now.toDateString() ? ' today' : '');
      chip.appendChild(document.createTextNode(DAY_CODES[i]));
      var num = document.createElement('strong');
      num.textContent = String(d.getDate());
      chip.appendChild(num);
      strip.appendChild(chip);
    }
  }

  function renderWorkspace() {
    var stats = calcStats();
    var todayScore = document.getElementById('linked-today-score');
    if (todayScore) todayScore.textContent = 'Score: ' + stats.pct + '%';

    // To-Do list
    var todoList = document.getElementById('linked-todo-list');
    if (todoList) {
      todoList.textContent = '';
      workspace.habits.forEach(function (item) {
        var row = document.createElement('div');
        row.className = 'app-todo-item';

        var meta = document.createElement('div');
        meta.className = 'app-todo-meta';
        var h4 = document.createElement('h4');
        h4.textContent = item.name;
        var span = document.createElement('span');
        span.textContent = item.time + ' · ' + (item.type === 'task' ? 'Task' : 'Habit') + ' · ' + CYCLE_LABELS[item.state];
        meta.appendChild(h4);
        meta.appendChild(span);

        var btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'app-mark-btn';
        btn.setAttribute('data-state', item.state);
        btn.setAttribute('aria-label', 'Cycle status for ' + item.name);
        btn.textContent = CYCLE_GLYPHS[item.state];
        btn.addEventListener('click', function () {
          var nextIdx = (CYCLE_STATES.indexOf(item.state) + 1) % CYCLE_STATES.length;
          item.state = CYCLE_STATES[nextIdx];
          renderWorkspace();
        });

        row.appendChild(meta);
        row.appendChild(btn);
        todoList.appendChild(row);
      });
    }

    // Monthly Tracker mirror (habits only, matches app rule)
    var tBody = document.getElementById('linked-tracker-body');
    if (tBody) {
      tBody.textContent = '';
      var now = new Date();
      var todayCol = now.getDay() === 0 ? 6 : now.getDay() - 1;
      workspace.habits.filter(function (h) { return h.type !== 'task'; }).forEach(function (habit, idx) {
        var tr = document.createElement('tr');
        var tdName = document.createElement('td');
        tdName.textContent = habit.name;
        tr.appendChild(tdName);

        var rowDone = 0;
        var rowDenom = 0;
        for (var c = 0; c < 7; c++) {
          var td = document.createElement('td');
          var st = c === todayCol ? habit.state : (c < todayCol ? ((c + idx) % 4 === 2 ? 'skip' : 'done') : 'empty');
          if (st === 'done') { rowDone += 1; rowDenom += 1; }
          else if (st === 'cross' || (c <= todayCol && st === 'empty')) { rowDenom += 1; }
          var box = document.createElement('span');
          box.className = 'tcell-mark' + (st !== 'empty' ? ' ' + st : '');
          box.textContent = st === 'empty' ? '' : CYCLE_GLYPHS[st];
          td.appendChild(box);
          tr.appendChild(td);
        }
        var tdRes = document.createElement('td');
        tdRes.textContent = (rowDenom === 0 ? 0 : Math.round((rowDone / rowDenom) * 100)) + '%';
        tr.appendChild(tdRes);
        tBody.appendChild(tr);
      });
    }

    // Notes
    var notesGrid = document.getElementById('linked-notes-grid');
    if (notesGrid) {
      notesGrid.textContent = '';
      workspace.notes.forEach(function (note) {
        var card = document.createElement('article');
        card.className = 'app-note-card' + (note.pinned ? ' pinned' : '');
        var h4 = document.createElement('h4');
        h4.textContent = note.title;
        var p = document.createElement('p');
        p.textContent = note.body;
        var tag = document.createElement('span');
        tag.className = 'app-note-tag';
        tag.textContent = note.tag;
        card.appendChild(h4);
        card.appendChild(p);
        card.appendChild(tag);
        notesGrid.appendChild(card);
      });
    }

    // Progress
    var progPct = document.getElementById('prog-pct');
    var progDone = document.getElementById('prog-done');
    var progFill = document.getElementById('prog-bar-fill');
    if (progPct) progPct.textContent = stats.pct + '%';
    if (progDone) progDone.textContent = String(stats.done);
    if (progFill) progFill.style.width = stats.pct + '%';
  }

  function enterLinkedView(session, fromScan) {
    stopCountdown();
    activeSession = session;
    gateShell.hidden = true;
    viewLinked.hidden = false;

    if (linkedSyncLabel) {
      linkedSyncLabel.textContent = 'Sync ON · ' + session.code;
    }

    var nativeUri = buildNativeUri(session);
    if (btnOpenNativeApp) {
      btnOpenNativeApp.href = nativeUri;
    }

    renderDayStrip();
    renderWorkspace();

    if (fromScan) {
      showToast('Connected · Sync ON');
    }
  }

  /* ---------------- Companion Bottom Dock ---------------- */
  var dockButtons = document.querySelectorAll('[data-app-tab]');
  var appPanes = document.querySelectorAll('[data-app-pane]');
  dockButtons.forEach(function (btn) {
    btn.addEventListener('click', function () {
      var target = btn.getAttribute('data-app-tab');
      dockButtons.forEach(function (b) { b.classList.toggle('active', b === btn); });
      appPanes.forEach(function (p) { p.classList.toggle('active', p.getAttribute('data-app-pane') === target); });
    });
  });

  /* ---------------- Companion Pomodoro Timer ---------------- */
  var pomoLeft = 25 * 60;
  var pomoInterval = null;
  var pomoMm = document.getElementById('pomo-mm');
  var pomoSs = document.getElementById('pomo-ss');
  var pomoToggle = document.getElementById('pomo-toggle');
  var pomoReset = document.getElementById('pomo-reset');

  function renderPomo() {
    var m = Math.floor(pomoLeft / 60);
    var s = pomoLeft % 60;
    if (pomoMm) pomoMm.textContent = String(m).padStart(2, '0');
    if (pomoSs) pomoSs.textContent = String(s).padStart(2, '0');
  }

  if (pomoToggle) {
    pomoToggle.addEventListener('click', function () {
      if (pomoInterval) {
        clearInterval(pomoInterval);
        pomoInterval = null;
        pomoToggle.textContent = 'Start';
      } else {
        pomoToggle.textContent = 'Pause';
        pomoInterval = setInterval(function () {
          pomoLeft -= 1;
          if (pomoLeft <= 0) {
            pomoLeft = 0;
            clearInterval(pomoInterval);
            pomoInterval = null;
            pomoToggle.textContent = 'Start';
            showToast('Focus session complete');
          }
          renderPomo();
        }, 1000);
      }
    });
  }

  if (pomoReset) {
    pomoReset.addEventListener('click', function () {
      if (pomoInterval) {
        clearInterval(pomoInterval);
        pomoInterval = null;
      }
      pomoLeft = 25 * 60;
      if (pomoToggle) pomoToggle.textContent = 'Start';
      renderPomo();
    });
  }

  /* ---------------- Load Local JSON Export ---------------- */
  var compFile = document.getElementById('companion-file');
  if (compFile) {
    compFile.addEventListener('change', function () {
      var file = compFile.files && compFile.files[0];
      if (!file) return;
      var reader = new FileReader();
      reader.onload = function () {
        try {
          var parsed = JSON.parse(String(reader.result));
          if (parsed.format && parsed.ciphertext) {
            showToast('Encrypted .grove unlocks in native app');
            return;
          }
          var tables = parsed.tables || parsed;
          if (Array.isArray(tables.habits) && tables.habits.length) {
            workspace.habits = tables.habits.slice(0, 12).map(function (h, i) {
              var time = h.type === 'task' ? 'Task' : 'Habit';
              if (h.scheduled_hour != null && h.scheduled_minute != null) {
                var hr = h.scheduled_hour;
                var mn = String(h.scheduled_minute).padStart(2, '0');
                var ap = hr < 12 ? 'AM' : 'PM';
                var h12 = hr % 12 === 0 ? 12 : hr % 12;
                time = h12 + ':' + mn + ' ' + ap;
              }
              return { id: 'imp-' + i, name: h.name || 'Untitled', type: h.type || 'habit', time: time, state: 'empty' };
            });
          }
          if (Array.isArray(tables.notes)) {
            workspace.notes = tables.notes
              .filter(function (n) { return !n.is_hidden && !n.is_trashed; })
              .slice(0, 8)
              .map(function (n) {
                return {
                  title: n.is_locked ? 'Locked note' : (n.title || 'Untitled note'),
                  body: n.is_locked ? 'Preview hidden — unlock inside the native Quiet Gram app.' : 'Loaded locally in your browser.',
                  tag: n.is_locked ? 'Locked · Encrypted' : (n.is_pinned ? 'Pinned' : 'Note'),
                  pinned: Boolean(n.is_pinned),
                  locked: Boolean(n.is_locked),
                };
              });
          }
          renderWorkspace();
          showToast('Loaded ' + file.name + ' locally');
        } catch (_) {
          showToast('Choose a plain .json export');
        }
      };
      reader.readAsText(file);
    });
  }

  /* ---------------- Wire Controls ---------------- */
  document.getElementById('btn-confirm-generate').addEventListener('click', startSession);
  document.getElementById('btn-regenerate-qr').addEventListener('click', function () {
    startSession();
    showToast('New barcode generated');
  });
  document.getElementById('btn-revoke-qr').addEventListener('click', function () {
    clearUrlHash();
    showGate('Barcode revoked. Generate a new one whenever you are ready.');
  });
  document.getElementById('btn-copy-code').addEventListener('click', function () {
    if (activeSession) copyText(activeSession.code, 'Pairing code');
  });
  document.getElementById('btn-preview-linked').addEventListener('click', function () {
    if (activeSession) enterLinkedView(activeSession, true);
  });
  document.getElementById('btn-unlink').addEventListener('click', function () {
    clearUrlHash();
    showGate('Device unlinked and local session key cleared.');
  });

  // Optional direct local Wi-Fi IP launcher
  var lanInput = document.getElementById('lan-url');
  var lanStatus = document.getElementById('lan-status');
  document.getElementById('btn-open-lan').addEventListener('click', function () {
    var raw = lanInput.value.trim();
    lanStatus.hidden = false;
    if (!raw) {
      lanStatus.textContent = 'Enter the http://192.168.x.x:PORT address shown inside your phone app.';
      return;
    }
    var normalized = /^https?:\/\//i.test(raw) ? raw : 'http://' + raw;
    try {
      var parsed = new URL(normalized);
      if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
        throw new Error('Bad protocol');
      }
      lanStatus.textContent = 'Opening ' + parsed.origin + ' in a new tab…';
      window.open(parsed.toString(), '_blank', 'noopener,noreferrer');
    } catch (_) {
      lanStatus.textContent = 'Enter a valid local address (example: http://192.168.1.24:48210).';
    }
  });

  /* ---------------- Initial Route ---------------- */
  var scanned = parsePairFragment(window.location.hash);
  if (scanned && scanned.code) {
    enterLinkedView(scanned, true);
  } else if (scanned && scanned.error === 'expired') {
    clearUrlHash();
    showGate('This scanned pairing link expired (older than 3 minutes). Please generate a fresh barcode on your other device.');
  } else if (scanned && scanned.error === 'invalid') {
    clearUrlHash();
    showGate('This pairing link could not be verified. Confirm below to generate a valid barcode.');
  } else {
    showGate('');
  }
})();
