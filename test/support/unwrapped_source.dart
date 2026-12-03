import 'dart:io';

/// Reads a source file with `dart format` line wrapping undone: whitespace runs collapse to one
/// space, with none just inside `(` `[`, before `)` `]` `.`, and no trailing commas. Source
/// guards then match the code itself rather than how the formatter laid it out.
String readUnwrappedSource(String path) =>
    File(path)
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAllMapped(RegExp(r'([(\[]) '), (m) => m[1]!)
        .replaceAll(RegExp(r' (?=[)\].])'), '')
        .replaceAll(RegExp(r',(?=[)\]])'), '');
