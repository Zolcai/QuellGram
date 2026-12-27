import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/data/models.dart';
import '../../core/services/notification_service.dart';
import '../../core/state/app_state.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

/// Timestamp-accurate monochrome timer state machine supporting Pomodoro,
/// Stopwatch, Countdown, and Intervals. Persists active endTime so timing stays
/// exact when the app is closed or the phone is locked.
class PomodoroController extends ChangeNotifier {
  PomodoroController({
    required this.appState,
    required this.prefs,
  }) {
    _loadPrefsAndRestore();
  }

  final AppState appState;
  final SharedPreferences prefs;
  final Uuid _uuid = const Uuid();
  Timer? _ticker;

  static const _kFocusSec = 'pomo_focus_sec';
  static const _kShortBreakSec = 'pomo_short_break_sec';
  static const _kLongBreakSec = 'pomo_long_break_sec';
  static const _kCountdownSec = 'pomo_countdown_sec';
  static const _kLoops = 'pomo_loops';
  static const _kSound = 'pomo_sound';
  static const _kVibrate = 'pomo_vibrate';
  static const _kKeepAwake = 'pomo_keep_awake';
  static const _kReminder = 'pomo_reminder';
  static const _kActiveTag = 'pomo_active_tag';
  static const _kRunningEndMs = 'pomo_running_end_ms';
  static const _kRunningStartMs = 'pomo_running_start_ms';
  static const _kRunningMode = 'pomo_running_mode';
  static const _kRunningPhase = 'pomo_running_phase';

  // Defaults per spec: 25 min focus, 5 min short break, 15 min long break.
  int focusSeconds = 25 * 60;
  int shortBreakSeconds = 5 * 60;
  int longBreakSeconds = 15 * 60;
  int countdownSeconds = 10 * 60;
  int totalLoops = 4;
  int currentLoop = 1;

  bool soundEnabled = true;
  bool vibrateEnabled = true;
  bool keepScreenOn = true;
  bool reminderEnabled = true;

  TimerMode mode = TimerMode.pomodoro;
  PomodoroPhase phase = PomodoroPhase.focus;
  String activeTag = 'Focus';
  String? linkedHabitId;

  bool isRunning = false;
  bool justCompleted = false;
  int remainingSeconds = 25 * 60;
  int elapsedSeconds = 0;

  DateTime? _sessionStartedAt;
  DateTime? _targetEndAt;
  Timer? _completeBannerTimer;

  void _loadPrefsAndRestore() {
    focusSeconds = prefs.getInt(_kFocusSec) ?? (25 * 60);
    shortBreakSeconds = prefs.getInt(_kShortBreakSec) ?? (5 * 60);
    longBreakSeconds = prefs.getInt(_kLongBreakSec) ?? (15 * 60);
    countdownSeconds = prefs.getInt(_kCountdownSec) ?? (10 * 60);
    totalLoops = prefs.getInt(_kLoops) ?? 4;
    soundEnabled = prefs.getBool(_kSound) ?? true;
    vibrateEnabled = prefs.getBool(_kVibrate) ?? true;
    keepScreenOn = prefs.getBool(_kKeepAwake) ?? true;
    reminderEnabled = prefs.getBool(_kReminder) ?? true;
    activeTag = prefs.getString(_kActiveTag) ?? 'Focus';
    remainingSeconds = focusSeconds;

    final savedStartMs = prefs.getInt(_kRunningStartMs);
    final savedEndMs = prefs.getInt(_kRunningEndMs);
    final savedModeName = prefs.getString(_kRunningMode);
    final savedPhaseName = prefs.getString(_kRunningPhase);

    if (savedModeName != null) {
      mode = TimerMode.values.firstWhere(
        (m) => m.name == savedModeName,
        orElse: () => TimerMode.pomodoro,
      );
    }
    if (savedPhaseName != null) {
      phase = PomodoroPhase.values.firstWhere(
        (p) => p.name == savedPhaseName,
        orElse: () => PomodoroPhase.focus,
      );
    }

    if (savedStartMs != null) {
      final now = DateTime.now();
      _sessionStartedAt = DateTime.fromMillisecondsSinceEpoch(savedStartMs);
      if (mode == TimerMode.stopwatch) {
        elapsedSeconds = now.difference(_sessionStartedAt!).inSeconds.clamp(0, 864000);
        isRunning = true;
        _startTicker();
      } else if (savedEndMs != null) {
        _targetEndAt = DateTime.fromMillisecondsSinceEpoch(savedEndMs);
        final diff = _targetEndAt!.difference(now).inSeconds;
        if (diff > 0) {
          remainingSeconds = diff;
          isRunning = true;
          _startTicker();
        } else {
          // Completed while app was closed/locked!
          _completeCurrentPhase(fromBackground: true);
        }
      }
    }
  }

  int get currentPhaseDuration {
    if (mode == TimerMode.countdown) return countdownSeconds;
    if (mode == TimerMode.stopwatch) return 0;
    switch (phase) {
      case PomodoroPhase.focus:
        return focusSeconds;
      case PomodoroPhase.shortBreak:
        return shortBreakSeconds;
      case PomodoroPhase.longBreak:
        return longBreakSeconds;
    }
  }

  double get progressFraction {
    if (mode == TimerMode.stopwatch) {
      return (elapsedSeconds % 60) / 60.0;
    }
    final total = currentPhaseDuration;
    if (total <= 0) return 0.0;
    return (1.0 - (remainingSeconds / total)).clamp(0.0, 1.0);
  }

  String get phaseLabel {
    if (mode == TimerMode.stopwatch) return 'Stopwatch';
    if (mode == TimerMode.countdown) return 'Countdown';
    switch (phase) {
      case PomodoroPhase.focus:
        return mode == TimerMode.intervals ? 'Work ($currentLoop/$totalLoops)' : 'Focus';
      case PomodoroPhase.shortBreak:
        return 'Short Break';
      case PomodoroPhase.longBreak:
        return 'Long Break';
    }
  }

  void setMode(TimerMode next) {
    if (mode == next) return;
    reset();
    mode = next;
    phase = PomodoroPhase.focus;
    currentLoop = 1;
    remainingSeconds = currentPhaseDuration;
    elapsedSeconds = 0;
    notifyListeners();
  }

  void setTag(String tag) {
    activeTag = tag;
    prefs.setString(_kActiveTag, tag);
    notifyListeners();
  }

  void setLinkedHabit(String? habitId) {
    linkedHabitId = habitId;
    notifyListeners();
  }

  Future<void> applySettings({
    required int newFocusSeconds,
    required int newShortBreakSeconds,
    required int newLongBreakSeconds,
    required int newCountdownSeconds,
    required int newLoops,
    required String newTag,
    required bool sound,
    required bool vibrate,
    required bool awake,
    required bool reminder,
  }) async {
    focusSeconds = newFocusSeconds.clamp(60, 12 * 3600);
    shortBreakSeconds = newShortBreakSeconds.clamp(30, 3600);
    longBreakSeconds = newLongBreakSeconds.clamp(60, 7200);
    countdownSeconds = newCountdownSeconds.clamp(1, 24 * 3600);
    totalLoops = newLoops.clamp(1, 16);
    activeTag = newTag;
    soundEnabled = sound;
    vibrateEnabled = vibrate;
    keepScreenOn = awake;
    reminderEnabled = reminder;

    await prefs.setInt(_kFocusSec, focusSeconds);
    await prefs.setInt(_kShortBreakSec, shortBreakSeconds);
    await prefs.setInt(_kLongBreakSec, longBreakSeconds);
    await prefs.setInt(_kCountdownSec, countdownSeconds);
    await prefs.setInt(_kLoops, totalLoops);
    await prefs.setString(_kActiveTag, activeTag);
    await prefs.setBool(_kSound, soundEnabled);
    await prefs.setBool(_kVibrate, vibrateEnabled);
    await prefs.setBool(_kKeepAwake, keepScreenOn);
    await prefs.setBool(_kReminder, reminderEnabled);

    if (!isRunning) {
      remainingSeconds = currentPhaseDuration;
    }
    _syncWakelock();
    notifyListeners();
  }

  void toggleStartPause() {
    if (isRunning) {
      pause();
    } else {
      start();
    }
  }

  void start() {
    if (isRunning) return;
    _completeBannerTimer?.cancel();
    justCompleted = false;
    final now = DateTime.now();
    isRunning = true;

    if (mode == TimerMode.stopwatch) {
      _sessionStartedAt = now.subtract(Duration(seconds: elapsedSeconds));
      prefs.setInt(_kRunningStartMs, _sessionStartedAt!.millisecondsSinceEpoch);
      prefs.remove(_kRunningEndMs);
    } else {
      if (remainingSeconds <= 0) {
        remainingSeconds = currentPhaseDuration;
      }
      _sessionStartedAt = now;
      _targetEndAt = now.add(Duration(seconds: remainingSeconds));
      prefs.setInt(_kRunningStartMs, _sessionStartedAt!.millisecondsSinceEpoch);
      prefs.setInt(_kRunningEndMs, _targetEndAt!.millisecondsSinceEpoch);
      if (reminderEnabled) {
        NotificationService.instance.scheduleTimerFinished(
          endTime: _targetEndAt!,
          title: '$phaseLabel complete',
          body: activeTag,
          sound: soundEnabled,
          vibrate: vibrateEnabled,
        );
      }
      NotificationService.instance.showOngoingTimer(
        phaseLabel: phaseLabel,
        tag: activeTag,
        endTime: _targetEndAt,
      );
    }

    if (mode == TimerMode.stopwatch) {
      NotificationService.instance.showOngoingTimer(
        phaseLabel: phaseLabel,
        tag: activeTag,
        endTime: null,
      );
    }

    prefs.setString(_kRunningMode, mode.name);
    prefs.setString(_kRunningPhase, phase.name);
    _syncWakelock();
    _startTicker();
    notifyListeners();
  }

  void pause() {
    if (!isRunning) return;
    _ticker?.cancel();
    isRunning = false;
    _syncAccurateClock();
    _clearPersistedRun();
    NotificationService.instance.cancelTimerAlert();
    _syncWakelock();
    notifyListeners();
  }

  void reset() {
    _ticker?.cancel();
    if (mode == TimerMode.stopwatch && elapsedSeconds >= 5) {
      _saveSessionRecord(elapsedSeconds, _sessionStartedAt ?? DateTime.now());
    }
    isRunning = false;
    elapsedSeconds = 0;
    remainingSeconds = currentPhaseDuration;
    _targetEndAt = null;
    _sessionStartedAt = null;
    _clearPersistedRun();
    NotificationService.instance.cancelTimerAlert();
    _syncWakelock();
    notifyListeners();
  }

  void skip() {
    _ticker?.cancel();
    isRunning = false;
    _clearPersistedRun();
    NotificationService.instance.cancelTimerAlert();
    _advancePhase();
    remainingSeconds = currentPhaseDuration;
    _syncWakelock();
    notifyListeners();
  }

  void syncOnResume() {
    if (!isRunning) return;
    _syncAccurateClock();
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncAccurateClock();
      notifyListeners();
    });
  }

  void _syncAccurateClock() {
    final now = DateTime.now();
    if (mode == TimerMode.stopwatch) {
      if (_sessionStartedAt != null) {
        elapsedSeconds = now.difference(_sessionStartedAt!).inSeconds.clamp(0, 864000);
      }
    } else if (_targetEndAt != null) {
      final diff = _targetEndAt!.difference(now).inSeconds;
      if (diff <= 0) {
        _completeCurrentPhase();
      } else {
        remainingSeconds = diff;
      }
    }
  }

  void _completeCurrentPhase({bool fromBackground = false}) {
    _ticker?.cancel();
    isRunning = false;
    final ended = _targetEndAt ?? DateTime.now();
    final started = _sessionStartedAt ?? ended.subtract(Duration(seconds: currentPhaseDuration));
    _clearPersistedRun();

    // Only log focus / countdown sessions toward Focus Time stats.
    if (mode == TimerMode.countdown || phase == PomodoroPhase.focus) {
      _saveSessionRecord(currentPhaseDuration, started, endedAt: ended);
    }

    if (!fromBackground) {
      if (vibrateEnabled) HapticFeedback.heavyImpact();
      if (soundEnabled) SystemSound.play(SystemSoundType.alert);
      if (reminderEnabled) {
        NotificationService.instance.showTimerFinishedNow(
          title: '$phaseLabel complete',
          body: activeTag,
          sound: soundEnabled,
          vibrate: vibrateEnabled,
        );
      }
    }

    _advancePhase();
    remainingSeconds = currentPhaseDuration;
    justCompleted = true;
    _completeBannerTimer?.cancel();
    _completeBannerTimer = Timer(const Duration(seconds: 4), () {
      justCompleted = false;
      notifyListeners();
    });
    _syncWakelock();
  }

  void _advancePhase() {
    if (mode == TimerMode.countdown || mode == TimerMode.stopwatch) {
      return;
    }
    if (phase == PomodoroPhase.focus) {
      if (currentLoop >= totalLoops) {
        phase = PomodoroPhase.longBreak;
      } else {
        phase = PomodoroPhase.shortBreak;
      }
    } else {
      if (phase == PomodoroPhase.longBreak) {
        currentLoop = 1;
      } else {
        currentLoop++;
      }
      phase = PomodoroPhase.focus;
    }
  }

  void _saveSessionRecord(int durationSec, DateTime startedAt, {DateTime? endedAt}) {
    if (durationSec <= 0) return;
    appState.recordPomodoroSession(
      PomodoroSession(
        id: _uuid.v4(),
        mode: mode,
        tagName: activeTag,
        durationSeconds: durationSec,
        startedAt: startedAt,
        endedAt: endedAt ?? DateTime.now(),
        linkedHabitId: linkedHabitId,
      ),
    );
  }

  void _clearPersistedRun() {
    prefs.remove(_kRunningStartMs);
    prefs.remove(_kRunningEndMs);
    prefs.remove(_kRunningMode);
    prefs.remove(_kRunningPhase);
  }

  void _syncWakelock() {
    try {
      if (keepScreenOn && isRunning) {
        WakelockPlus.enable();
      } else {
        WakelockPlus.disable();
      }
    } catch (_) {
      // Ignored in tests / unsupported desktop environments.
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _completeBannerTimer?.cancel();
    super.dispose();
  }
}
