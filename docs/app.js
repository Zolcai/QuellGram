/* Quiet Gram Website interactions: live QR generator, tabs, local preview, lightbox. */
(function () {
  'use strict';

  var SESSION_SECONDS = 120;
  var ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  var remaining = SESSION_SECONDS;
  var currentCode = '';
  var currentUri = '';

  var qrContainer = document.getElementById('qr-container');
  var qrTimerEl = document.getElementById('qr-timer');
  var pairCodeEl = document.getElementById('pair-code');
  var pairUriShortEl = document.getElementById('pair-uri-short');
  var toastEl = document.getElementById('toast');
  var toastTimer = null;

  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () {
      toastEl.classList.remove('show');
    }, 2200);
  }

  function randomHex(byteCount) {
    var bytes = new Uint8Array(byteCount);
    if (window.crypto && window.crypto.getRandomValues) {
      window.crypto.getRandomValues(bytes);
    } else {
      for (var i = 0; i < byteCount; i++) bytes[i] = Math.floor(Math.random() * 256);
    }
    var hex = '';
    for (var j = 0; j < bytes.length; j++) {
      hex += bytes[j].toString(16).padStart(2, '0');
    }
    return hex;
  }

  function randomCode() {
    var raw = new Uint8Array(8);
    if (window.crypto && window.crypto.getRandomValues) {
      window.crypto.getRandomValues(raw);
    } else {
      for (var i = 0; i < 8; i++) raw[i] = Math.floor(Math.random() * 256);
    }
    var a = '';
    var b = '';
    for (var j = 0; j < 4; j++) a += ALPHABET[raw[j] % ALPHABET.length];
    for (var k = 4; k < 8; k++) b += ALPHABET[raw[k] % ALPHABET.length];
    return 'QG-' + a + '-' + b;
  }

  function generatePairingQR() {
    var key = randomHex(16); // 128-bit ephemeral session seed for QR display
    currentCode = randomCode();
    var ts = Math.floor(Date.now() / 1000);
    currentUri = 'quietgram://pair?v=1&code=' + currentCode + '&key=' + key + '&t=' + ts;

    pairCodeEl.textContent = currentCode;
    pairUriShortEl.textContent = 'quietgram://pair?code=' + currentCode;

    if (window.QuietGramQR && typeof window.QuietGramQR.toSVG === 'function') {
      qrContainer.innerHTML = window.QuietGramQR.toSVG(currentUri, {
        margin: 3,
        fg: '#13261B',
        bg: '#F7F1E3',
      });
    } else {
      qrContainer.textContent = 'QR encoder failed to load.';
    }

    remaining = SESSION_SECONDS;
    renderTimer();
  }

  function renderTimer() {
    var m = Math.floor(remaining / 60);
    var s = remaining % 60;
    qrTimerEl.textContent = m + ':' + String(s).padStart(2, '0');
  }

  setInterval(function () {
    remaining -= 1;
    if (remaining <= 0) {
      generatePairingQR();
    } else {
      renderTimer();
    }
  }, 1000);

  generatePairingQR();

  document.getElementById('btn-refresh-qr').addEventListener('click', function () {
    generatePairingQR();
    showToast('New pairing QR generated');
  });

  function copyText(text, label) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(
        function () { showToast(label + ' copied'); },
        function () { fallbackCopy(text, label); }
      );
    } else {
      fallbackCopy(text, label);
    }
  }

  function fallbackCopy(text, label) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    try {
      document.execCommand('copy');
      showToast(label + ' copied');
    } catch (_) {
      showToast('Select and copy manually');
    }
    document.body.removeChild(ta);
  }

  document.getElementById('btn-copy-code').addEventListener('click', function () {
    copyText(currentCode, 'Pairing code');
  });

  document.getElementById('btn-copy-uri').addEventListener('click', function () {
    copyText(currentUri, 'Pairing URI');
  });

  document.getElementById('btn-copy-ps').addEventListener('click', function () {
    copyText(document.getElementById('ps-cmd').textContent.trim(), 'PowerShell command');
  });

  document.querySelectorAll('[data-copy]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      copyText(btn.getAttribute('data-copy'), 'SHA-256');
    });
  });

  // Tabs inside Link-a-Device card
  var tabs = document.querySelectorAll('.link-tab');
  var panes = document.querySelectorAll('.link-pane');
  tabs.forEach(function (tab) {
    tab.addEventListener('click', function () {
      var target = tab.getAttribute('data-tab');
      tabs.forEach(function (t) {
        t.setAttribute('aria-selected', t === tab ? 'true' : 'false');
      });
      panes.forEach(function (p) {
        p.classList.toggle('active', p.getAttribute('data-pane') === target);
      });
    });
  });

  // Connect IP handler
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
        throw new Error('Unsupported protocol');
      }
      lanStatus.textContent = 'Opening ' + parsed.origin + ' in a new tab…';
      window.open(parsed.toString(), '_blank', 'noopener');
    } catch (_) {
      lanStatus.textContent = 'That does not look like a valid local address (example: http://192.168.1.24:48210).';
    }
  });

  // Local Browser Companion Preview (reads plain JSON or shows sample data)
  var backupInput = document.getElementById('backup-file');
  var backupStatus = document.getElementById('backup-status');
  var companionPanel = document.getElementById('companion-panel');
  var companionTitle = document.getElementById('companion-title');
  var companionCols = document.getElementById('companion-cols');

  function makeCol(heading, items) {
    var col = document.createElement('div');
    col.className = 'companion-col';
    var h = document.createElement('h4');
    h.textContent = heading;
    col.appendChild(h);
    var ul = document.createElement('ul');
    ul.className = 'companion-list';
    if (!items.length) {
      var empty = document.createElement('li');
      empty.textContent = 'No items yet';
      ul.appendChild(empty);
    } else {
      items.slice(0, 8).forEach(function (it) {
        var li = document.createElement('li');
        var label = document.createElement('span');
        label.textContent = it.name;
        var meta = document.createElement('span');
        meta.className = 'meta';
        meta.textContent = it.meta;
        li.appendChild(label);
        li.appendChild(meta);
        ul.appendChild(li);
      });
    }
    col.appendChild(ul);
    return col;
  }

  function renderCompanion(title, data) {
    companionTitle.textContent = title;
    companionCols.innerHTML = '';

    var habits = (data.habits || []).map(function (h) {
      var time = '';
      if (h.scheduled_hour != null && h.scheduled_minute != null) {
        var hr = h.scheduled_hour;
        var mn = String(h.scheduled_minute).padStart(2, '0');
        var ap = hr < 12 ? 'AM' : 'PM';
        var h12 = hr % 12 === 0 ? 12 : hr % 12;
        time = h12 + ':' + mn + ' ' + ap;
      }
      return { name: h.name || 'Untitled', meta: time || (h.type === 'task' ? 'Task' : 'Habit') };
    });

    var notes = (data.notes || [])
      .filter(function (n) { return !n.is_hidden && !n.is_trashed; })
      .map(function (n) {
        return {
          name: n.is_locked ? 'Locked note' : (n.title || 'Untitled note'),
          meta: n.is_locked ? 'Encrypted' : (n.is_pinned ? 'Pinned' : 'Note'),
        };
      });

    var sessions = (data.pomodoro_sessions || []).map(function (s) {
      var mins = Math.round((s.duration_seconds || 0) / 60);
      return { name: s.tag_name || 'Focus', meta: mins + 'm' };
    });

    companionCols.appendChild(makeCol('Habits & Tasks (' + habits.length + ')', habits));
    companionCols.appendChild(makeCol('Notes (' + notes.length + ')', notes));
    companionCols.appendChild(makeCol('Focus Sessions (' + sessions.length + ')', sessions));
    companionPanel.classList.add('open');
    companionPanel.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  }

  document.getElementById('btn-close-companion').addEventListener('click', function () {
    companionPanel.classList.remove('open');
  });

  document.getElementById('btn-load-sample').addEventListener('click', function () {
    backupStatus.hidden = false;
    backupStatus.textContent = 'Showing sample workspace locally in your browser.';
    renderCompanion('Sample Quiet Gram Workspace', {
      habits: [
        { name: 'Morning Run', type: 'habit', scheduled_hour: 6, scheduled_minute: 30 },
        { name: 'Deep Study', type: 'habit', scheduled_hour: 9, scheduled_minute: 0 },
        { name: 'Pick up groceries', type: 'task', scheduled_hour: 17, scheduled_minute: 15 },
        { name: 'Evening Stretch', type: 'habit', scheduled_hour: 20, scheduled_minute: 30 },
        { name: 'Hydrate 2L', type: 'habit' },
      ],
      notes: [
        { title: 'Weekend Reset', is_pinned: true },
        { title: 'Reading Notes' },
        { title: 'Private Journal', is_locked: true },
      ],
      pomodoro_sessions: [
        { tag_name: 'Deep Work', duration_seconds: 3000 },
        { tag_name: 'Study', duration_seconds: 1500 },
        { tag_name: 'Reading', duration_seconds: 1500 },
      ],
    });
  });

  backupInput.addEventListener('change', function () {
    var file = backupInput.files && backupInput.files[0];
    if (!file) return;
    backupStatus.hidden = false;
    var reader = new FileReader();
    reader.onload = function () {
      try {
        var parsed = JSON.parse(String(reader.result));
        if (parsed.format && parsed.ciphertext) {
          backupStatus.textContent =
            'Encrypted .grove backup detected. Unlock it in the Quiet Gram app with your PIN — previews stay encrypted here for safety.';
          companionPanel.classList.remove('open');
          return;
        }
        var tables = parsed.tables || parsed;
        renderCompanion('Local Preview: ' + file.name, tables);
        backupStatus.textContent = 'Loaded ' + file.name + ' locally (never uploaded).';
      } catch (_) {
        backupStatus.textContent = 'Could not read that file. Choose an unencrypted JSON export or open encrypted .grove files in the app.';
      }
    };
    reader.readAsText(file);
  });

  // Lightbox for screenshots
  var lightbox = document.getElementById('lightbox');
  var lbImg = document.getElementById('lightbox-img');
  var lbCaption = document.getElementById('lightbox-caption');

  function openLightbox(src, alt, caption) {
    lbImg.src = src;
    lbImg.alt = alt;
    lbCaption.textContent = caption || alt;
    lightbox.classList.add('open');
  }

  function closeLightbox() {
    lightbox.classList.remove('open');
    lbImg.src = '';
  }

  document.querySelectorAll('.shot-card, .shot-wide').forEach(function (fig) {
    fig.addEventListener('click', function () {
      var img = fig.querySelector('img');
      if (img) openLightbox(img.src, img.alt, fig.getAttribute('data-caption'));
    });
  });

  document.getElementById('lightbox-close').addEventListener('click', closeLightbox);
  lightbox.addEventListener('click', function (e) {
    if (e.target === lightbox) closeLightbox();
  });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && lightbox.classList.contains('open')) closeLightbox();
  });
})();
