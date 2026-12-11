import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/services/security_service.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/features/vault/data/vault_preview_files.dart';
import 'package:packbuddy/features/vault/domain/document.dart';

import '../controllers/vault_controller.dart';
import 'widgets/add_document_sheet.dart';
import 'widgets/document_expiry_widgets.dart';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/shared/widgets/replay_privacy_guard.dart';

/// Fullscreen zoomable document viewer screen supporting images and full in-app PDF viewing with FLAG_SECURE protection
class DocumentViewerScreen extends ConsumerStatefulWidget {
  final Document document;

  const DocumentViewerScreen({super.key, required this.document});

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  late Document _currentDoc;
  PdfControllerPinch? _pdfController;
  int _pdfPagesCount = 0;
  int _pdfCurrentPage = 1;
  bool _pdfError = false;
  Uint8List? _decryptedBytes;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _currentDoc = widget.document;
    SecurityService.instance.enableSecureScreen();
    _loadFileBytes();
  }

  Future<void> _loadFileBytes({bool forceCloud = false}) async {
    setState(() {
      _isLoading = true;
      _pdfError = false;
    });

    try {
      Uint8List? resolvedBytes;
      final targetUid = widget.document.userId;

      // 1. Try local file if available on disk (unless forcing cloud re-fetch)
      if (!forceCloud && widget.document.localImagePath.isNotEmpty) {
        final file = File(widget.document.localImagePath);
        if (await file.exists()) {
          final rawBytes = await file.readAsBytes();
          if (rawBytes.isNotEmpty) {
            final decrypted = await SecurityService.instance.decryptBytes(
              rawBytes,
              userId: targetUid,
            );
            if (!SecurityService.instance.isEncrypted(decrypted)) {
              resolvedBytes = decrypted;
            }
          }
        }
      }

      // 2. Direct cloudBase64 payload fallback
      if (resolvedBytes == null || resolvedBytes.isEmpty) {
        if (widget.document.cloudDataBase64 != null &&
            widget.document.cloudDataBase64!.isNotEmpty) {
          try {
            var cleanB64 = widget.document.cloudDataBase64!.trim();
            if (cleanB64.contains(',')) cleanB64 = cleanB64.split(',').last;
            final decoded = base64Decode(cleanB64);
            if (decoded.isNotEmpty) {
              final decrypted = await SecurityService.instance.decryptBytes(
                decoded,
                userId: targetUid,
              );
              if (!SecurityService.instance.isEncrypted(decrypted)) {
                resolvedBytes = decrypted;
              } else {
                resolvedBytes = decoded;
              }
            }
          } catch (e) {
            debugPrint(
              '[DocumentViewerScreen] cloudDataBase64 decode notice: $e',
            );
          }
        }
      }

      // 3. Firestore chunks subcollection fallback (documents/{id}/chunks)
      if (resolvedBytes == null || resolvedBytes.isEmpty) {
        try {
          QuerySnapshot<Map<String, dynamic>>? chunksSnap;
          try {
            chunksSnap = await FirebaseFirestore.instance
                .collection('documents')
                .doc(widget.document.id)
                .collection('chunks')
                .orderBy('index')
                .get();
          } catch (e) {
            debugPrint(
              '[DocumentViewerScreen] ordered chunks query notice, trying unindexed get: $e',
            );
            chunksSnap = await FirebaseFirestore.instance
                .collection('documents')
                .doc(widget.document.id)
                .collection('chunks')
                .get();
          }

          if (chunksSnap.docs.isNotEmpty) {
            final sortedDocs = chunksSnap.docs.toList()
              ..sort((a, b) {
                final idxA = (a.data()['index'] as num?)?.toInt() ?? 0;
                final idxB = (b.data()['index'] as num?)?.toInt() ?? 0;
                return idxA.compareTo(idxB);
              });
            final buffer = StringBuffer();
            for (final c in sortedDocs) {
              final piece = c.data()['chunk'] as String?;
              if (piece != null && piece.isNotEmpty) buffer.write(piece);
            }
            final chunkedStr = buffer.toString().trim();
            if (chunkedStr.isNotEmpty) {
              var cleanChunked = chunkedStr;
              if (cleanChunked.contains(',')) {
                cleanChunked = cleanChunked.split(',').last;
              }
              final decoded = base64Decode(cleanChunked);
              if (decoded.isNotEmpty) {
                if (SecurityService.isImageBytes(decoded) ||
                    SecurityService.isPdfBytes(decoded)) {
                  resolvedBytes = decoded;
                } else {
                  final decrypted = await SecurityService.instance.decryptBytes(
                    decoded,
                    userId: targetUid,
                  );
                  if (!SecurityService.instance.isEncrypted(decrypted) ||
                      SecurityService.isImageBytes(decrypted) ||
                      SecurityService.isPdfBytes(decrypted)) {
                    resolvedBytes = decrypted;
                  } else {
                    resolvedBytes = decoded;
                  }
                }
              }
            }
          }
        } catch (e) {
          debugPrint('[DocumentViewerScreen] chunks loading notice: $e');
        }
      }

      // Auto-repair local file for offline access if bytes were resolved from cloud
      if (resolvedBytes != null &&
          !SecurityService.instance.isEncrypted(resolvedBytes)) {
        try {
          final appDir = await getApplicationDocumentsDirectory();
          final vaultDir = Directory('${appDir.path}/vault');
          if (!await vaultDir.exists()) await vaultDir.create(recursive: true);
          final ext =
              widget.document.fileExtension ??
              (widget.document.isPdf ? 'pdf' : 'jpg');
          final targetPath = widget.document.localImagePath.isNotEmpty
              ? widget.document.localImagePath
              : '${vaultDir.path}/${widget.document.id}.$ext';
          final f = File(targetPath);
          final reEncrypted = await SecurityService.instance.encryptBytes(
            resolvedBytes,
            userId: targetUid,
          );
          await f.writeAsBytes(reEncrypted);
        } catch (_) {}
      }

      if (!mounted) {
        _wipe(resolvedBytes);
        return;
      }

      final previousBytes = _decryptedBytes;
      setState(() {
        _decryptedBytes = resolvedBytes;
        _isLoading = false;
      });
      // A reload replaced the plaintext on screen: the old buffer is no longer referenced.
      if (!identical(previousBytes, resolvedBytes)) _wipe(previousBytes);

      if (resolvedBytes != null) {
        final isPdf =
            SecurityService.isPdfBytes(resolvedBytes) || widget.document.isPdf;
        if (isPdf) {
          try {
            _pdfController?.dispose();
            _pdfController = PdfControllerPinch(
              document: PdfDocument.openData(resolvedBytes),
            );
          } catch (e) {
            debugPrint('[DocumentViewerScreen] PDF open notice: $e');
            if (mounted) setState(() => _pdfError = true);
          }
        }
      }
    } catch (e) {
      debugPrint('[DocumentViewerScreen] load notice: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _pdfError = true;
        });
      }
    }
  }

  /// Evicts the decoded image and overwrites the plaintext with zeros, so a closed document
  /// does not linger in the heap or in [ImageCache] (same policy as VaultThumbnailCache.purge).
  static void _wipe(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return;
    MemoryImage(bytes).evict();
    bytes.fillRange(0, bytes.length, 0);
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    _wipe(_decryptedBytes);
    _decryptedBytes = null;
    SecurityService.instance.disableSecureScreen();
    unawaited(VaultPreviewFiles.purge());
    super.dispose();
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceRaisedDark
            : AppColors.surfaceRaisedLight,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.errorPastel.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.errorPastel,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.deleteDocument,
                style: AppTypography.titleLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          l10n.deleteDocumentConfirm,
          style: AppTypography.bodyMedium.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          AppButton.outline(
            label: l10n.cancel,
            size: AppButtonSize.medium,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          const SizedBox(width: 8),
          AppButton.destructive(
            label: l10n.deleteDocument,
            leadingIcon: Icons.delete_sweep_rounded,
            size: AppButtonSize.medium,
            onPressed: () {
              ref
                  .read(vaultControllerProvider.notifier)
                  .deleteDocument(widget.document.id);
              Navigator.of(ctx).pop(); // close dialog
              Navigator.of(context).pop(); // close viewer
            },
          ),
        ],
      ),
    );
  }

  void _showEditDialog(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleController = TextEditingController(text: _currentDoc.title);
    String selectedCat = _currentDoc.category;
    DateTime? expiry = _currentDoc.expiryDate;

    final categories = [
      {'key': 'Ticket', 'label': l10n.tickets},
      {'key': 'Booking', 'label': l10n.accommodation},
      {'key': 'Passport', 'label': l10n.idAndPassport},
      {'key': 'Insurance', 'label': l10n.healthAndInsurance},
      {'key': 'Other', 'label': l10n.otherDocuments},
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true, // fits 320x568 with the keyboard open
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          backgroundColor: isDark
              ? AppColors.surfaceRaisedDark
              : AppColors.surfaceRaisedLight,
          title: Text(
            l10n.edit,
            style: AppTypography.titleLarge.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: l10n.documentName,
                  prefixIcon: const Icon(Icons.title_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.mainCategory,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue:
                    categories.any(
                      (c) =>
                          c['key']?.toLowerCase() == selectedCat.toLowerCase(),
                    )
                    ? categories.firstWhere(
                        (c) =>
                            c['key']?.toLowerCase() ==
                            selectedCat.toLowerCase(),
                      )['key']
                    : 'Passport',
                items: categories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c['key'],
                        child: Text(c['label']!),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedCat = val);
                  }
                },
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DocumentExpiryField(
                value: expiry,
                onChanged: (date) => setDialogState(() => expiry = date),
              ),
            ],
          ),
          actions: [
            AppButton.outline(
              label: l10n.cancel,
              size: AppButtonSize.medium,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            const SizedBox(width: 8),
            AppButton.primary(
              label: l10n.save,
              size: AppButtonSize.medium,
              onPressed: () async {
                final newTitle = titleController.text.trim();
                if (newTitle.isNotEmpty) {
                  final updatedDoc = _currentDoc.copyWith(
                    title: newTitle,
                    category: selectedCat,
                    updatedAt: DateTime.now(),
                    expiryDate: expiry,
                    clearExpiryDate: expiry == null,
                  );
                  await ref
                      .read(vaultControllerProvider.notifier)
                      .updateDocument(updatedDoc);
                  if (mounted) {
                    setState(() {
                      _currentDoc = updatedDoc;
                    });
                  }
                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _getCategoryLabel(String cat, AppLocalizations l10n) {
    switch (cat.toLowerCase()) {
      case 'passport':
      case 'pasaport':
      case 'id & passport':
      case 'kimlik & pasaport':
        return l10n.idAndPassport;
      case 'ticket':
      case 'bilet':
      case 'tickets':
        return l10n.tickets;
      case 'booking':
      case 'rezervasyon':
      case 'hotel booking':
      case 'otel rezervasyonu':
        return l10n.accommodation;
      case 'health':
      case 'sağlık':
      case 'insurance':
      case 'sigorta':
      case 'health & insurance':
      case 'sağlık & sigorta':
        return l10n.healthAndInsurance;
      case 'other':
      case 'diğer':
      case 'other documents':
      case 'diğer belgeler':
        return l10n.otherDocuments;
      default:
        return cat;
    }
  }

  void _openFileExternally(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      Uint8List? bytesToOpen = _decryptedBytes;
      if (bytesToOpen == null && widget.document.localImagePath.isNotEmpty) {
        final file = File(widget.document.localImagePath);
        if (await file.exists()) {
          final raw = await file.readAsBytes();
          bytesToOpen = await SecurityService.instance.decryptBytes(
            raw,
            userId: widget.document.userId,
          );
        }
      }

      if (bytesToOpen == null || bytesToOpen.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.fileNotFoundLocally)));
        }
        return;
      }

      var ext = widget.document.fileExtension?.toLowerCase() ?? '';
      if (ext.isEmpty || ext == 'doc') {
        if (SecurityService.isPdfBytes(bytesToOpen) || widget.document.isPdf) {
          ext = 'pdf';
        } else if (SecurityService.isImageBytes(bytesToOpen)) {
          ext = 'jpg';
        } else {
          ext = 'bin';
        }
      }
      final tempFile = await VaultPreviewFiles.write(
        widget.document.id,
        ext,
        bytesToOpen,
      );
      await OpenFilex.open(tempFile.path);
    } catch (e) {
      if (widget.document.localImagePath.isNotEmpty &&
          File(widget.document.localImagePath).existsSync()) {
        await OpenFilex.open(widget.document.localImagePath);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final dateFormat = DateFormat.yMMMd(lang);
    final hasDecrypted = _decryptedBytes != null && _decryptedBytes!.isNotEmpty;
    final bool isPdf =
        (hasDecrypted && SecurityService.isPdfBytes(_decryptedBytes!)) ||
        widget.document.isPdf;

    final viewer = Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        // Always-black viewer: force light system icons in both themes.
        systemOverlayStyle: AppTheme.systemOverlayDark,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Hero(
              tag: 'doc-title-${_currentDoc.id}',
              child: Material(
                type: MaterialType.transparency,
                child: Text(
                  _currentDoc.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            Text(
              '${_getCategoryLabel(_currentDoc.category, l10n)} • ${dateFormat.format(_currentDoc.createdAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        actions: [
          if (_currentDoc.category.toLowerCase().contains('pasaport') ||
              _currentDoc.category.toLowerCase().contains('passport'))
            IconButton(
              icon: const Icon(
                Icons.published_with_changes_rounded,
                color: Colors.white,
              ),
              tooltip: '${l10n.passport} ${l10n.change}',
              onPressed: () {
                AddDocumentSheet.show(
                  context,
                  initialCategory: 'Passport',
                  isCategoryLocked: true,
                  oldDocumentIdToReplace: _currentDoc.id,
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
            tooltip: l10n.edit,
            onPressed: () => _showEditDialog(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
            tooltip: l10n.openInExternalApp,
            onPressed: () => _openFileExternally(context),
          ),
          IconButton(
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.errorPastel,
            ),
            tooltip: l10n.deleteDocument,
            onPressed: () => _showDeleteDialog(context, ref),
          ),
        ],
        bottom: _currentDoc.expiryDate == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Center(
                    child: DocumentExpiryBadge(document: _currentDoc),
                  ),
                ),
              ),
      ),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : _decryptedBytes == null
            ? Container(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: 0.2,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.document.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.fileNotFoundLocally,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                      ),
                      onPressed: () => _loadFileBytes(forceCloud: true),
                      icon: const Icon(Icons.cloud_download_rounded, size: 16),
                      label: Text(appL10nFor(lang).vaultReloadFromCloud),
                    ),
                  ],
                ),
              )
            : isPdf
            ? _buildPdfViewer(context, l10n)
            : InteractiveViewer(
                panEnabled: true,
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(
                  _decryptedBytes!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  frameBuilder: appImageFadeInFrameBuilder,
                  errorBuilder: (ctx, err, stack) => Container(
                    padding: const EdgeInsets.all(24),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.broken_image_rounded,
                          size: 48,
                          color: Colors.white54,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          appL10nFor(lang).vaultImageLoadFailed,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white38),
                              ),
                              onPressed: () => _loadFileBytes(forceCloud: true),
                              icon: const Icon(
                                Icons.cloud_download_rounded,
                                size: 16,
                              ),
                              label: Text(appL10nFor(lang).vaultReloadCloud),
                            ),
                            FilledButton.icon(
                              onPressed: () => _openFileExternally(context),
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 16,
                              ),
                              label: Text(l10n.openInExternalApp),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
    // Decrypted documents are never recorded by session replay.
    return ReplayPrivacyGuard(child: viewer);
  }

  Widget _buildPdfViewer(BuildContext context, AppLocalizations l10n) {
    if (_pdfError || _pdfController == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFE53935).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 54,
                color: Color(0xFFE53935),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.document.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.errorGenericRetry,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                  onPressed: () => _loadFileBytes(forceCloud: true),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(appL10nFor(l10n.localeName).vaultReloadFromCloud),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE53935),
                  ),
                  onPressed: () => _openFileExternally(context),
                  icon: const Icon(Icons.open_in_browser_rounded),
                  label: Text(l10n.openInExternalApp),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: PdfViewPinch(
            controller: _pdfController!,
            onDocumentLoaded: (document) {
              if (mounted) {
                setState(() {
                  _pdfPagesCount = document.pagesCount;
                });
              }
            },
            onPageChanged: (page) {
              if (mounted) {
                setState(() {
                  _pdfCurrentPage = page;
                });
              }
            },
            builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
              options: const DefaultBuilderOptions(),
              documentLoaderBuilder: (_) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              pageLoaderBuilder: (_) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              errorBuilder: (_, error) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.broken_image_rounded,
                      color: Color(0xFFE53935),
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.pdfError,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => _openFileExternally(context),
                      child: Text(l10n.openInExternalApp),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Floating Page Counter & Controls
        if (_pdfPagesCount > 0)
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_pdfPagesCount > 1) ...[
                      InkWell(
                        onTap: _pdfCurrentPage > 1
                            ? () => _pdfController?.previousPage(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                              )
                            : null,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: _pdfCurrentPage > 1
                              ? Colors.white
                              : Colors.white38,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '$_pdfCurrentPage / $_pdfPagesCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    if (_pdfPagesCount > 1) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _pdfCurrentPage < _pdfPagesCount
                            ? () => _pdfController?.nextPage(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                              )
                            : null,
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: _pdfCurrentPage < _pdfPagesCount
                              ? Colors.white
                              : Colors.white38,
                          size: 22,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
