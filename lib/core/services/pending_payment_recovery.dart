import 'package:dio/dio.dart';

import '../../features/inspections/data/inspection_api_service.dart';
import '../network/api_client.dart';
import 'pending_payment_store.dart';

/// Outcome of a recovery attempt for an interrupted payment.
class PendingPaymentRecoveryResult {
  final bool success;
  final String message;
  final String? reference;

  const PendingPaymentRecoveryResult({
    required this.success,
    required this.message,
    this.reference,
  });
}

/// Re-submits the business record of a payment that the gateway already
/// captured but whose record write never completed (app killed, network
/// dropped). It always reuses the original payment id, so the customer is
/// never charged twice.
class PendingPaymentRecovery {
  static Future<PendingPaymentRecoveryResult> resubmit(
    PendingPayment pending,
  ) async {
    try {
      if (pending.kind == PendingPayment.kindInspection) {
        // The inspection request endpoint does not check the payment, so the
        // gateway must confirm the capture before the request is written.
        // Otherwise a request would be created for a payment that never
        // happened.
        final verification = await _verifyPayment(pending);
        if (!verification.success) {
          return PendingPaymentRecoveryResult(
            success: false,
            message: verification.message,
          );
        }

        final api = InspectionApiService(ApiClient());
        final p = pending.payload;
        final request = await api.submitInspectionRequest(
          categoryId: (p['categoryId'] ?? '').toString(),
          categoryName: (p['categoryName'] ?? '').toString(),
          subServiceName: (p['subServiceName'] ?? '').toString(),
          issueDescription: (p['issueDescription'] ?? '').toString(),
          localPhotoPaths: ((p['photos'] as List<dynamic>?) ?? const [])
              .map((e) => e.toString())
              .toList(),          propertyType: (p['propertyType'] ?? '').toString(),
          address: (p['address'] ?? '').toString(),
          serviceId: p['serviceId']?.toString(),
          subServiceId: p['subServiceId']?.toString(),
          propertySize: p['propertySize']?.toString(),
          location: p['location']?.toString(),
          preferredDate: p['preferredDate']?.toString(),
          preferredTime: p['preferredTime']?.toString(),
          customerName: p['customerName']?.toString(),
          customerPhone: p['customerPhone']?.toString(),
          city: p['city']?.toString(),
          inspectionFee: (p['inspectionFee'] as num?)?.toDouble(),
          razorpayPaymentId: pending.paymentId,
          razorpayOrderId: pending.orderId,
          razorpaySignature: pending.signature,
        );

        await PendingPaymentStore.clear();
        return PendingPaymentRecoveryResult(
          success: true,
          message: 'Your site visit request has been recorded.',
          reference: request.requestNumber,
        );
      }

      // Check if the booking was already recorded on the server (e.g. timeout
      // after server write) before attempting another POST.
      final existingBooking = await _findExistingBooking(pending.paymentId);
      if (existingBooking != null) {
        await PendingPaymentStore.clear();
        return PendingPaymentRecoveryResult(
          success: true,
          message: 'Your booking has been confirmed.',
          reference: existingBooking,
        );
      }

      final res = await ApiClient().dio.post(
        '/direct-bookings',
        data: pending.payload,
      );
      final data = res.data;
      if (res.statusCode == 200 || res.statusCode == 201) {
        await PendingPaymentStore.clear();
        String? bookingNumber;
        if (data is Map) {
          bookingNumber = (data['bookingNumber'] ??
                  (data['booking'] is Map ? data['booking']['bookingNumber'] : null))
              ?.toString();
        }
        return PendingPaymentRecoveryResult(
          success: true,
          message: 'Your booking has been recorded.',
          reference: bookingNumber,
        );
      }

      return PendingPaymentRecoveryResult(
        success: false,
        message: data is Map && data['message'] != null
            ? data['message'].toString()
            : 'The server rejected the request (status ${res.statusCode}).',
      );
    } on DioException catch (e) {
      final serverMessage = e.response?.data is Map
          ? e.response?.data['message']?.toString()
          : null;
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        final verification = await _verifyPayment(pending);
        if (!verification.success) {
          await PendingPaymentStore.clear();
        }
      }
      return PendingPaymentRecoveryResult(
        success: false,
        message: (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage.trim()
            : 'Unable to confirm booking right now. Please try again.',
      );
    } catch (e) {
      return PendingPaymentRecoveryResult(
        success: false,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  static Future<String?> _findExistingBooking(String paymentId) async {
    if (paymentId.trim().isEmpty) return null;
    try {
      final res = await ApiClient().dio.get('/direct-bookings');
      final data = res.data;
      final list = data is Map ? (data['bookings'] ?? data['data']) : data;
      if (list is List) {
        for (final item in list) {
          if (item is Map &&
              item['razorpayPaymentId']?.toString() == paymentId) {
            return item['bookingNumber']?.toString();
          }
        }
      }
    } catch (_) {
      // Non-fatal: fall through to POST /direct-bookings
    }
    return null;
  }

  /// Asks the backend to confirm the captured payment. The check is
  /// idempotent, so it is safe to repeat it after an interrupted attempt.
  static Future<PendingPaymentRecoveryResult> _verifyPayment(
    PendingPayment pending,
  ) async {
    try {
      final res = await ApiClient().dio.post(
        '/payments/verify',
        data: {
          'razorpay_payment_id': pending.paymentId,
          if (pending.orderId != null && pending.orderId!.isNotEmpty)
            'razorpay_order_id': pending.orderId,
          if (pending.signature != null && pending.signature!.isNotEmpty)
            'razorpay_signature': pending.signature,
        },
      );
      final data = res.data;
      if (res.statusCode == 200 && data is Map && data['verified'] == true) {
        return const PendingPaymentRecoveryResult(
          success: true,
          message: 'Payment confirmed by the gateway.',
        );
      }
      return PendingPaymentRecoveryResult(
        success: false,
        message: data is Map && data['message'] != null
            ? data['message'].toString()
            : 'The payment could not be confirmed by the gateway.',
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        // The gateway rejected the payment, so there is nothing to recover.
        // Keeping the record would only ask the customer about it again on
        // every start.
        await PendingPaymentStore.clear();
      }
      final message = e.response?.data is Map
          ? (e.response?.data['message']?.toString() ??
              'The payment could not be confirmed by the gateway.')
          : 'The payment could not be confirmed by the gateway.';
      return PendingPaymentRecoveryResult(
        success: false,
        message: message,
      );
    } catch (e) {
      return PendingPaymentRecoveryResult(
        success: false,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }
}
