import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthService {
  static const String _serverClientId =
      '157839274391-940irqusibld8nq0rd9fcslmjn57tefq.apps.googleusercontent.com';

  // Singleton initialization guard: GoogleSignIn.instance must only be
  // initialized once per app lifecycle.
  static bool _isInitialized = false;
  static Future<void>? _initFuture;

  Future<void> _initIfNeeded() async {
    if (_isInitialized) return;
    _initFuture ??= GoogleSignIn.instance
        .initialize(serverClientId: _serverClientId)
        .then((_) {
          _isInitialized = true;
        })
        .catchError((Object err) {
          _initFuture = null;
          throw err;
        });
    await _initFuture;
  }

  Future<GoogleSignInAccount?> signWithGoogle(BuildContext context) async {
    try {
      await _initIfNeeded();
      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate(scopeHint: const ['email', 'profile']);
      return account;
    } catch (error) {
      final errStr = error.toString().toLowerCase();

      // User cancelled sign-in prompt — silently dismiss without error.
      if (errStr.contains('cancel') ||
          errStr.contains('[16]') ||
          (error is GoogleSignInException &&
              error.code == GoogleSignInExceptionCode.canceled)) {
        debugPrint('[GoogleAuth] Sign-In cancelled by user.');
        return null;
      }

      if (error is GoogleSignInException) {
        debugPrint(
          '[GoogleAuth] GoogleSignInException code=${error.code} '
          'description=${error.description} details=${error.details}',
        );
      } else {
        debugPrint('[GoogleAuth] Unexpected sign-in error: $error');
      }

      if (context.mounted) {
        String friendlyMessage =
            'Google Sign-In was unsuccessful. Please try again.';

        if (errStr.contains('network') ||
            errStr.contains('socket') ||
            errStr.contains('host lookup')) {
          friendlyMessage =
              'Network error. Please check your internet connection.';
        } else if (error is GoogleSignInException &&
            (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
                error.code ==
                    GoogleSignInExceptionCode.providerConfigurationError)) {
          friendlyMessage =
              'Google Sign-In configuration error. Ensure this build SHA-1 is added in Firebase Console.';
        } else if (errStr.contains('10:') ||
            errStr.contains('developer_error') ||
            errStr.contains('sha')) {
          friendlyMessage =
              'Google Sign-In SHA-1 mismatch. Add this device/build SHA-1 fingerprint to Firebase Console.';
        } else if (errStr.contains('no credential') ||
            errStr.contains('no account')) {
          friendlyMessage =
              'No Google account found on this device. Please add one in Settings.';
        }

        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyMessage),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    return null;
  }

  Future<void> signOut() async {
    await _initIfNeeded();
    await GoogleSignIn.instance.signOut();
  }
}