import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/backup_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/grove_theme.dart';

/// Modal sheet for exporting and importing AES-256-GCM encrypted `.grove` backups.
class BackupSheet extends StatefulWidget {
  const BackupSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const BackupSheet(),
    );
  }

  @override
  State<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<BackupSheet> {
  bool _busy = false;
  String? _status;
  bool _isError = false;

  Future<String?> _askPassphrase({required String title, required String hint}) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(hint, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Backup passphrase',
                prefixIcon: Icon(Icons.key_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().length >= 4) {
                Navigator.pop(ctx, ctrl.text.trim());
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  Future<void> _export(AppState state) async {
    final pass = await _askPassphrase(
      title: 'Encrypt backup',
      hint:
          'Choose a passphrase (at least 4 characters). You will need it to restore this file. If forgotten, the backup cannot be opened.',
    );
    if (pass == null) return;

    setState(() {
      _busy = true;
      _status = null;
      _isError = false;
    });
    try {
      final service = BackupService(database: state.db, crypto: state.crypto);
      final archive = await service.createEncryptedArchive(
        passphrase: pass,
        settings: state.exportSettingsMap(),
        pinRecordJson: state.security.rawPinRecordJson,
      );
      final file = await service.writeArchiveToFile(archive);
      await service.shareBackupFile(file);
      setState(() {
        _status = 'Encrypted backup saved: ${file.path}';
        _isError = false;
      });
    } catch (e) {
      setState(() {
        _status = 'Export failed: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(AppState state) async {
    setState(() {
      _busy = true;
      _status = null;
      _isError = false;
    });
    try {
      final service = BackupService(database: state.db, crypto: state.crypto);
      final raw = await service.pickBackupContent();
      if (raw == null) {
        setState(() => _busy = false);
        return;
      }
      final pass = await _askPassphrase(
        title: 'Decrypt backup',
        hint: 'Enter the passphrase used when this backup was created. Restoring will replace current data.',
      );
      if (pass == null) {
        setState(() => _busy = false);
        return;
      }
      final decoded = await service.restoreEncryptedArchive(
        rawArchive: raw,
        passphrase: pass,
      );
      await state.importSettingsMap(decoded['settings'] as Map<String, dynamic>?);
      await state.security.restorePinRecordJson(decoded['pinRecord'] as String?);
      await state.reloadDatabase();
      setState(() {
        _status = 'Backup restored successfully.';
        _isError = false;
      });
    } catch (e) {
      setState(() {
        _status = 'Import failed: check your passphrase and backup file.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Encrypted Backup', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Export all habits, tracker marks, notes (encrypted), categories, quotes, and Pomodoro history to an AES-256-GCM encrypted .grove file completely offline.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _export(state),
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Export encrypted backup'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _import(state),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Import encrypted backup'),
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_status != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_isError
                          ? GroveTheme.statusNotDone
                          : GroveTheme.statusDone)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _status!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _isError
                        ? GroveTheme.statusNotDone
                        : GroveTheme.statusDone,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
