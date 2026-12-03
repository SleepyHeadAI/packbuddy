import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:pdfx/pdfx.dart';
import 'package:packbuddy/core/services/security_service.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// A decoded-ready thumbnail: encoded bytes plus their pixel size (null when unreadable).
typedef VaultThumbnail = ({Uint8List bytes, Size? size});

/// In-memory LRU cache for decrypted vault thumbnails and rendered PDF first-page previews.
/// Bounded by total bytes as well as entries: a few full-size camera photos would otherwise
/// keep hundreds of MB alive. [purge] wipes it whenever the vault locks.
class VaultThumbnailCache {
  VaultThumbnailCache._();

  static final Map<String, VaultThumbnail> _memoryCache = {};

  /// Image providers drawn from each entry, so their decoded pixels can leave [ImageCache] too.
  static final Map<String, Set<ImageProvider>> _providers = {};
  static const int _maxEntries = 120;
  static const int _maxBytes = 48 * 1024 * 1024;
  static int _bytes = 0;
  static int _generation = 0;

  /// Bumped by [purge]: a load that started before the vault locked must not refill the cache.
  static int get generation => _generation;

  @visibleForTesting
  static int get length => _memoryCache.length;

  static VaultThumbnail? get(String key) {
    final hit = _memoryCache.remove(key);
    if (hit != null) _memoryCache[key] = hit; // most recently used last
    return hit;
  }

  /// Caches [thumbnail] under [key]. When the vault locked since [generation] was read, the
  /// plaintext is zeroed instead and false is returned.
  static bool set(
    String key,
    VaultThumbnail thumbnail, {
    required int generation,
  }) {
    if (generation != _generation) {
      thumbnail.bytes.fillRange(0, thumbnail.bytes.length, 0);
      return false;
    }
    final previous = _memoryCache.remove(key);
    if (previous != null) _bytes -= previous.bytes.length;
    while (_memoryCache.isNotEmpty &&
        (_memoryCache.length >= _maxEntries ||
            _bytes + thumbnail.bytes.length > _maxBytes)) {
      final oldest = _memoryCache.keys.first;
      // Not zeroed: a mounted tile may still draw it; it goes to GC once unmounted.
      _bytes -= _memoryCache.remove(oldest)!.bytes.length;
      _evictProviders(oldest);
    }
    _memoryCache[key] = thumbnail;
    _bytes += thumbnail.bytes.length;
    return true;
  }

  /// The provider an [Image] draws [bytes] with (same as [Image.memory]), tracked under [key]
  /// so [purge] can evict its decoded pixels from [ImageCache].
  static ImageProvider provider(
    String key,
    Uint8List bytes, {
    int? width,
    int? height,
  }) {
    final provider = ResizeImage.resizeIfNeeded(
      width,
      height,
      MemoryImage(bytes),
    );
    (_providers[key] ??= {}).add(provider);
    return provider;
  }

  static void _evictProviders(String key) {
    for (final provider in _providers.remove(key) ?? const <ImageProvider>{}) {
      unawaited(provider.evict());
    }
  }

  /// Vault locked: overwrite every cached decrypted buffer with zeros, empty the cache and evict
  /// the decoded thumbnails from Flutter's [ImageCache]. Unlocking decodes visible tiles again.
  static void purge() {
    _generation++;
    for (final key in _providers.keys.toList()) {
      _evictProviders(key);
    }
    for (final thumbnail in _memoryCache.values) {
      thumbnail.bytes.fillRange(0, thumbnail.bytes.length, 0);
    }
    _memoryCache.clear();
    _bytes = 0;
  }
}

/// Pixel size of encoded image bytes from the header only (no full decode); null if unreadable.
Future<Size?> _encodedImageSize(Uint8List bytes) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final size = Size(
      descriptor.width.toDouble(),
      descriptor.height.toDouble(),
    );
    descriptor.dispose();
    buffer.dispose();
    return size;
  } catch (_) {
    return null;
  }
}

/// Decode size for an [image] drawn with [BoxFit.cover] into [box] at [devicePixelRatio].
/// Only the side that cover scales to the box is bounded, so the other side keeps the aspect
/// ratio and still fills the tile: a 12 MP photo decodes at tile size instead of ~48 MB RGBA.
@visibleForTesting
({int? width, int? height}) coverDecodeSize(
  Size box,
  Size image,
  double devicePixelRatio,
) {
  if (!box.isFinite || box.isEmpty || image.isEmpty) {
    return (width: null, height: null);
  }
  // Image relatively taller than the box: cover matches widths and crops the height.
  return image.width / image.height <= box.width / box.height
      ? (width: (box.width * devicePixelRatio).ceil(), height: null)
      : (width: null, height: (box.height * devicePixelRatio).ceil());
}

/// Secure, high-performance thumbnail renderer for vault documents.
/// Automatically handles:
/// 1. At-rest AES-256 decryption of picked images in memory (fixing "Invalid image data").
/// 2. First-page preview rendering of PDF documents (replacing plain "PDF DOSYASI" placeholder).
/// 3. Memory caching for jank-free 120 FPS scrolling.
/// 4. Graceful fallbacks for missing/corrupted files.
class VaultThumbnailWidget extends StatefulWidget {
  final Document document;
  final Color categoryColor;
  final IconData categoryIcon;
  final BoxFit fit;

  const VaultThumbnailWidget({
    super.key,
    required this.document,
    required this.categoryColor,
    required this.categoryIcon,
    this.fit = BoxFit.cover,
  });

  @override
  State<VaultThumbnailWidget> createState() => _VaultThumbnailWidgetState();
}

class _VaultThumbnailWidgetState extends State<VaultThumbnailWidget> {
  VaultThumbnail? _thumbnail;
  bool _isLoading = true;
  bool _hasError = false;

  String get _cacheKey =>
      '${widget.document.id}_${widget.document.updatedAt.millisecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant VaultThumbnailWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id ||
        oldWidget.document.updatedAt != widget.document.updatedAt ||
        oldWidget.document.localImagePath != widget.document.localImagePath) {
      _loadThumbnail();
    }
  }

  Future<void> _loadThumbnail() async {
    final generation = VaultThumbnailCache.generation;
    final cached = VaultThumbnailCache.get(_cacheKey);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _thumbnail = cached;
          _isLoading = false;
          _hasError = false;
        });
      }
      return;
    }

    Uint8List? rawBytes;
    final file = File(widget.document.localImagePath);
    if (file.existsSync()) {
      try {
        rawBytes = await file.readAsBytes();
      } catch (_) {}
    }

    // Cloud payload fallback if local file missing, unreadable, or was not saved yet
    if (rawBytes == null || rawBytes.isEmpty) {
      if (widget.document.cloudDataBase64 != null &&
          widget.document.cloudDataBase64!.isNotEmpty) {
        try {
          var clean = widget.document.cloudDataBase64!.trim();
          if (clean.contains(',')) clean = clean.split(',').last;
          // Multi-MB legacy payloads decode off the UI thread.
          rawBytes = clean.length > 256 * 1024
              ? await compute(base64Decode, clean)
              : base64Decode(clean);
        } catch (_) {}
      }
    }

    if (rawBytes == null || rawBytes.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
      return;
    }

    try {
      final decrypted = await SecurityService.instance.decryptBytes(
        rawBytes,
        userId: widget.document.userId,
      );
      final isPdf =
          SecurityService.isPdfBytes(decrypted) || widget.document.isPdf;

      if (isPdf) {
        // Render first page of PDF document as thumbnail
        Uint8List? renderedPdfBytes;
        try {
          final pdfDoc = await PdfDocument.openData(decrypted);
          final page = await pdfDoc.getPage(1);
          final pageImage = await page.render(
            width: (page.width * 1.5).clamp(200.0, 600.0),
            height: (page.height * 1.5).clamp(280.0, 800.0),
            format: PdfPageImageFormat.jpeg,
          );
          renderedPdfBytes = pageImage?.bytes;
          await page.close();
          await pdfDoc.close();
        } catch (e) {
          debugPrint('[VaultThumbnailWidget] PDF page render notice: $e');
        }

        if (renderedPdfBytes != null) {
          final thumbnail = (
            bytes: renderedPdfBytes,
            size: await _encodedImageSize(renderedPdfBytes),
          );
          if (!VaultThumbnailCache.set(
            _cacheKey,
            thumbnail,
            generation: generation,
          )) {
            return;
          }
          if (mounted) {
            setState(() {
              _thumbnail = thumbnail;
              _isLoading = false;
              _hasError = false;
            });
          }
          return;
        } else {
          // If native PDF rendering is unavailable, mark as fallback
          if (mounted) {
            setState(() {
              _isLoading = false;
              _hasError = false;
            });
          }
          return;
        }
      } else {
        // Standard Image document
        final thumbnail = (
          bytes: decrypted,
          size: await _encodedImageSize(decrypted),
        );
        if (!VaultThumbnailCache.set(
          _cacheKey,
          thumbnail,
          generation: generation,
        )) {
          return;
        }
        if (mounted) {
          setState(() {
            _thumbnail = thumbnail;
            _isLoading = false;
            _hasError = false;
          });
        }
      }
    } catch (e) {
      debugPrint('[VaultThumbnailWidget] Load error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  Widget _buildFallback(BuildContext context) {
    final isPdf = widget.document.isPdf;

    if (isPdf) {
      // Stylized, elegant PDF Document Cover card
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFDC2626).withValues(alpha: 0.16),
              const Color(0xFFB91C1C).withValues(alpha: 0.06),
            ],
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    AppIcons.pdf,
                    size: 26,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    AppLocalizations.of(context)!.pdfFileBadge,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFDC2626),
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      color: widget.categoryColor.withValues(alpha: 0.12),
      child: Center(
        child: Icon(widget.categoryIcon, size: 38, color: widget.categoryColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      // Static skeleton tint: a spinner per grid tile kept the whole grid repainting each frame;
      // the image fades in over it once decrypted.
      return Container(color: widget.categoryColor.withValues(alpha: 0.08));
    }

    final thumbnail = _thumbnail;
    if (_hasError || thumbnail == null) {
      return _buildFallback(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = thumbnail.size;
        final decode = size == null || widget.fit != BoxFit.cover
            ? (width: null, height: null)
            : coverDecodeSize(
                constraints.biggest,
                size,
                MediaQuery.devicePixelRatioOf(context),
              );
        return Image(
          image: VaultThumbnailCache.provider(
            _cacheKey,
            thumbnail.bytes,
            width: decode.width,
            height: decode.height,
          ),
          fit: widget.fit,
          gaplessPlayback: true,
          frameBuilder: appImageFadeInFrameBuilder,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (context, error, stackTrace) {
            return _buildFallback(context);
          },
        );
      },
    );
  }
}
