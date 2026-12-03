import 'package:flutter/widgets.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../../core/services/telemetry_service.dart';

/// Keeps PostHog session replay off while [child] is on screen (vault, document
/// images, PIN entry): replay stops on mount and resumes on dispose. The subtree
/// is also masked, covering frames taken before the platform stop call lands.
class ReplayPrivacyGuard extends StatefulWidget {
  const ReplayPrivacyGuard({super.key, required this.child});

  final Widget child;

  @override
  State<ReplayPrivacyGuard> createState() => _ReplayPrivacyGuardState();
}

class _ReplayPrivacyGuardState extends State<ReplayPrivacyGuard> {
  @override
  void initState() {
    super.initState();
    TelemetryService.instance.pauseReplay();
  }

  @override
  void dispose() {
    TelemetryService.instance.resumeReplay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PostHogMaskWidget(child: widget.child);
}
