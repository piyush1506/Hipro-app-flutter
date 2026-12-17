import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/api_client.dart';
import '../session/user_session.dart';
import '../../features/services/data/cart_service.dart';

class ActivityTracker {
  ActivityTracker._internal();
  static final ActivityTracker instance = ActivityTracker._internal();

  static const String _keyGuestId = 'hipro_guest_tracker_id';
  String? _guestId;

  /// Retrieves or generates a persistent device/guest UUID
  Future<String> _getGuestId() async {
    if (_guestId != null && _guestId!.isNotEmpty) {
      return _guestId!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      var id = prefs.getString(_keyGuestId);
      if (id == null || id.isEmpty) {
        id = 'guest_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecond % 9000))}';
        await prefs.setString(_keyGuestId, id);
      }
      _guestId = id;
      return id;
    } catch (_) {
      return 'guest_${DateTime.now().millisecondsSinceEpoch}';
    }
  }

  /// Fire-and-forget payload dispatcher to backend
  Future<void> _postEvent({
    required String eventType,
    String? serviceId,
    String? serviceName,
    String? subServiceId,
    String? subServiceName,
    String? city,
    Map<String, dynamic>? cartSnapshot,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final guestId = await _getGuestId();
      final session = UserSession();

      final payload = {
        'userId': session.id,
        'guestId': guestId,
        'customerName': session.name,
        'customerPhone': session.phone,
        'customerEmail': session.email,
        // The city the event belongs to, not the city the customer happens
        // to be browsing. They differ whenever a service from another city
        // is added to the cart.
        'city': (city != null && city.trim().isNotEmpty)
            ? city.trim()
            : session.selectedCity,
        'eventType': eventType,
        'serviceId': serviceId,
        'serviceName': serviceName,
        'subServiceId': subServiceId,
        'subServiceName': subServiceName,
        'cartSnapshot': cartSnapshot,
        'metadata': {
          'timestamp': DateTime.now().toIso8601String(),
          ...?metadata,
        },
      };

      // Non-blocking fire-and-forget call
      unawaited(() async {
        try {
          await ApiClient().dio.post('/activity/track', data: payload);
        } catch (err) {
          debugPrint('[ActivityTracker] Track failed silently: $err');
        }
      }());
    } catch (e) {
      debugPrint('[ActivityTracker] Error preparing activity log: $e');
    }
  }

  /// Track when customer is exploring a service or subservice
  void trackServiceExploration({
    required String serviceId,
    required String serviceName,
    String? subServiceId,
    String? subServiceName,
    String? city,
    Map<String, dynamic>? metadata,
  }) {
    // Generate snapshot of current cart as context
    final cartSnapshot = _buildCartSnapshot(CartService.instance.items);

    _postEvent(
      eventType: subServiceName != null ? 'VIEWED_SUBSERVICE' : 'EXPLORING_SERVICE',
      serviceId: serviceId,
      serviceName: serviceName,
      subServiceId: subServiceId,
      subServiceName: subServiceName,
      city: city,
      cartSnapshot: cartSnapshot,
      metadata: metadata,
    );
  }

  /// Track cart modifications (ADD, REMOVE, VIEW)
  void trackCartUpdate({
    required String eventType,
    required List<CartItem> items,
    String? serviceId,
    String? serviceName,
    String? subServiceId,
    String? subServiceName,
    String? city,
    Map<String, dynamic>? metadata,
  }) {
    final cartSnapshot = _buildCartSnapshot(items);

    _postEvent(
      eventType: eventType,
      serviceId: serviceId,
      serviceName: serviceName,
      subServiceId: subServiceId,
      subServiceName: subServiceName,
      city: (city != null && city.trim().isNotEmpty)
          ? city
          : _cartCity(items),
      cartSnapshot: cartSnapshot,
      metadata: metadata,
    );
  }

  /// The city the cart was built for. Items carry the city of the
  /// catalogue they were picked from, which is not necessarily the city
  /// currently selected in the session.
  String? _cartCity(List<CartItem> items) {
    for (final item in items) {
      final c = item.city.trim();
      if (c.isNotEmpty) return c;
    }
    return null;
  }

  /// Builds a serializable JSON map of cart contents
  Map<String, dynamic> _buildCartSnapshot(List<CartItem> items) {
    final double totalAmount = items.fold(0.0, (sum, i) => sum + i.visitingCharge);
    return {
      'count': items.length,
      'totalAmount': totalAmount,
      'items': items.map((item) => {
        'id': item.id,
        'name': item.name,
        'titleHi': item.titleHi,
        'serviceName': item.serviceName,
        'visitingCharge': item.visitingCharge,
        'city': item.city,
        'image': item.image,
      }).toList(),
    };
  }
}
