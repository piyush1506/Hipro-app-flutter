import 'package:flutter/material.dart';

import 'config/constants/app_constants.dart';
import 'config/theme/app_theme.dart';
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
    await UserSession.init();
    await FibAuthService.instance.ensureLoaded();
  } catch (e) {
    debugPrint('Session init error: $e');
  }

  runApp(const Hipro());

  // Firebase and push notifications are not needed to render the first frame.
  // Start them only after Flutter has painted so they can never delay startup.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    PushNotificationService().initialize(
      navigatorKey: navigatorKey,
      appState: appState,
    ).catchError((e) {
      debugPrint('PushNotificationService init error: $e');
    });
  });
}

class Hipro extends StatelessWidget {
  const Hipro({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: AppConstants.appName,
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,
      debugShowCheckedModeBanner: false,
      home: _resolveInitialScreen(),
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
