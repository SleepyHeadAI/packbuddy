import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/budget/domain/emergency_guide.dart';
import '../../features/checklist/domain/airline_baggage_guide.dart';
import '../../features/profile/domain/buddy_link.dart';

/// U4-A: airline baggage rules and Arrival Guide facts updated without an app release and with
/// 0 Firestore reads. The admin panel publishes versioned JSON files plus a manifest (version,
/// SHA-256) behind the Firebase Hosting CDN (functions/src/admin/content.ts).
///
/// - Startup applies the last verified download ([loadCached]); the bundled Dart data stays the
///   fallback whenever there is none, it fails its SHA-256 check or it does not parse.
/// - [refreshIfDue] reads the small manifest at most once per [checkInterval] and downloads a
///   file only when its version changed. A file is stored only if its SHA-256 matches the
///   manifest and it parses; it takes effect at the next launch.
class RemoteContentService {
  RemoteContentService._();
  static final RemoteContentService instance = RemoteContentService._();

  static final Uri manifestUrl = Uri.https(
    BuddyLink.webHost,
    '/content/manifest.json',
  );
  static const Duration checkInterval = Duration(hours: 24);
  static const int _maxBytes = 1024 * 1024;
  static final RegExp _filePath = RegExp(r'^[a-z_]+\.v\d{1,9}\.json$');

  /// Where verified downloads and their state live (app-private storage).
  @visibleForTesting
  Future<Directory> Function() directory = () async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'remote_content'),
  );

  /// HTTPS GET of a body (null on any failure); replaced in tests.
  @visibleForTesting
  Future<Uint8List?> Function(Uri uri) fetch = _httpGet;

  /// Applies every cached file whose SHA-256 still matches the one verified at download.
  Future<void> loadCached() async {
    final dir = await directory();
    final state = await _readState(dir);
    for (final MapEntry(key: name, value: entry) in state.files.entries) {
      try {
        final file = File(p.join(dir.path, '$name.json'));
        if (!await file.exists()) continue;
        final bytes = await file.readAsBytes();
        if (sha256.convert(bytes).toString() != entry.sha256) {
          debugPrint('[RemoteContent] $name failed its SHA-256 check: bundled');
          continue;
        }
        decode(name, bytes)?.call();
      } catch (e) {
        debugPrint('[RemoteContent] $name not applied: $e');
      }
    }
  }

  /// Checks the manifest (at most once per [checkInterval]) and stores changed, verified files.
  Future<void> refreshIfDue({DateTime? now}) async {
    final dir = await directory();
    final state = await _readState(dir);
    final at = now ?? DateTime.now();
    final last = state.checkedAt;
    if (last != null && at.difference(last) < checkInterval) return;

    final manifestBytes = await fetch(manifestUrl);
    if (manifestBytes == null) return; // offline: the next launch tries again
    final Map<String, dynamic> files;
    try {
      files =
          (jsonDecode(utf8.decode(manifestBytes))
                  as Map<String, dynamic>)['files']
              as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[RemoteContent] unreadable manifest: $e');
      return;
    }
    for (final MapEntry(key: name, value: raw) in files.entries) {
      try {
        final remote = raw as Map<String, dynamic>;
        final version = remote['version'] as int;
        final hash = remote['sha256'] as String;
        final path = remote['path'] as String;
        if ((state.files[name]?.version ?? 0) >= version) continue;
        if (!_filePath.hasMatch(path)) continue;
        final bytes = await fetch(manifestUrl.resolve(path));
        if (bytes == null) continue;
        if (sha256.convert(bytes).toString() != hash) {
          debugPrint(
            '[RemoteContent] $name v$version SHA-256 mismatch: ignored',
          );
          continue;
        }
        if (decode(name, bytes) == null) continue;
        await _writeAtomic(File(p.join(dir.path, '$name.json')), bytes);
        state.files[name] = (version: version, sha256: hash);
      } catch (e) {
        debugPrint('[RemoteContent] $name download notice: $e');
      }
    }
    state.checkedAt = at;
    await _writeAtomic(File(p.join(dir.path, 'state.json')), state.toBytes());
  }

  /// Parses a content file into the call that applies it, or null when it is unknown/invalid.
  @visibleForTesting
  static VoidCallback? decode(String name, List<int> bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      switch (name) {
        case 'airline_baggage':
          final rules = [
            for (final a in json['airlines'] as List<dynamic>)
              AirlineBaggageRule.fromJson(a as Map<String, dynamic>),
          ];
          if (rules.any((r) => r.iataCode.isEmpty || r.airlineName.isEmpty)) {
            return null;
          }
          return () => AirlineBaggageRepository.applyRemote(rules);
        case 'arrival_guide':
          final facts = <String, (String, String?)>{
            for (final MapEntry(:key, :value)
                in (json['countries'] as Map<String, dynamic>).entries)
              key: (
                (value as Map<String, dynamic>)['tip'] as String,
                value['transit'] as String?,
              ),
          };
          return () => ArrivalFacts.applyRemote(facts);
      }
    } catch (e) {
      debugPrint('[RemoteContent] $name does not parse: $e');
    }
    return null;
  }

  static Future<_State> _readState(Directory dir) async {
    try {
      final file = File(p.join(dir.path, 'state.json'));
      if (await file.exists()) {
        return _State.fromJson(
          jsonDecode(await file.readAsString()) as Map<String, dynamic>,
        );
      }
    } catch (e) {
      debugPrint('[RemoteContent] state reset: $e');
    }
    return _State(null, {});
  }

  /// Write-then-rename, so a crash never leaves a half-written file behind.
  static Future<void> _writeAtomic(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  static Future<Uint8List?> _httpGet(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final response = await (await client.getUrl(uri))
          .close()
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return null;
      }
      final body = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        body.add(chunk);
        if (body.length > _maxBytes) return null;
      }
      return body.takeBytes();
    } catch (e) {
      debugPrint('[RemoteContent] GET $uri failed: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

class _State {
  _State(this.checkedAt, this.files);

  DateTime? checkedAt;
  final Map<String, ({int version, String sha256})> files;

  factory _State.fromJson(Map<String, dynamic> json) =>
      _State(DateTime.tryParse(json['checkedAt'] as String? ?? ''), {
        for (final MapEntry(:key, :value)
            in (json['files'] as Map<String, dynamic>? ?? {}).entries)
          key: (
            version: (value as Map<String, dynamic>)['version'] as int,
            sha256: value['sha256'] as String,
          ),
      });

  List<int> toBytes() => utf8.encode(
    jsonEncode({
      'checkedAt': checkedAt?.toIso8601String(),
      'files': {
        for (final MapEntry(:key, :value) in files.entries)
          key: {'version': value.version, 'sha256': value.sha256},
      },
    }),
  );
}
