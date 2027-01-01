/* Quiet Gram Website — QR pairing, motion choreography, mobile drawer, interactive status & lightbox. */
(function () {
  'use strict';

  var prefersReduced = window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ---------------- Toast ---------------- */
  var toastEl = document.getElementById('toast');
  var toastTimer = null;
  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () {
      toastEl.classList.remove('show');
    }, 2200);
  }

  /* ---------------- Copy Helper ---------------- */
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

  /* ---------------- Floating Header Compact on Scroll ---------------- */
  var header = document.getElementById('site-header');
  var ticking = false;
  function onScroll() {
    if (ticking) return;
    ticking = true;
    window.requestAnimationFrame(function () {
      if (header) {
        header.classList.toggle('is-scrolled', window.scrollY > 36);
      }
      ticking = false;
    });
  }
  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  /* ---------------- Shared Scroll Lock ---------------- */
  var drawer = document.getElementById('mobile-drawer');
  var menuToggle = document.getElementById('menu-toggle');
  var menuClose = document.getElementById('menu-close');
  var lightbox = document.getElementById('lightbox');
  var installModal = document.getElementById('install-modal');
  var legalModal = document.getElementById('legal-modal');

  function syncScrollLock() {
    var locked = Boolean(
      (drawer && drawer.classList.contains('open')) ||
      (lightbox && lightbox.classList.contains('open')) ||
      (installModal && installModal.classList.contains('open')) ||
      (legalModal && legalModal.classList.contains('open'))
    );
    document.body.style.overflow = locked ? 'hidden' : '';
  }

  /* ---------------- Mobile Drawer ---------------- */
  function setDrawer(open) {
    if (!drawer || !menuToggle) return;
    drawer.classList.toggle('open', open);
    menuToggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    syncScrollLock();
  }

  if (menuToggle) menuToggle.addEventListener('click', function () { setDrawer(true); });
  if (menuClose) menuClose.addEventListener('click', function () { setDrawer(false); });
  if (drawer) {
    drawer.querySelectorAll('a').forEach(function (a) {
      a.addEventListener('click', function () { setDrawer(false); });
    });
  }

  /* ---------------- Lightweight Scroll Reveals (trigger once) ---------------- */
  var reveals = document.querySelectorAll('.reveal');
  if (prefersReduced || !('IntersectionObserver' in window)) {
    reveals.forEach(function (el) { el.classList.add('is-visible'); });
  } else {
    var io = new IntersectionObserver(function (entries, observer) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    reveals.forEach(function (el) { io.observe(el); });
  }

  /* ---------------- Active Mobile Bottom Dock Highlight ---------------- */
  var dockLinks = document.querySelectorAll('.mobile-dock a');
  if ('IntersectionObserver' in window && dockLinks.length) {
    var sectionMap = {};
    dockLinks.forEach(function (a) {
      var id = a.getAttribute('href').slice(1);
      var sec = document.getElementById(id);
      if (sec) sectionMap[id] = a;
    });
    var dockIO = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting && sectionMap[entry.target.id]) {
          dockLinks.forEach(function (l) { l.classList.remove('active'); });
          sectionMap[entry.target.id].classList.add('active');
        }
      });
    }, { rootMargin: '-40% 0px -45% 0px', threshold: 0 });
    Object.keys(sectionMap).forEach(function (id) {
      dockIO.observe(document.getElementById(id));
    });
  }

  /* ---------------- Live QR Pairing Generator ---------------- */
  var SESSION_SECONDS = 120;
  var ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  var remaining = SESSION_SECONDS;
  var currentCode = '';
  var currentUri = '';

  var qrContainer = document.getElementById('qr-container');
  var qrTimerEl = document.getElementById('qr-timer');
  var pairCodeEl = document.getElementById('pair-code');
  var pairUriShortEl = document.getElementById('pair-uri-short');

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

  function renderTimer() {
    if (!qrTimerEl) return;
    var m = Math.floor(remaining / 60);
    var s = remaining % 60;
    qrTimerEl.textContent = m + ':' + String(s).padStart(2, '0');
  }

  function generatePairingQR() {
    var key = randomHex(16);
    currentCode = randomCode();
    var ts = Math.floor(Date.now() / 1000);
    currentUri = 'quietgram://pair?v=1&code=' + currentCode + '&key=' + key + '&t=' + ts;

    if (pairCodeEl) pairCodeEl.textContent = currentCode;
    if (pairUriShortEl) pairUriShortEl.textContent = 'quietgram://pair?code=' + currentCode;

    if (qrContainer && window.QuietGramQR && typeof window.QuietGramQR.toSVG === 'function') {
      qrContainer.innerHTML = window.QuietGramQR.toSVG(currentUri, {
        margin: 3,
        fg: '#0A140E',
        bg: '#F2F0EA',
      });
    } else if (qrContainer) {
      qrContainer.textContent = 'QR encoder unavailable.';
    }

    remaining = SESSION_SECONDS;
    renderTimer();
  }

  generatePairingQR();
  setInterval(function () {
    remaining -= 1;
    if (remaining <= 0) generatePairingQR();
    else renderTimer();
  }, 1000);

  document.getElementById('btn-refresh-qr').addEventListener('click', function () {
    generatePairingQR();
    showToast('New pairing QR generated');
  });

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

  /* ---------------- Link Card Tabs ---------------- */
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

  /* ---------------- Connect IP Launcher ---------------- */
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
      lanStatus.textContent = 'Enter a valid local address (example: http://192.168.1.24:48210).';
    }
  });

  /* ---------------- Local Browser Preview (Zero Upload) ---------------- */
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
    companionPanel.scrollIntoView({ behavior: prefersReduced ? 'auto' : 'smooth', block: 'nearest' });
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
            'Encrypted .grove backup detected. Unlock it in the Quiet Gram app with your PIN — previews stay encrypted here.';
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

  /* ---------------- Interactive Status Practice Orb ---------------- */
  var statusOrb = document.getElementById('status-orb');
  var statusOrbLabel = document.getElementById('status-orb-label');
  var cycleStates = [
    { id: 'empty', glyph: '\u25CB', label: 'Unmarked' },
    { id: 'done', glyph: '\u2713', label: 'Done — Green tick' },
    { id: 'cross', glyph: '\u00D7', label: 'Not done — Red cross' },
    { id: 'skip', glyph: '\u2212', label: 'Skip today — Yellow dash' },
    { id: 'postpone', glyph: '\u2022', label: 'Repeat next day — Blue dot' },
  ];
  var cycleIdx = 0;
  if (statusOrb && statusOrbLabel) {
    statusOrb.addEventListener('click', function () {
      cycleIdx = (cycleIdx + 1) % cycleStates.length;
      var st = cycleStates[cycleIdx];
      statusOrb.setAttribute('data-state', st.id);
      statusOrb.textContent = st.glyph;
      statusOrbLabel.textContent = st.label;
    });
  }

  /* ---------------- Modal Helpers ---------------- */
  var lastFocusedEl = null;
  var modalHideTimers = {};

  function openModal(modal, focusTarget) {
    if (!modal) return;
    if (modalHideTimers[modal.id]) {
      clearTimeout(modalHideTimers[modal.id]);
      delete modalHideTimers[modal.id];
    }
    lastFocusedEl = document.activeElement;
    modal.hidden = false;
    syncScrollLock();
    // Next frame so opacity/transform transitions run reliably without glitching.
    window.requestAnimationFrame(function () {
      window.requestAnimationFrame(function () {
        modal.classList.add('open');
        if (focusTarget && typeof focusTarget.focus === 'function') {
          focusTarget.focus({ preventScroll: true });
        }
      });
    });
  }

  function closeModal(modal) {
    if (!modal || modal.hidden) return;
    modal.classList.remove('open');
    var delay = prefersReduced ? 0 : 210;
    modalHideTimers[modal.id] = setTimeout(function () {
      if (!modal.classList.contains('open')) {
        modal.hidden = true;
        syncScrollLock();
        if (lastFocusedEl && typeof lastFocusedEl.focus === 'function') {
          lastFocusedEl.focus({ preventScroll: true });
          lastFocusedEl = null;
        }
      }
      delete modalHideTimers[modal.id];
    }, delay);
    if (delay === 0) {
      syncScrollLock();
    }
  }

  /* ---------------- Platform Install Guide Modal ---------------- */
  var WINDOWS_PS_CMD =
    '$z = Get-Item "$HOME\\Downloads\\QuietGram-windows-x64*.zip" | Sort-Object LastWriteTime -Descending | Select-Object -First 1; ' +
    'Unblock-File $z; Remove-Item "$env:LOCALAPPDATA\\QuietGram" -Recurse -Force -ErrorAction SilentlyContinue; ' +
    'Expand-Archive $z "$env:LOCALAPPDATA\\QuietGram" -Force; ' +
    '$exe = Get-ChildItem "$env:LOCALAPPDATA\\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; ' +
    'Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName';

  var INSTALL_GUIDES = {
    android: {
      badge: 'Android · APK · 63.9 MiB',
      title: 'How to install on Android',
      lead: 'Download the APK directly from our GitHub release and sideload it in under a minute.',
      url: 'https://github.com/Zolcai/QuiteGram/releases/download/v1.0.0/QuietGram-release.apk',
      dlLabel: 'Download APK',
      sha: '4dac8d4dbdd5b83525f849eccbef8283118a16bc0e8aa15dc4ad56fd7ab08237',
      steps: [
        ['Download the APK file.', ' Tap "Download APK" and wait for QuietGram-release.apk to finish downloading.'],
        ['Open the downloaded file', ' from your browser Downloads bar or your phone’s Files app.'],
        ['Allow unknown apps if prompted:', ' tap Settings, enable "Allow from this source" for your browser or Files app, then go back.'],
        ['Tap Install', ' and wait a few seconds. When finished, open Quiet Gram from your home screen.'],
      ],
      tip: 'Play Protect note: Because Quiet Gram is distributed directly instead of the Play Store, Android may ask "Install anyway" (under More details). Verify the SHA-256 checksum below if you want extra confirmation.',
    },
    windows: {
      badge: 'Windows x64 · ZIP (not APK) · 16.3 MiB',
      title: 'How to install on Windows',
      lead: 'Windows uses a portable .zip folder — not an APK. Never run QuietGram.exe from inside the unextracted ZIP, or Windows will report missing DLL files.',
      url: 'https://github.com/Zolcai/QuiteGram/releases/download/v1.0.0/QuietGram-windows-x64.zip',
      dlLabel: 'Download ZIP',
      sha: '0349fe14e95314ba9588eb3e2590793f3eabafda05869b151675a0271aa630f7',
      cmdLabel: 'One-line PowerShell install & launch',
      cmd: WINDOWS_PS_CMD,
      steps: [
        ['Download QuietGram-windows-x64.zip.', ' Save it to your Downloads folder.'],
        ['Unblock & extract the entire folder:', ' right-click the ZIP, choose Properties, check "Unblock" (if shown) and click OK. Then right-click the ZIP and choose "Extract All…".'],
        ['Or use the PowerShell command below:', ' open PowerShell, paste the command, and press Enter — it unblocks, extracts to %LOCALAPPDATA%\\QuietGram, and launches Quiet Gram automatically.'],
        ['Run QuietGram.exe from the extracted folder', ' (keep all DLL files and the data folder next to it).'],
      ],
      tip: 'SmartScreen note: If Windows Defender SmartScreen shows "Windows protected your PC" for an unsigned open release, click "More info" → "Run anyway". Visual C++ runtime DLLs are already bundled inside.',
    },
    macos: {
      badge: 'macOS · ZIP · 25.9 MiB',
      title: 'How to install on macOS',
      lead: 'Unzip the macOS release archive, move the app bundle to Applications, and approve it once in Gatekeeper.',
      url: 'https://github.com/Zolcai/QuiteGram/releases/download/v1.0.0/QuietGram-macos.zip',
      dlLabel: 'Download ZIP',
      sha: '5c1ad713b91247820dd79011c60a0b9caf012a702a888fc52557bf286e5a0c0f',
      cmdLabel: 'Optional Terminal fix (if macOS says damaged)',
      cmd: 'xattr -dr com.apple.quarantine "/Applications/Quiet Gram.app"',
      steps: [
        ['Download QuietGram-macos.zip', ' and double-click it in Finder to unzip Quiet Gram.app.'],
        ['Drag Quiet Gram.app', ' into your Applications folder so it stays easy to find.'],
        ['Open it the first time:', ' Control-click (right-click) Quiet Gram.app → Open → Open. On macOS Sequoia, go to System Settings → Privacy & Security and click "Open Anyway".'],
        ['Launch normally', ' from Spotlight or Launchpad after the first approval.'],
      ],
      tip: 'Why this prompt appears: This build is not notarized with a paid Apple Developer certificate. You can verify the file integrity using the SHA-256 checksum below.',
    },
    ios: {
      badge: 'iOS · Unsigned IPA · 13.3 MiB',
      title: 'How to install on iOS',
      lead: 'iPhones and iPads require apps to be signed with an Apple ID before opening. Use a trusted sideloading tool or Xcode.',
      url: 'https://github.com/Zolcai/QuiteGram/releases/download/v1.0.0/QuietGram-ios-unsigned.ipa',
      dlLabel: 'Download IPA',
      sha: '3349605492ae1d706977db71516dbe7bc3ef27289a37874335a873e1b31d3b0d',
      steps: [
        ['Download QuietGram-ios-unsigned.ipa', ' to a Mac or Windows PC (or directly to Files on your iPhone).'],
        ['Install via AltStore or Sideloadly:', ' connect your iPhone, sign in with your own Apple ID inside the tool, and select the downloaded IPA to sign and install it.'],
        ['Or re-sign in Xcode (Mac):', ' open the source project, select your Personal Team under Signing & Capabilities, and run on your device.'],
        ['Trust your developer certificate:', ' on your iPhone go to Settings → General → VPN & Device Management, trust your Apple ID profile, and enable Developer Mode if iOS asks.'],
      ],
      tip: 'Free Apple IDs expire sideloaded apps after 7 days; AltStore/Sideloadly can refresh the signature automatically over Wi-Fi without losing your offline data.',
    },
  };

  var instBadge = document.getElementById('install-modal-badge');
  var instTitle = document.getElementById('install-modal-title');
  var instLead = document.getElementById('install-modal-lead');
  var instSteps = document.getElementById('install-modal-steps');
  var instCmdBox = document.getElementById('install-modal-cmd-box');
  var instCmdLabel = document.getElementById('install-modal-cmd-label');
  var instCmd = document.getElementById('install-modal-cmd');
  var instTip = document.getElementById('install-modal-tip');
  var instSha = document.getElementById('install-modal-sha');
  var instDl = document.getElementById('install-modal-dl');
  var instCloseBtn = document.getElementById('install-modal-close');
  var currentInstCmd = '';
  var currentInstSha = '';

  function openInstallGuide(platform) {
    var guide = INSTALL_GUIDES[platform];
    if (!guide || !installModal) return;

    instBadge.textContent = guide.badge;
    instTitle.textContent = guide.title;
    instLead.textContent = guide.lead;

    instSteps.textContent = '';
    guide.steps.forEach(function (parts) {
      var li = document.createElement('li');
      var wrap = document.createElement('div');
      var strong = document.createElement('strong');
      strong.textContent = parts[0];
      wrap.appendChild(strong);
      wrap.appendChild(document.createTextNode(parts[1]));
      li.appendChild(wrap);
      instSteps.appendChild(li);
    });

    if (guide.cmd) {
      currentInstCmd = guide.cmd;
      instCmdLabel.textContent = guide.cmdLabel || 'Command';
      instCmd.textContent = guide.cmd;
      instCmdBox.hidden = false;
    } else {
      currentInstCmd = '';
      instCmdBox.hidden = true;
    }

    instTip.textContent = guide.tip;
    currentInstSha = guide.sha;
    instSha.textContent = guide.sha;
    instDl.href = guide.url;
    instDl.textContent = guide.dlLabel;

    openModal(installModal, instCloseBtn);
  }

  document.querySelectorAll('[data-install]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      openInstallGuide(btn.getAttribute('data-install'));
    });
  });

  if (instCloseBtn) instCloseBtn.addEventListener('click', function () { closeModal(installModal); });
  var instDoneBtn = document.getElementById('install-modal-done');
  if (instDoneBtn) instDoneBtn.addEventListener('click', function () { closeModal(installModal); });
  var instCmdCopy = document.getElementById('install-modal-cmd-copy');
  if (instCmdCopy) {
    instCmdCopy.addEventListener('click', function () {
      if (currentInstCmd) copyText(currentInstCmd, 'Command');
    });
  }
  var instShaCopy = document.getElementById('install-modal-sha-copy');
  if (instShaCopy) {
    instShaCopy.addEventListener('click', function () {
      if (currentInstSha) copyText(currentInstSha, 'SHA-256');
    });
  }
  if (installModal) {
    installModal.addEventListener('click', function (e) {
      if (e.target === installModal) closeModal(installModal);
    });
  }

  /* ---------------- Legal / Transparency Modal ---------------- */
  var LEGAL_DOCS = {
    privacy: {
      badge: 'Privacy Policy · Effective 2027',
      title: 'Privacy Policy',
      sections: [
        ['No Personal Data Collected', 'Quiet Gram is a fully offline productivity app. We do not collect, transmit, sell, or store any of your habits, tasks, notes, focus sessions, PINs, or device identifiers on external servers.'],
        ['On-Device Encryption', 'Your locked and hidden notes are encrypted on your own device using AES-256-GCM with a key derived from your PIN via salted PBKDF2-HMAC-SHA256. Because we never hold your PIN or data, a forgotten PIN cannot be recovered by us.'],
        ['Website Cookies & Analytics', 'This website sets zero cookies, runs zero analytics or tracking scripts, shows zero ads, and uses zero AI services. QR pairing codes are generated locally in your browser with no network requests.'],
        ['Third-Party Infrastructure', 'Static pages and release files are currently served over HTTPS by GitHub (Microsoft). Web typography (Cormorant Garamond and Plus Jakarta Sans) is loaded from Google Fonts. Standard server access logs on those hosts are governed by their respective privacy policies.'],
      ],
    },
    terms: {
      badge: 'Terms & Copyright · Original Work',
      title: 'Terms & Copyright',
      sections: [
        ['Copyright Notice', '© 2026–2027 Quiet Gram. The Quiet Gram name, original source code, app design, logo, Phoenix mascot artwork, screenshots, and written website copy are original works protected under copyright law.'],
        ['Permitted Use', 'You may download and use Quiet Gram for free on your personal devices. Please do not republish copies of this website, remove attribution, or distribute modified installers under the Quiet Gram name without permission.'],
        ['Third-Party Open Assets', 'Typography uses Cormorant Garamond and Plus Jakarta Sans under the SIL Open Font License (OFL). In-app iconography uses Material Design Icons under their open-source license. Botanical backgrounds are served locally with optimized WebP/JPEG delivery.'],
        ['No Warranty', 'Quiet Gram is provided "as is" without warranties of any kind. Please export encrypted .grove backups periodically to protect important notes and habit history.'],
      ],
    },
  };

  var legalBadge = document.getElementById('legal-modal-badge');
  var legalTitle = document.getElementById('legal-modal-title');
  var legalBody = document.getElementById('legal-modal-body');
  var legalCloseBtn = document.getElementById('legal-modal-close');

  function openLegal(key) {
    var doc = LEGAL_DOCS[key];
    if (!doc || !legalModal) return;
    legalBadge.textContent = doc.badge;
    legalTitle.textContent = doc.title;
    legalBody.textContent = '';
    doc.sections.forEach(function (pair) {
      var h4 = document.createElement('h4');
      h4.textContent = pair[0];
      var p = document.createElement('p');
      p.textContent = pair[1];
      legalBody.appendChild(h4);
      legalBody.appendChild(p);
    });
    openModal(legalModal, legalCloseBtn);
  }

  document.querySelectorAll('[data-legal]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      openLegal(btn.getAttribute('data-legal'));
    });
  });

  if (legalCloseBtn) legalCloseBtn.addEventListener('click', function () { closeModal(legalModal); });
  var legalDoneBtn = document.getElementById('legal-modal-done');
  if (legalDoneBtn) legalDoneBtn.addEventListener('click', function () { closeModal(legalModal); });
  if (legalModal) {
    legalModal.addEventListener('click', function (e) {
      if (e.target === legalModal) closeModal(legalModal);
    });
  }

  /* ---------------- Screenshot Lightbox ---------------- */
  var lbImg = document.getElementById('lightbox-img');
  var lbCaption = document.getElementById('lightbox-caption');

  function openLightbox(src, alt, caption) {
    lbImg.src = src;
    lbImg.alt = alt;
    lbCaption.textContent = caption || alt;
    lightbox.classList.add('open');
    syncScrollLock();
  }

  function closeLightbox() {
    lightbox.classList.remove('open');
    syncScrollLock();
    setTimeout(function () {
      if (!lightbox.classList.contains('open')) lbImg.src = '';
    }, 220);
  }

  document.querySelectorAll('.shot-tile, .tracker-showcase').forEach(function (fig) {
    fig.addEventListener('click', function () {
      var img = fig.querySelector('img');
      if (img) openLightbox(img.src, img.alt, fig.getAttribute('data-caption'));
    });
  });

  document.getElementById('lightbox-close').addEventListener('click', closeLightbox);
  lightbox.addEventListener('click', function (e) {
    if (e.target === lightbox) closeLightbox();
  });

  /* ---------------- Unified Escape Key Handler ---------------- */
  document.addEventListener('keydown', function (e) {
    if (e.key !== 'Escape') return;
    if (installModal && installModal.classList.contains('open')) {
      closeModal(installModal);
    } else if (legalModal && legalModal.classList.contains('open')) {
      closeModal(legalModal);
    } else if (lightbox && lightbox.classList.contains('open')) {
      closeLightbox();
    } else if (drawer && drawer.classList.contains('open')) {
      setDrawer(false);
    }
  });
})();
