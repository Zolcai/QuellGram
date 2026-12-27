import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/grove_theme.dart';
import 'pomodoro_controller.dart';

/// Monochrome Pomodoro Settings sheet with H/M/S wheel pickers, tag CRUD,
/// reminder, loops, short & long breaks, and Save/Cancel.
class PomodoroSettingsSheet extends StatefulWidget {
  const PomodoroSettingsSheet({super.key, required this.controller});
  final PomodoroController controller;

  static Future<void> show(
    BuildContext context,
    PomodoroController controller,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: GroveTheme.pomoCardDark,
      showDragHandle: true,
      builder: (_) => PomodoroSettingsSheet(controller: controller),
    );
  }

  @override
  State<PomodoroSettingsSheet> createState() => _PomodoroSettingsSheetState();
}

class _PomodoroSettingsSheetState extends State<PomodoroSettingsSheet> {
  late int _hours;
  late int _minutes;
  late int _seconds;
  late int _shortBreakMin;
  late int _longBreakMin;
  late int _loops;
  late String _tag;
  late bool _sound;
  late bool _vibrate;
  late bool _keepAwake;
  late bool _reminder;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    final baseSec = c.mode == TimerMode.countdown ? c.countdownSeconds : c.focusSeconds;
    _hours = baseSec ~/ 3600;
    _minutes = (baseSec % 3600) ~/ 60;
    _seconds = baseSec % 60;
    _shortBreakMin = (c.shortBreakSeconds / 60).round().clamp(1, 60);
    _longBreakMin = (c.longBreakSeconds / 60).round().clamp(1, 90);
    _loops = c.totalLoops;
    _tag = c.activeTag;
    _sound = c.soundEnabled;
    _vibrate = c.vibrateEnabled;
    _keepAwake = c.keepScreenOn;
    _reminder = c.reminderEnabled;
  }

  Future<void> _manageTagsDialog(AppState state) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer<AppState>(
        builder: (ctx, s, _) => AlertDialog(
          backgroundColor: GroveTheme.pomoCardLight,
          title: const Text(
            'Manage tags',
            style: TextStyle(color: GroveTheme.pomoWhite),
          ),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        style: const TextStyle(color: GroveTheme.pomoWhite),
                        decoration: InputDecoration(
                          hintText: 'New tag name',
                          hintStyle: const TextStyle(color: GroveTheme.pomoGrey),
                          fillColor: GroveTheme.pomoCardDark,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: GroveTheme.pomoBorder),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: GroveTheme.pomoWhite,
                        foregroundColor: GroveTheme.pomoBlack,
                      ),
                      icon: const Icon(Icons.add_rounded),
                      onPressed: () async {
                        final name = ctrl.text.trim();
                        if (name.isEmpty) return;
                        await s.addPomodoroTag(name, 0xFFD9D9D9);
                        ctrl.clear();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView(
                    shrinkWrap: true,
                    children: s.pomodoroTags
                        .map(
                          (t) => ListTile(
                            dense: true,
                            leading: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(t.shade),
                                shape: BoxShape.circle,
                              ),
                            ),
                            title: Text(
                              t.name,
                              style: const TextStyle(color: GroveTheme.pomoWhite),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: GroveTheme.pomoGrey,
                                  ),
                                  onPressed: () async {
                                    final renameCtrl =
                                        TextEditingController(text: t.name);
                                    final next = await showDialog<String>(
                                      context: ctx,
                                      builder: (rCtx) => AlertDialog(
                                        backgroundColor: GroveTheme.pomoCardDark,
                                        title: const Text(
                                          'Rename tag',
                                          style: TextStyle(color: GroveTheme.pomoWhite),
                                        ),
                                        content: TextField(
                                          controller: renameCtrl,
                                          style: const TextStyle(
                                            color: GroveTheme.pomoWhite,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(rCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () => Navigator.pop(
                                              rCtx,
                                              renameCtrl.text.trim(),
                                            ),
                                            child: const Text('Save'),
                                          ),
                                        ],
                                      ),
                                    );
                                    renameCtrl.dispose();
                                    if (next != null && next.isNotEmpty) {
                                      await s.updatePomodoroTag(
                                        t.copyWith(name: next),
                                      );
                                      if (_tag == t.name) {
                                        setState(() => _tag = next);
                                      }
                                    }
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: GroveTheme.pomoGrey,
                                  ),
                                  onPressed: () => s.deletePomodoroTag(t.id),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Done',
                style: TextStyle(color: GroveTheme.pomoWhite),
              ),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Widget _wheel(String label, int max, int initial, ValueChanged<int> onChanged) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: GroveTheme.pomoGrey, fontSize: 11),
          ),
          SizedBox(
            height: 112,
            child: CupertinoPicker(
              scrollController: FixedExtentScrollController(initialItem: initial),
              itemExtent: 34,
              selectionOverlay: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onSelectedItemChanged: onChanged,
              children: List.generate(
                max,
                (i) => Center(
                  child: Text(
                    i.toString().padLeft(2, '0'),
                    style: const TextStyle(
                      color: GroveTheme.pomoWhite,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Timer settings',
              style: TextStyle(
                color: GroveTheme.pomoWhite,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            // H / M / S Wheel Pickers
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                color: GroveTheme.pomoCardLight,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: GroveTheme.pomoBorder),
              ),
              child: Row(
                children: [
                  _wheel('Hours', 12, _hours, (v) => setState(() => _hours = v)),
                  _wheel('Minutes', 60, _minutes, (v) => setState(() => _minutes = v)),
                  _wheel('Seconds', 60, _seconds, (v) => setState(() => _seconds = v)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Tag selector
            Row(
              children: [
                const Text(
                  'Tag',
                  style: TextStyle(color: GroveTheme.pomoGrey, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _manageTagsDialog(state),
                  child: const Text(
                    'Edit tags',
                    style: TextStyle(color: GroveTheme.pomoWhite),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: state.pomodoroTags
                  .map(
                    (t) => ChoiceChip(
                      label: Text(t.name),
                      selected: _tag == t.name,
                      selectedColor: GroveTheme.pomoWhite,
                      backgroundColor: GroveTheme.pomoCardLight,
                      labelStyle: TextStyle(
                        color: _tag == t.name
                            ? GroveTheme.pomoBlack
                            : GroveTheme.pomoWhite,
                        fontWeight: FontWeight.w600,
                      ),
                      side: const BorderSide(color: GroveTheme.pomoBorder),
                      onSelected: (_) => setState(() => _tag = t.name),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            // Loops, Short break, Long break
            _stepperRow(
              'Loops',
              '$_loops',
              () => setState(() => _loops = (_loops - 1).clamp(1, 16)),
              () => setState(() => _loops = (_loops + 1).clamp(1, 16)),
            ),
            _stepperRow(
              'Short break',
              '$_shortBreakMin min',
              () => setState(() => _shortBreakMin = (_shortBreakMin - 1).clamp(1, 60)),
              () => setState(() => _shortBreakMin = (_shortBreakMin + 1).clamp(1, 60)),
            ),
            _stepperRow(
              'Long break',
              '$_longBreakMin min',
              () => setState(() => _longBreakMin = (_longBreakMin - 1).clamp(1, 90)),
              () => setState(() => _longBreakMin = (_longBreakMin + 1).clamp(1, 90)),
            ),
            const Divider(color: GroveTheme.pomoBorder, height: 22),
            _toggleRow('Reminder notification', _reminder, (v) => setState(() => _reminder = v)),
            _toggleRow('Sound alert', _sound, (v) => setState(() => _sound = v)),
            _toggleRow('Vibration', _vibrate, (v) => setState(() => _vibrate = v)),
            _toggleRow('Keep screen on', _keepAwake, (v) => setState(() => _keepAwake = v)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GroveTheme.pomoWhite,
                      side: const BorderSide(color: GroveTheme.pomoBorder),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: GroveTheme.pomoWhite,
                      foregroundColor: GroveTheme.pomoBlack,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () async {
                      final total = _hours * 3600 + _minutes * 60 + _seconds;
                      final safe = total > 0 ? total : 60;
                      final isCountdown =
                          widget.controller.mode == TimerMode.countdown;
                      await widget.controller.applySettings(
                        newFocusSeconds:
                            isCountdown ? widget.controller.focusSeconds : safe,
                        newShortBreakSeconds: _shortBreakMin * 60,
                        newLongBreakSeconds: _longBreakMin * 60,
                        newCountdownSeconds: isCountdown
                            ? safe
                            : widget.controller.countdownSeconds,
                        newLoops: _loops,
                        newTag: _tag,
                        sound: _sound,
                        vibrate: _vibrate,
                        awake: _keepAwake,
                        reminder: _reminder,
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text(
                      'Save',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperRow(
    String label,
    String value,
    VoidCallback onDec,
    VoidCallback onInc,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: GroveTheme.pomoWhite)),
          const Spacer(),
          IconButton(
            onPressed: onDec,
            icon: const Icon(Icons.remove_circle_outline, color: GroveTheme.pomoGrey),
          ),
          SizedBox(
            width: 68,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: GroveTheme.pomoWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onInc,
            icon: const Icon(Icons.add_circle_outline, color: GroveTheme.pomoWhite),
          ),
        ],
      ),
    );
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: GroveTheme.pomoWhite,
      activeTrackColor: GroveTheme.pomoGrey,
      title: Text(label, style: const TextStyle(color: GroveTheme.pomoWhite, fontSize: 14)),
      value: value,
      onChanged: onChanged,
    );
  }
}
