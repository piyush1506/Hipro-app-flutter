import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'config/constants/app_constants.dart';
import 'config/theme/app_theme.dart';
import 'core/services/push_notification_service.dart';
import 'core/session/user_session.dart';
import 'core/state/app_state.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/select_location_screen.dart';
import 'features/navigation/main_nav_screen.dart';

final AppState appState = AppState();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appState.setNavigatorKey(navigatorKey);

  // Balanced image cache to prevent memory bloat and garbage collection stalls
  PaintingBinding.instance.imageCache.maximumSize = 250;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 * 1024 * 1024;

  // Initialize Firebase and local UserSession in parallel for fastest possible boot
  await Future.wait([
    _initFirebase(),
    UserSession.init().catchError((e) {
      debugPrint('UserSession init error: $e');
    }),
  ]);

  // Launch the app immediately without waiting for any network calls!
  runApp(const Hipro());

  // Initialize notifications asynchronously in background without blocking startup
  PushNotificationService().initialize(
    navigatorKey: navigatorKey,
    appState: appState,
  ).catchError((e) {
    debugPrint('PushNotificationService init error: $e');
  });
}

Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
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
