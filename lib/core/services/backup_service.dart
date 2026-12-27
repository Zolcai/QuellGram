import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/app_database.dart';
import '../security/crypto_service.dart';

/// Handles encrypted `.grove` backup export and import completely offline.
class BackupService {
  BackupService({
    required this.database,
    required this.crypto,
  });

  final AppDatabase database;
  final CryptoService crypto;

  Future<String> createEncryptedArchive({
    required String passphrase,
    required Map<String, dynamic> settings,
    required String? pinRecordJson,
  }) async {
    final tables = await database.exportAllTables();
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'QuietGram',
      'schemaVersion': 1,
      'settings': settings,
      'pinRecord': pinRecordJson,
      'tables': tables,
    };
    return crypto.encryptBackup(payload, passphrase);
  }

  Future<File> writeArchiveToFile(String encryptedContent) async {
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(p.join(dir.path, 'quietgram_backup_$stamp.grove'));
    await file.writeAsString(encryptedContent);
    return file;
  }

  Future<void> shareBackupFile(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'QuietGram Encrypted Backup',
        text: 'Encrypted offline backup created by QuietGram.',
      ),
    );
  }

  Future<String?> pickBackupContent() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select QuietGram encrypted backup (.grove)',
      type: FileType.any,
    );
    if (files.isEmpty) return null;
    final picked = files.first;
    if (picked.path == null) return null;
    return File(picked.path!).readAsString();
  }

  Future<Map<String, dynamic>> restoreEncryptedArchive({
    required String rawArchive,
    required String passphrase,
  }) async {
    final decoded = await crypto.decryptBackup(rawArchive, passphrase);
    final tables = decoded['tables'] as Map<String, dynamic>?;
    if (tables != null) {
      await database.importAllTables(tables);
    }
    return decoded;
  }
}
