import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config/constants/app_constants.dart';
import 'config/theme/app_theme.dart';
import 'core/i18n/app_translations.dart';
import 'core/network/api_client.dart';
import 'core/services/pending_payment_recovery.dart';
import 'core/services/pending_payment_store.dart';
import 'core/services/push_notification_service.dart';
import 'core/session/user_session.dart';
import 'core/state/app_state.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/select_location_screen.dart';
import 'features/navigation/main_nav_screen.dart';
import 'features/platform/data/fib_auth_service.dart';

final AppState appState = AppState();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appState.setNavigatorKey(navigatorKey);

  // Balanced image cache to prevent memory bloat and garbage collection stalls
  PaintingBinding.instance.imageCache.maximumSize = 250;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 * 1024 * 1024;

  // Only the local session is needed to choose the first screen. This is a
  // small disk read and avoids keeping the native splash up for Firebase.
  try {
    // Independent disk reads: run concurrently instead of serially so the
    // native splash is dismissed as early as possible.
    await Future.wait<void>([
      UserSession.init(),
      FibAuthService.instance.ensureLoaded(),
      AppTranslations.init(), // Initialize language preference
    ]);
  } catch (e) {
    debugPrint('Session init error: $e');
  }

  // A rejected token must end the session instead of leaving the app in a
  // state where every request fails silently.
  ApiClient.onSessionExpired = _handleSessionExpired;

  runApp(const Hipro());

  // Firebase and push notifications are not needed to render the first frame.
  // Start them only after Flutter has painted so they can never delay startup.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    PushNotificationService()
        .initialize(navigatorKey: navigatorKey, appState: appState)
        .catchError((e) {
          debugPrint('PushNotificationService init error: $e');
        });
    _offerPendingPaymentRecovery();
  });
}

/// Drops the dead session and sends the customer back to the login screen.
Future<void> _handleSessionExpired() async {
  await UserSession().clear();
  final navigator = navigatorKey.currentState;
  if (navigator == null) return;
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (route) => false,
  );
}

/// After a restart the app may still hold a payment that was captured but
/// whose booking record was never written. Offer to finish that write with
/// the original payment id instead of charging the customer again.
Future<void> _offerPendingPaymentRecovery() async {
  final pending = PendingPaymentStore.load();
  if (pending == null) return;

  final navigator = navigatorKey.currentState;
  if (navigator == null) return;

  final kindLabel = pending.kind == PendingPayment.kindInspection
      ? 'inspection request'
      : 'booking';

  final action = await showDialog<String>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.receipt_long_rounded, color: Color(0xFF1864E8), size: 28),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Payment Pending',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your payment of ₹${pending.amount.toInt()} was received but your $kindLabel could not be confirmed automatically. You have NOT been charged again.',
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Payment ID: ${pending.paymentId}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('dismiss'),
          child: const Text(
            'Contact Support',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop('retry'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1864E8),
            foregroundColor: Colors.white,
          ),
          child: const Text('Retry Now'),
        ),
      ],
    ),
  );

  if (action == 'dismiss') {
    final phoneDigits = AppConstants.supportPhone.replaceAll(RegExp(r'\D'), '');
    final msg = Uri.encodeComponent(
      'Hi Hipro Support, my payment of ₹${pending.amount.toInt()} was captured '
      '(Payment ID: ${pending.paymentId}) but my $kindLabel is pending confirmation.',
    );
    final waUri = Uri.parse('https://wa.me/$phoneDigits?text=$msg');
    try {
      await launchUrl(waUri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    await PendingPaymentStore.clear();
    return;
  }
  if (action != 'retry') return;

  if (!navigator.mounted) return;
  showDialog<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      content: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFF1864E8),
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Confirming your payment...',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
    ),
  );

  final result = await PendingPaymentRecovery.resubmit(pending);
  if (!navigator.mounted) return;
  Navigator.of(navigator.context, rootNavigator: true).pop();

  await showDialog(
    context: navigator.context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(result.success ? 'Confirmed' : 'Still Pending'),
      content: Text(
        result.success
            ? '${result.message}${result.reference != null && result.reference!.isNotEmpty ? '\nReference: ${result.reference}' : ''}'
            : 'We could not confirm your $kindLabel yet: ${result.message}\nPlease contact Hipro support with Payment ID ${pending.paymentId}.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text(
            'Close',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}

class Hipro extends StatelessWidget {
  const Hipro({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, locale, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          locale: locale,
          supportedLocales: AppTranslations.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          title: AppConstants.appName,
          theme: AppTheme.lightTheme,
          themeMode: ThemeMode.light,
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            final currentScale = mediaQuery.textScaler.scale(1.0);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(
                  (currentScale * 1.10).clamp(1.0, 1.35),
                ),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _resolveInitialScreen(),
        );
      },
    );
  }

  Widget _resolveInitialScreen() {
    if (!UserSession().isLoggedIn) {
      return const LoginScreen();
    }
    if (!UserSession().hasSelectedCity) {
      return const SelectLocationScreen();
    }
    return const MainNavScreen();
  }
}
