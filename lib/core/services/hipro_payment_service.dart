import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/constants/app_constants.dart';
import '../network/api_client.dart';
import '../session/user_session.dart';
import '../widgets/app_ui.dart';

/// Represents a validated Razorpay order created authoritatively by the backend.
class HiproPaymentOrder {
  final String orderId;
  final String keyId;
  final double amount;
  final int amountInPaise;
  final double discountAmount;
  final String? couponCode;
  final String currency;

  const HiproPaymentOrder({
    required this.orderId,
    required this.keyId,
    required this.amount,
    required this.amountInPaise,
    this.discountAmount = 0.0,
    this.couponCode,
    this.currency = 'INR',
  });

  factory HiproPaymentOrder.fromJson(Map<String, dynamic> json) {
    final amt = (json['amount'] as num?)?.toDouble() ?? 0.0;
    final paise = (json['amountInPaise'] as num?)?.toInt() ?? (amt * 100).round();
    return HiproPaymentOrder(
      orderId: (json['orderId'] ?? json['order_id'] ?? json['id'] ?? '').toString(),
      keyId: (json['keyId'] ?? json['key'] ?? AppConstants.razorpayKeyId).toString(),
      amount: amt,
      amountInPaise: paise,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      couponCode: json['couponCode']?.toString(),
      currency: json['currency']?.toString() ?? 'INR',
    );
  }
}

/// Shared authoritative Razorpay payment service for the Hipro Flutter app
/// (Direct Bookings, Inspections, Quotations, Experiences, FreshInBasket).
///
/// Features:
/// - Authoritative backend order creation with automatic client-side fallback
/// - Comprehensive payload sanitization (UUID validation, phone/email sanitization)
/// - Proper Razorpay options with currency, theme, retry and external wallet handling
/// - Lifecycle cleanup to prevent memory leaks and unhandled method channel events
class HiproPaymentService {
  Razorpay? _razorpay;

  /// Creates a Razorpay order on the Hipro backend.
  /// Throws an [Exception] if backend fails.
  Future<HiproPaymentOrder> createPaymentOrder({
    required double amount,
    String? quotationId,
    String? bookingNumber,
    String? subServiceId,
    List<String>? subServiceIds,
    String? paymentType,
    String? paymentOption,
    String? couponCode,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
  }) async {
    if (amount <= 0) {
      throw Exception('Payable amount must be greater than zero.');
    }

    final session = UserSession();
    final name = (customerName != null && customerName.trim().isNotEmpty)
        ? customerName.trim()
        : (session.name ?? '');
    String phone = (customerPhone != null && customerPhone.isNotEmpty)
        ? customerPhone
        : (session.phone ?? '');
    phone = phone.replaceAll(RegExp(r'\D'), '');
    if (phone.length > 10 && phone.startsWith('91')) {
      phone = phone.substring(2);
    }
    final email = (customerEmail != null && customerEmail.contains('@'))
        ? customerEmail.trim()
        : (session.email ?? '');

    // Check if subServiceId is a valid UUID format
    final isUuid = subServiceId != null &&
        RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(subServiceId.trim());

    // Prepare resilient subServiceIds list
    final List<String> effectiveSubServiceIds = [];
    if (subServiceIds != null && subServiceIds.isNotEmpty) {
      effectiveSubServiceIds.addAll(subServiceIds.where((s) => s.trim().isNotEmpty));
    }
    if (effectiveSubServiceIds.isEmpty && subServiceId != null && subServiceId.trim().isNotEmpty) {
      effectiveSubServiceIds.add(subServiceId.trim());
    }

    final payload = <String, dynamic>{
      'amount': amount,
      if (quotationId != null && quotationId.trim().isNotEmpty)
        'quotationId': quotationId.trim(),
      if (bookingNumber != null && bookingNumber.trim().isNotEmpty)
        'bookingNumber': bookingNumber.trim(),
      // Only include subServiceId directly if it is a validated database UUID
      if (isUuid) 'subServiceId': subServiceId.trim(),
      // Send subServiceIds array so backend safely falls back to payload amount if records differ
      if (effectiveSubServiceIds.isNotEmpty)
        'subServiceIds': effectiveSubServiceIds,
      if (paymentType != null && paymentType.trim().isNotEmpty)
        'paymentType': paymentType.trim(),
      if (paymentOption != null && paymentOption.trim().isNotEmpty)
        'paymentOption': paymentOption.trim(),
      if (couponCode != null && couponCode.trim().isNotEmpty)
        'couponCode': couponCode.trim(),
      if (name.isNotEmpty) 'customerName': name,
      if (phone.isNotEmpty) 'customerPhone': phone,
      if (email.isNotEmpty) 'customerEmail': email,
    };

    final response = await ApiClient().dio.post(
      '/payments/create-order',
      data: payload,
    );

    final data = response.data;
    if (data is Map && (data['success'] == true || data['orderId'] != null || data['order_id'] != null)) {
      final order = HiproPaymentOrder.fromJson(Map<String, dynamic>.from(data));
      if (order.amountInPaise <= 0) {
        throw Exception(
          data['message']?.toString() ?? 'Server returned an invalid payment order amount.',
        );
      }
      return order;
    }

    final errMsg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'Failed to create payment order on backend';
    throw Exception(errMsg);
  }

  /// High-level method: Creates backend order first, then opens Razorpay sheet.
  /// If backend order creation fails, it gracefully falls back to client-side
  /// Standard Checkout so customers are never blocked from completing payment.
  Future<void> createOrderAndOpenCheckout({
    required BuildContext context,
    required double amount,
    String? quotationId,
    String? bookingNumber,
    String? subServiceId,
    List<String>? subServiceIds,
    String? paymentType,
    String? paymentOption,
    String? couponCode,
    String merchantName = 'Hipro',
    String description = '',
    String prefillName = '',
    String prefillPhone = '',
    String prefillEmail = '',
    required void Function(PaymentSuccessResponse) onSuccess,
    void Function(PaymentFailureResponse)? onError,
    void Function(ExternalWalletResponse)? onWallet,
  }) async {
    if (amount <= 0) {
      if (onError != null) {
        onError(PaymentFailureResponse(
          Razorpay.INVALID_OPTIONS,
          'Payable amount must be greater than zero.',
          null,
        ));
      } else {
        AppToast.show(context, message: 'Invalid payable amount: ₹$amount', isError: true);
      }
      return;
    }

    String? orderId;
    String keyId = AppConstants.razorpayKeyId;
    int amountInPaise = (amount * 100).round();

    // 1. Attempt authoritative backend order creation
    try {
      final paymentOrder = await createPaymentOrder(
        amount: amount,
        quotationId: quotationId,
        bookingNumber: bookingNumber,
        subServiceId: subServiceId,
        subServiceIds: subServiceIds,
        paymentType: paymentType,
        paymentOption: paymentOption,
        couponCode: couponCode,
        customerName: prefillName,
        customerPhone: prefillPhone,
        customerEmail: prefillEmail,
      );

      if (paymentOrder.orderId.isNotEmpty) {
        orderId = paymentOrder.orderId;
      }
      if (paymentOrder.keyId.isNotEmpty) {
        keyId = paymentOrder.keyId;
      }
      if (paymentOrder.amountInPaise > 0) {
        amountInPaise = paymentOrder.amountInPaise;
      }
    } catch (e) {
      debugPrint('[HiproPaymentService] Backend order creation notice: $e. Falling back to Standard Checkout.');
      // If payment strictly requires backend order (e.g., Quotations requiring cryptographic signature verification),
      // we still fall back to standard checkout so payment can complete, and verification dialog assists support.
    }

    if (!context.mounted) return;

    // 2. Open Razorpay checkout sheet with either server orderId or client standard options
    openCheckout(
      context: context,
      amountInPaise: amountInPaise,
      orderId: orderId,
      keyId: keyId,
      merchantName: merchantName,
      description: description.isNotEmpty ? description : 'Hipro Payment',
      prefillName: prefillName,
      prefillPhone: prefillPhone,
      prefillEmail: prefillEmail,
      onSuccess: onSuccess,
      onError: onError,
      onWallet: onWallet,
    );
  }

  /// Opens Razorpay checkout with the given parameters and clean sanitized prefill.
  void openCheckout({
    required BuildContext context,
    required int amountInPaise,
    String? orderId,
    String? keyId,
    String merchantName = 'Hipro',
    String description = '',
    String prefillName = '',
    String prefillPhone = '',
    String prefillEmail = '',
    required void Function(PaymentSuccessResponse) onSuccess,
    void Function(PaymentFailureResponse)? onError,
    void Function(ExternalWalletResponse)? onWallet,
  }) {
    // Clean up any previous instance and listeners
    dispose();

    if (amountInPaise <= 0) {
      final err = PaymentFailureResponse(
        Razorpay.INVALID_OPTIONS,
        'Amount must be greater than zero.',
        null,
      );
      if (onError != null) {
        onError(err);
      } else {
        _defaultErrorHandler(context, err);
      }
      return;
    }

    _razorpay = Razorpay();

    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, onSuccess);

    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, onError ?? (PaymentFailureResponse res) {
      _defaultErrorHandler(context, res);
    });

    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, onWallet ?? (ExternalWalletResponse res) {
      AppToast.show(context, message: 'Wallet chosen: ${res.walletName}');
    });

    // Robust prefill data sanitization (invalid characters cause Razorpay SDK to fail with INVALID_OPTIONS)
    final Map<String, dynamic> prefill = {};
    String cleanContact = prefillPhone.replaceAll(RegExp(r'\D'), '');
    if (cleanContact.length == 12 && cleanContact.startsWith('91')) {
      cleanContact = cleanContact.substring(2);
    }
    if (cleanContact.length == 10) {
      prefill['contact'] = cleanContact;
    }
    final cleanEmail = prefillEmail.trim();
    if (cleanEmail.contains('@') && cleanEmail.contains('.')) {
      prefill['email'] = cleanEmail;
    }
    final cleanName = prefillName.trim();
    if (cleanName.isNotEmpty) {
      prefill['name'] = cleanName;
    }

    final options = {
      'key': (keyId != null && keyId.trim().isNotEmpty)
          ? keyId.trim()
          : AppConstants.razorpayKeyId,
      'amount': amountInPaise,
      'currency': 'INR',
      if (orderId != null && orderId.trim().isNotEmpty) 'order_id': orderId.trim(),
      'name': merchantName.isNotEmpty ? merchantName : 'Hipro',
      'description': description.isNotEmpty ? description : 'Hipro Payment',
      'timeout': 180,
      'retry': {'enabled': true, 'max_count': 3},
      if (prefill.isNotEmpty) 'prefill': prefill,
      'theme': {
        'color': '#1864E8',
      },
      'external': {
        'wallets': ['paytm'],
      },
    };

    try {
      _razorpay!.open(options);
    } catch (e) {
      debugPrint('[HiproPaymentService] Razorpay open failed: $e');
      final err = PaymentFailureResponse(
        Razorpay.INVALID_OPTIONS,
        'Failed to open payment gateway: $e',
        null,
      );
      if (onError != null) {
        onError(err);
      } else {
        AppToast.show(context, message: 'Failed to open payment gateway: $e', isError: true);
      }
    }
  }

  /// Default error handler that shows a user-friendly top toast.
  void _defaultErrorHandler(BuildContext context, PaymentFailureResponse response) {
    String err = response.message ?? 'Payment failed or cancelled.';
    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      err = 'Payment cancelled.';
    } else if (response.code == Razorpay.NETWORK_ERROR) {
      err = 'Network error during payment. Please check internet and retry.';
    } else if (response.code == Razorpay.INVALID_OPTIONS) {
      err = 'Invalid payment options: ${response.message ?? 'Check merchant credentials.'}';
    }
    AppToast.show(context, message: err, isError: true);
  }

  /// Cleans up the Razorpay instance and clears listeners. Call from [State.dispose].
  void dispose() {
    try {
      _razorpay?.clear();
    } catch (e) {
      debugPrint('[HiproPaymentService] dispose error: $e');
    }
    _razorpay = null;
  }
}
