import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/features/vault/data/vault_preview_files.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pb_preview_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  bool exists(String name) => File('${dir.path}/$name').existsSync();

  test('purge deletes only previews; keepOpened spares the open one', () async {
    await VaultPreviewFiles.write('old', 'pdf', [1, 2, 3], dir: dir);
    final opened = await VaultPreviewFiles.write('doc1', 'jpg', [4], dir: dir);
    await File('${dir.path}/unrelated.txt').writeAsString('keep');

    // Background: the external viewer may still read the last opened file.
    expect(await VaultPreviewFiles.purge(keepOpened: true, dir: dir), 1);
    expect(exists('pb_vault_preview_old.pdf'), isFalse);
    expect(opened.existsSync(), isTrue);

    // Resume / dispose / app start: every preview goes, other files stay.
    expect(await VaultPreviewFiles.purge(dir: dir), 1);
    expect(opened.existsSync(), isFalse);
    expect(exists('unrelated.txt'), isTrue);
  });
}
