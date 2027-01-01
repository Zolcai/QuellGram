import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../theme/grove_theme.dart';

const String kAlarmPermAskedKey = 'qg_alarm_perm_asked_once';
const String kAlarmPermDontAskKey = 'qg_alarm_perm_dont_ask';

/// One-time polite notification & exact-alarm permission dialog with a
/// persistent "Don't ask me again" checkbox. Never repeats once answered or
/// dismissed with the box checked.
class NotificationPermissionDialog extends StatefulWidget {
  const NotificationPermissionDialog({super.key, required this.prefs});

  final SharedPreferences prefs;

  /// Shows the dialog at most once on Android when notifications aren't already
  /// granted and the user hasn't opted out.
  static Future<void> maybeShow(
    BuildContext context,
    SharedPreferences prefs,
  ) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (prefs.getBool(kAlarmPermDontAskKey) ?? false) return;
    if (prefs.getBool(kAlarmPermAskedKey) ?? false) return;
    final alreadyGranted =
        await NotificationService.instance.areNotificationsEnabled();
    if (alreadyGranted) {
      await prefs.setBool(kAlarmPermAskedKey, true);
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NotificationPermissionDialog(prefs: prefs),
    );
  }

  @override
  State<NotificationPermissionDialog> createState() =>
      _NotificationPermissionDialogState();
}

class _NotificationPermissionDialogState
    extends State<NotificationPermissionDialog> {
  bool _dontAskAgain = true;

  Future<void> _respond({required bool allow}) async {
    await widget.prefs.setBool(kAlarmPermAskedKey, true);
    await widget.prefs.setBool(kAlarmPermDontAskKey, _dontAskAgain || allow);
    if (mounted) Navigator.of(context).pop();
    if (allow) {
      await NotificationService.instance.requestAndroidPermissions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return AlertDialog(
      icon: const Icon(
        Icons.notifications_active_outlined,
        size: 30,
        color: GroveTheme.brandBeige,
      ),
      title: const Text('Enable Timer Alerts?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QuellGram uses local alarms only so your Pomodoro timer can notify you even when the phone is locked. Everything stays offline.',
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _dontAskAgain = !_dontAskAgain),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Checkbox(
                    key: const Key('alarm_dont_ask_checkbox'),
                    value: _dontAskAgain,
                    onChanged: (v) =>
                        setState(() => _dontAskAgain = v ?? false),
                  ),
                  const Expanded(
                    child: Text("Don't ask me again"),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('alarm_not_now_btn'),
          onPressed: () => _respond(allow: false),
          child: const Text('Not now'),
        ),
        FilledButton(
          key: const Key('alarm_allow_btn'),
          style: FilledButton.styleFrom(
            backgroundColor:
                isDark ? GroveTheme.brandBeige : GroveTheme.brandGreen,
            foregroundColor:
                isDark ? const Color(0xFF09110C) : const Color(0xFFF2F0EA),
          ),
          onPressed: () => _respond(allow: true),
          child: const Text('Allow'),
        ),
      ],
    );
  }
}
