import 'package:flutter/material.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Expiry state of a vault document as a small solid pill. White text on a dark fill stays
/// readable on thumbnails and in both themes. Draws nothing without an expiry date, or for a
/// still-valid document when [showValid] is false (the grid only flags soon / expired).
class DocumentExpiryBadge extends StatelessWidget {
  final Document document;
  final bool showValid;

  /// Clock override for tests.
  final DateTime? now;

  const DocumentExpiryBadge({
    super.key,
    required this.document,
    this.showValid = true,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final today = now ?? DateTime.now();
    final status = document.expiryStatus(today);
    if (status == DocumentExpiryStatus.none ||
        (status == DocumentExpiryStatus.valid && !showValid)) {
      return const SizedBox.shrink();
    }
    final (icon, color, label) = switch (status) {
      DocumentExpiryStatus.expired => (
        Icons.event_busy_rounded,
        const Color(0xFFB91C1C),
        l10n.documentExpired,
      ),
      DocumentExpiryStatus.expiringSoon => (
        Icons.schedule_rounded,
        const Color(0xFFB45309),
        l10n.documentExpiresIn(document.daysUntilExpiry(today)!),
      ),
      _ => (
        Icons.verified_outlined,
        const Color(0xFF047857),
        l10n.documentValidUntil(
          AppDateFormatter.formatYMMMd(
            document.expiryDate!,
            locale: l10n.localeName,
          ),
        ),
      ),
    };
    return Container(
      key: ValueKey('document_expiry_badge_${status.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Optional expiry date input: tap to pick a date, the clear button removes it.
class DocumentExpiryField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const DocumentExpiryField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final date = value;
    return InkWell(
      key: const ValueKey('document_expiry_field'),
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: l10n.documentExpiryDateLabel,
          prefixIcon: const Icon(Icons.event_outlined, size: 20),
          suffixIcon: date == null
              ? null
              : IconButton(
                  key: const ValueKey('document_expiry_clear'),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: l10n.documentExpiryDateClear,
                  onPressed: () => onChanged(null),
                ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          date == null
              ? l10n.documentExpiryDateAdd
              : AppDateFormatter.formatYMMMd(date, locale: l10n.localeName),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: date == null
              ? TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)
              : null,
        ),
      ),
    );
  }
}
