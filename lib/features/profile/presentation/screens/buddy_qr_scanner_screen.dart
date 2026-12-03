import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/features/profile/domain/buddy_link.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';

/// Builds the camera area. Tests replace the camera with their own widget.
typedef BuddyQrPreviewBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String?> onRawValue,
  Widget Function(BuildContext, MobileScannerException) errorBuilder,
);

/// Full-screen in-app camera scanner for buddy QR codes. Pops with the scanned username,
/// or with null when closed. Codes that are not PackBuddy buddy links are rejected.
class BuddyQrScannerScreen extends StatefulWidget {
  const BuddyQrScannerScreen({super.key, this.previewBuilder});

  @visibleForTesting
  final BuddyQrPreviewBuilder? previewBuilder;

  static Future<String?> open(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppScreens.buddyQrScanner),
        fullscreenDialog: true,
        builder: (_) => const BuddyQrScannerScreen(),
      ),
    );
  }

  @override
  State<BuddyQrScannerScreen> createState() => _BuddyQrScannerScreenState();
}

class _BuddyQrScannerScreenState extends State<BuddyQrScannerScreen> {
  MobileScannerController? _controller;
  bool _handled = false;
  String? _lastInvalid;

  @override
  void initState() {
    super.initState();
    if (widget.previewBuilder == null) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onRawValue(String? raw) {
    if (_handled || raw == null || raw.trim().isEmpty) return;
    final handle = BuddyLink.parseHandle(raw);
    if (handle == null) {
      // The same foreign code stays in view for many frames: warn once per code.
      if (raw == _lastInvalid) return;
      _lastInvalid = raw;
      AppHaptics.heavy();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.buddyQrInvalid),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    _handled = true;
    AppHaptics.medium();
    Navigator.of(context).pop(handle);
  }

  Widget _errorView(BuildContext context, MobileScannerException error) {
    final l10n = AppLocalizations.of(context)!;
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                denied
                    ? Icons.no_photography_outlined
                    : Icons.videocam_off_outlined,
                color: Colors.white70,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                denied
                    ? l10n.buddyQrCameraDenied
                    : l10n.buddyQrCameraUnavailable,
                key: const Key('buddy_qr_scanner_error'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _overlay(BuildContext context, BoxConstraints constraints) {
    final side = constraints.biggest.shortestSide * 0.68;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 48,
          child: Text(
            AppLocalizations.of(context)!.buddyQrScanHint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              shadows: [Shadow(blurRadius: 6)],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(l10n.buddyQrScanTitle),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body:
          widget.previewBuilder?.call(context, _onRawValue, _errorView) ??
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                _onRawValue(barcode.rawValue);
              }
            },
            errorBuilder: _errorView,
            overlayBuilder: _overlay,
          ),
    );
  }
}
