import 'dart:io';

/// Raw text of a Dart source file, or of every `.dart` file under a directory (a library split
/// into `part` files), so source guards keep matching when code moves between parts.
String readSource(String path) {
  if (!FileSystemEntity.isDirectorySync(path)) {
    return File(path).readAsStringSync();
  }
  final files =
      Directory(path)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return files.map((f) => f.readAsStringSync()).join('\n');
}

/// Reads a source file (or directory, see [readSource]) with `dart format` line wrapping undone:
/// whitespace runs collapse to one space, with none just inside `(` `[`, before `)` `]` `.`, and
/// no trailing commas. Source guards then match the code itself rather than how the formatter
/// laid it out.
String readUnwrappedSource(String path) =>
    readSource(path)
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAllMapped(RegExp(r'([(\[]) '), (m) => m[1]!)
        .replaceAll(RegExp(r' (?=[)\].])'), '')
        .replaceAll(RegExp(r',(?=[)\]])'), '');
