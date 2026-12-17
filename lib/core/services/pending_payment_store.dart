import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../session/user_session.dart';

/// A payment that the gateway captured but whose business record could not be
/// written yet. It is persisted so an interrupted flow can be retried with the
/// same payment id instead of charging the customer a second time.
class PendingPayment {
  static const String kindDirectBooking = 'DIRECT_BOOKING';
  static const String kindInspection = 'INSPECTION';

  final String kind;
  final String paymentId;
  final String? orderId;
  final String? signature;
  final double amount;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  const PendingPayment({
    required this.kind,
    required this.paymentId,
    this.orderId,
    this.signature,
    required this.amount,
    required this.payload,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'paymentId': paymentId,
        'orderId': orderId,
        'signature': signature,
        'amount': amount,
        'payload': payload,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PendingPayment.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return PendingPayment(
      kind: json['kind']?.toString() ?? kindDirectBooking,
      paymentId: json['paymentId']?.toString() ?? '',
      orderId: json['orderId']?.toString(),
      signature: json['signature']?.toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      payload: rawPayload is Map
          ? Map<String, dynamic>.from(rawPayload)
          : <String, dynamic>{},
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Disk-backed registry of the single in-flight payment.
class PendingPaymentStore {
  static const String _key = 'pending_payment_v1';

  /// Payments older than this are stale and are discarded on read.
  static const Duration maxAge = Duration(days: 7);

  static SharedPreferences? get _prefs => UserSession.prefs;

  static Future<void> save(PendingPayment payment) async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(_key, jsonEncode(payment.toJson()));
  }

  /// Returns the pending payment, or null when there is none (or it is stale).
  static PendingPayment? load() {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final payment = PendingPayment.fromJson(Map<String, dynamic>.from(decoded));
      if (payment.paymentId.isEmpty) return null;
      if (DateTime.now().difference(payment.createdAt) > maxAge) {
        clear();
        return null;
      }
      return payment;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_key);
  }
}
