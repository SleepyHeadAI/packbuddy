import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Decrypted vault previews written to the temp directory so an external viewer
/// (OpenFilex) can open them. Deleted on viewer close, app start, background and resume.
class VaultPreviewFiles {
  VaultPreviewFiles._();

  static const prefix = 'pb_vault_preview_';

  /// Name of the file last handed to an external viewer; that app may still be
  /// reading it while PackBuddy is in the background.
  static String? _openedName;

  static Future<File> write(
    String documentId,
    String extension,
    List<int> bytes, {
    Directory? dir,
  }) async {
    final tempDir = dir ?? await getTemporaryDirectory();
    final file = File('${tempDir.path}/$prefix$documentId.$extension');
    await file.writeAsBytes(bytes, flush: true);
    _openedName = file.uri.pathSegments.last;
    return file;
  }

  /// Deletes every preview; [keepOpened] spares the one an external viewer may still
  /// be reading (app going to the background because that viewer opened).
  static Future<int> purge({bool keepOpened = false, Directory? dir}) async {
    var deleted = 0;
    try {
      final tempDir = dir ?? await getTemporaryDirectory();
      if (!await tempDir.exists()) return 0;
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (!name.startsWith(prefix)) continue;
        if (keepOpened && name == _openedName) continue;
        try {
          await entity.delete();
          deleted++;
        } catch (e) {
          debugPrint('[VaultPreviewFiles] delete failed: $e');
        }
      }
      if (!keepOpened) _openedName = null;
    } catch (e) {
      debugPrint('[VaultPreviewFiles] purge failed: $e');
    }
    return deleted;
  }
}
