import '../../../core/services/currency_service.dart';

/// A recorded "paid back" transfer between two trip members (v17, `settlements` table and
/// Firestore collection). Kept apart from expenses so it can never inflate spending totals.
/// Immutable once written; undo is a soft delete.
class Settlement {
  final String id;

  /// Who recorded it (ownership field checked by firestore.rules).
  final String userId;
  final String tripId;

  /// Member ids (owner uid or collaborator entry): [fromUid] paid [toUid].
  final String fromUid;
  final String toUid;
  final double amount;
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;

  const Settlement({
    required this.id,
    required this.userId,
    required this.tripId,
    required this.fromUid,
    required this.toUid,
    required this.amount,
    required this.currency,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
  });

  double amountIn(String target) => currency.toUpperCase().trim() == target.toUpperCase().trim()
      ? amount
      : CurrencyService.convert(amount: amount, fromCurrency: currency, toCurrency: target);

  Settlement copyWith({DateTime? updatedAt, bool? isDeleted}) => Settlement(
        id: id,
        userId: userId,
        tripId: tripId,
        fromUid: fromUid,
        toUid: toUid,
        amount: amount,
        currency: currency,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDeleted: isDeleted ?? this.isDeleted,
      );

  static DateTime _date(dynamic v) {
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
    return DateTime.now();
  }

  static String _s(dynamic v) => v is String ? v : '';

  /// SQLite row.
  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'trip_id': tripId,
        'from_uid': fromUid,
        'to_uid': toUid,
        'amount': amount,
        'currency': currency,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'is_deleted': isDeleted ? 1 : 0,
      };

  /// Firestore document: snake_case like the other collections (rules read these keys),
  /// plus the camelCase owner field the rules also accept.
  Map<String, dynamic> toJson() => {
        ...toMap(),
        'userId': userId,
        'isDeleted': isDeleted,
      };

  /// Reads a SQLite row or a Firestore document.
  factory Settlement.fromMap(Map<String, dynamic> map) => Settlement(
        id: _s(map['id']),
        userId: _s(map['user_id'] ?? map['userId']),
        tripId: _s(map['trip_id'] ?? map['tripId']),
        fromUid: _s(map['from_uid'] ?? map['fromUid']),
        toUid: _s(map['to_uid'] ?? map['toUid']),
        amount: (map['amount'] is num) ? (map['amount'] as num).toDouble() : 0.0,
        currency: map['currency'] is String ? map['currency'] as String : 'USD',
        createdAt: _date(map['created_at'] ?? map['createdAt']),
        updatedAt: _date(map['updated_at'] ?? map['updatedAt']),
        isDeleted: map['is_deleted'] == 1 || map['is_deleted'] == true || map['isDeleted'] == true,
      );
}
