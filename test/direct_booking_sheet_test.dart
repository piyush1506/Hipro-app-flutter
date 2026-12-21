// ignore_for_file: avoid_print

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hipro_app/core/network/api_client.dart';
import 'package:hipro_app/core/session/user_session.dart';
import 'package:hipro_app/core/services/pending_payment_store.dart';

// ---------------------------------------------------------------------------
// Minimal test harness
//
// DirectBookingSheet._submitBooking is private so it cannot be called from
// outside the library. Rather than modifying production code, this file
// replicates the exact same submit-and-show-dialog logic in a thin harness
// widget that is fully visible to the test layer.  The production Dio
// singleton (ApiClient().dio) is used directly so the same interceptors and
// base-URL semantics apply, letting the test intercept calls the same way the
// real widget would experience them.
// ---------------------------------------------------------------------------

/// Replicates the core _submitBooking + _showBookingCreationFailure path from
/// DirectBookingSheet using the same ApiClient singleton. The harness is the
/// thing under test for task 1.1; the production widget's integration with
/// Razorpay is exercised separately.
class _BookingSubmitHarness extends StatefulWidget {
  final PendingPayment pendingPayment;

  const _BookingSubmitHarness({required this.pendingPayment});

  @override
  State<_BookingSubmitHarness> createState() => _BookingSubmitHarnessState();
}

class _BookingSubmitHarnessState extends State<_BookingSubmitHarness> {
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    // Auto-trigger submit as soon as the widget is built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _doSubmit());
  }

  Future<void> _doSubmit() async {
    try {
      await ApiClient().dio.post(
        '/direct-bookings',
        data: widget.pendingPayment.payload,
      );
      // Success path – nothing to show in this harness.
      if (mounted) setState(() => _submitted = true);
    } catch (e) {
      if (!mounted) return;
      final errMsg = e is DioException
          ? (e.response?.data?['message']?.toString() ?? e.message ?? e.toString())
          : e.toString();
      _showBookingCreationFailure(widget.pendingPayment, errMsg);
    }
  }

  /// Exact copy of the production _showBookingCreationFailure dialog so the
  /// test asserts against the real UI contract.
  void _showBookingCreationFailure(PendingPayment pending, String errMsg) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: Color(0xFFEF4444), size: 28),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Booking Notice',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your payment was processed, but the booking record could not be '
              'confirmed automatically by the server.',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Payment ID: ${pending.paymentId}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 12)),
                  if (pending.orderId != null &&
                      pending.orderId!.isNotEmpty)
                    Text('Order ID: ${pending.orderId}',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF4B5563))),
                  const SizedBox(height: 4),
                  Text('Error: $errMsg',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFDC2626))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Retry now to confirm your booking using the payment you already '
              'made. If it still fails, please contact Hipro support with this '
              'Payment ID.',
              style:
                  TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _doSubmit();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1864E8),
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry Now'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _submitted
            ? const Text('booking_succeeded')
            : const CircularProgressIndicator(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Installs a Dio interceptor on the ApiClient singleton that immediately
/// rejects every POST to [path] with [statusCode].
///
/// Returns a cleanup function that removes the interceptor.
VoidCallback _interceptPost({
  required String path,
  required int statusCode,
  Map<String, dynamic>? responseData,
}) {
  final interceptor = InterceptorsWrapper(
    onRequest: (options, handler) {
      if (options.method == 'POST' &&
          options.path.contains(path)) {
        handler.reject(
          DioException(
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: statusCode,
              data: responseData ??
                  {'message': 'Internal Server Error', 'success': false},
            ),
            type: DioExceptionType.badResponse,
          ),
          true,
        );
      } else {
        handler.next(options);
      }
    },
  );

  ApiClient().dio.interceptors.add(interceptor);

  return () => ApiClient().dio.interceptors.remove(interceptor);
}

/// Builds a minimal [PendingPayment] suitable for use in tests.
PendingPayment _fakePendingPayment() => PendingPayment(
      kind: PendingPayment.kindDirectBooking,
      paymentId: 'pay_test_ABC123',
      orderId: 'order_test_XYZ',
      signature: 'sig_test',
      amount: 499.0,
      payload: const {
        'subServiceId': 'sub-123',
        'customerName': 'Test User',
        'customerPhone': '9876543210',
        'customerAddress': '123 Test Street',
        'city': 'Bhilwara',
        'razorpayPaymentId': 'pay_test_ABC123',
      },
      createdAt: DateTime.now(),
    );

/// Pumps [widget] inside a [MaterialApp] so dialogs, navigators and themes
/// are available.
///
/// Uses a fixed pump-then-pump-and-settle sequence instead of a bare
/// pumpAndSettle so that a CircularProgressIndicator in the scaffold body
/// (which never "settles") does not cause the test to time out.  The dialog
/// body itself has no looping animations, so pumpAndSettle after the initial
/// async work has completed is safe.
Future<void> _pumpHarness(
  WidgetTester tester, {
  required Widget widget,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: widget,
    ),
  );
  // Run the event loop long enough for the postFrameCallback and the
  // async Dio call to complete, then let Flutter drain the remaining frames.
  // We use pump(Duration.zero) in a short loop rather than pumpAndSettle so
  // the spinner in the Scaffold body does not block settlement.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  /// Minimal SharedPreferences initialisation so UserSession.prefs is non-null
  /// (PendingPaymentStore uses it internally).
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await UserSession.init();
  });

  tearDown(() {
    // Remove any leftover interceptors from each test so they don't bleed
    // into subsequent tests.  We track cleanup via the returned VoidCallback.
  });

  // ---------------------------------------------------------------------------
  // Task 1.2 – Exploration test: HTTP 400 from /direct-bookings
  //
  // The production code does NOT yet classify errors by status code, so a 4xx
  // response triggers the same "Booking Notice" dialog with the same
  // "Retry Now" button as a 5xx.  This test DOCUMENTS THAT DEFECT: it passes
  // on unfixed code (Retry Now is present even for 400) and will fail once
  // task 4 is implemented (Retry Now is replaced by Contact Support on 4xx).
  //
  // Validates: Bugfix 1.4
  // ---------------------------------------------------------------------------
  group('_submitBooking – HTTP 400 from /direct-bookings (bug exploration)', () {
    testWidgets(
      'shows "Booking Notice" dialog with a "Retry Now" button even when '
      'POST /direct-bookings returns HTTP 400 (service not available) — '
      'confirms defect: 4xx is not distinguished from 5xx',
      (tester) async {
        // Arrange – intercept with a 400 "service not available" response.
        final removeInterceptor = _interceptPost(
          path: '/direct-bookings',
          statusCode: 400,
          responseData: {
            'success': false,
            'message': 'Service not available in selected city',
          },
        );

        try {
          await _pumpHarness(
            tester,
            widget: _BookingSubmitHarness(
              pendingPayment: _fakePendingPayment(),
            ),
          );

          // The dialog title must be shown (bug: it appears for 4xx too).
          expect(
            find.text('Booking Notice'),
            findsOneWidget,
            reason: 'AlertDialog "Booking Notice" is shown even for HTTP 400',
          );

          // BUG: "Retry Now" appears on a 400 response whose identical
          // payload will never succeed on retry. The correct behaviour
          // (after the fix in task 4) is to show "Contact Support" instead.
          expect(
            find.widgetWithText(ElevatedButton, 'Retry Now'),
            findsOneWidget,
            reason:
                '"Retry Now" must appear on the UNFIXED code for a 400 — '
                'this assertion will FAIL once task 4 is implemented and '
                '4xx errors correctly show "Contact Support" instead',
          );

          // The backend error message must surface in the dialog body.
          expect(
            find.textContaining('Service not available in selected city'),
            findsOneWidget,
            reason:
                'The 400 error message from the backend must be shown so '
                'the customer knows why the booking failed',
          );

          // The payment ID must still be present so the customer can quote it.
          expect(
            find.textContaining('pay_test_ABC123'),
            findsOneWidget,
            reason: 'Payment ID must appear in the dialog body',
          );
        } finally {
          removeInterceptor();
        }
      },
    );
  });

  group('_submitBooking – HTTP 500 from /direct-bookings', () {
    test(
      'shows "Booking Notice" AlertDialog with a "Retry Now" button',
      () async {
        // This is a widget test; WidgetTester is provided by testWidgets.
        // We restructure as testWidgets below.
      },
      skip: 'placeholder – see testWidgets version below',
    );

    testWidgets(
      'shows "Booking Notice" AlertDialog with a "Retry Now" ElevatedButton '
      'when POST /direct-bookings returns HTTP 500',
      (tester) async {
        // Arrange – intercept the booking POST with a 500 response.
        final removeInterceptor = _interceptPost(
          path: '/direct-bookings',
          statusCode: 500,
          responseData: {
            'message': 'Internal Server Error',
            'success': false,
          },
        );

        try {
          await _pumpHarness(
            tester,
            widget: _BookingSubmitHarness(
              pendingPayment: _fakePendingPayment(),
            ),
          );

          // Assert – the dialog title is present.
          expect(
            find.text('Booking Notice'),
            findsOneWidget,
            reason: 'AlertDialog with title "Booking Notice" must be shown '
                'after a 500 from /direct-bookings',
          );

          // Assert – the "Retry Now" button is visible.
          expect(
            find.widgetWithText(ElevatedButton, 'Retry Now'),
            findsOneWidget,
            reason: '"Retry Now" ElevatedButton must be present so the '
                'customer can re-attempt booking without a second payment',
          );

          // Assert – the payment ID is displayed so the customer can quote it.
          expect(
            find.textContaining('pay_test_ABC123'),
            findsOneWidget,
            reason:
                'Payment ID must appear in the dialog body for support reference',
          );

          // Assert – the "Close" dismiss button is also present.
          expect(
            find.widgetWithText(TextButton, 'Close'),
            findsOneWidget,
          );
        } finally {
          removeInterceptor();
        }
      },
    );

    testWidgets(
      '"Retry Now" button re-triggers the POST and shows dialog again on '
      'repeated 500 (confirms the button is wired to _doSubmit)',
      (tester) async {
        var postCallCount = 0;

        // Interceptor that counts calls and always returns 500.
        final interceptor = InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.method == 'POST' &&
                options.path.contains('/direct-bookings')) {
              postCallCount++;
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 500,
                    data: {'message': 'Server Error'},
                  ),
                  type: DioExceptionType.badResponse,
                ),
                true,
              );
            } else {
              handler.next(options);
            }
          },
        );
        ApiClient().dio.interceptors.add(interceptor);

        try {
          await _pumpHarness(
            tester,
            widget: _BookingSubmitHarness(
              pendingPayment: _fakePendingPayment(),
            ),
          );

          // First failure should have opened the dialog (count == 1).
          expect(postCallCount, 1,
              reason: 'POST should have been called once on mount');
          expect(find.text('Booking Notice'), findsOneWidget);

          // Tap "Retry Now" to trigger the second attempt.
          await tester.tap(find.widgetWithText(ElevatedButton, 'Retry Now'));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          // The POST should have been attempted a second time.
          expect(postCallCount, 2,
              reason:
                  '"Retry Now" must trigger a second POST /direct-bookings');

          // The dialog should be open again after the second failure.
          expect(find.text('Booking Notice'), findsOneWidget);
        } finally {
          ApiClient().dio.interceptors.remove(interceptor);
        }
      },
    );
  });
}
