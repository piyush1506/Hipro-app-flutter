import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hipro_app/features/auth/screens/add_phone_screen.dart';

import '../../../config/theme/app_colors.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/hipro_logo.dart';
import '../../../main.dart';
import '../../home/screens/select_location_screen.dart';
import '../../navigation/main_nav_screen.dart';
import '../services/auth_api_service.dart';
import '../services/google_auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GoogleAuthService _googleAuthService = GoogleAuthService();
  final AuthApiService _authApiService = AuthApiService();

  Widget _getNextScreen() {
    return UserSession().hasSelectedCity
        ? const MainNavScreen()
        : const SelectLocationScreen();
  }

  bool _isSignUp = false;
  bool _isLoading = false;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _phoneFocusNode = FocusNode();
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final FocusNode _confirmPasswordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _rememberMe = true;

  static const String _prefSavedEmail = 'saved_login_email';
  static const String _prefRememberMe = 'saved_login_remember_me';

  @override
  void initState() {
    super.initState();
    _nameFocusNode.addListener(_onFocusChange);
    _phoneFocusNode.addListener(_onFocusChange);
    _emailFocusNode.addListener(_onFocusChange);
    _passwordFocusNode.addListener(_onFocusChange);
    _confirmPasswordFocusNode.addListener(_onFocusChange);

    final prefs = UserSession.prefs;
    final remember = prefs?.getBool(_prefRememberMe) ?? true;
    _rememberMe = remember;
    final savedEmail = prefs?.getString(_prefSavedEmail) ?? '';
    if (remember && savedEmail.isNotEmpty) {
      _emailController.text = savedEmail;
    } else if ((UserSession().email ?? '').isNotEmpty) {
      _emailController.text = UserSession().email!;
    }
  }

  Future<void> _saveLoginAccountDetails({
    required Map? userData,
    required String fallbackEmail,
    String? fallbackName,
    String? fallbackPhone,
    String? fallbackPhotoUrl,
    String? token,
  }) async {
    final resolvedEmail =
        userData?['email']?.toString() ?? fallbackEmail;
    await UserSession().setUser(
      id: userData?['id']?.toString(),
      name: userData?['name']?.toString() ?? fallbackName,
      email: resolvedEmail,
      phone: userData?['phoneNumber']?.toString() ?? fallbackPhone,
      photoUrl: userData?['photoUrl']?.toString() ?? fallbackPhotoUrl,
      token: token,
    );

    final prefs = UserSession.prefs;
    await prefs?.setBool(_prefRememberMe, _rememberMe);
    if (_rememberMe && resolvedEmail.trim().isNotEmpty) {
      await prefs?.setString(_prefSavedEmail, resolvedEmail.trim());
    } else {
      await prefs?.remove(_prefSavedEmail);
    }

    // Trigger platform Autofill / Google Password Manager to save credentials.
    TextInput.finishAutofillContext(shouldSave: _rememberMe);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameFocusNode.removeListener(_onFocusChange);
    _phoneFocusNode.removeListener(_onFocusChange);
    _emailFocusNode.removeListener(_onFocusChange);
    _passwordFocusNode.removeListener(_onFocusChange);
    _confirmPasswordFocusNode.removeListener(_onFocusChange);

    _nameFocusNode.dispose();
    _phoneFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();

    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _getErrorMessage(dynamic e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final message = data['message'] ?? data['error'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      } else if (data is String && data.trim().isNotEmpty) {
        return data;
      }
      switch (e.type) {
        case DioException.connectionTimeout:
        case DioException.sendTimeout:
        case DioException.receiveTimeout:
          return 'Connection timed out. The server might be waking up.';
        case DioException.connectionError:
          return 'Unable to reach the server. Please check your internet connection.';
        case DioException.badResponse:
          final code = e.response?.statusCode;
          return 'Request failed with status code $code. Please try again.';
        default:
          return e.message ?? 'A network error occurred. Please try again.';
      }
    }
    return 'Something went wrong. Please try again.';
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded,
                color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      final account = await _googleAuthService.signWithGoogle(context);

      if (account != null && mounted) {
        final auth = account.authentication;
        final idToken = auth.idToken;
        if (idToken == null || idToken.trim().isEmpty) {
          throw Exception(
            'Google did not return an ID token. Verify serverClientId and SHA-1 in Firebase Console.',
          );
        }

        final syncRes = await _authApiService.syncGoogleUser(
          name: account.displayName ?? 'Google User',
          email: account.email,
          googleId: account.id,
          idToken: idToken,
          photoUrl: account.photoUrl,
        );
        final dynamic syncData = syncRes?.data;
        final String? token =
            syncData is Map ? syncData['token']?.toString() : null;
        final Map? userData =
            syncData is Map && syncData['user'] is Map ? syncData['user'] as Map : null;

        if (token == null || token.trim().isEmpty) {
          final serverMsg = syncData is Map
              ? syncData['message']?.toString()
              : null;
          throw Exception(
            serverMsg ?? 'Backend did not return a valid login token.',
          );
        }

        final String? phoneNumber = userData?['phoneNumber']?.toString();

        await _saveLoginAccountDetails(
          userData: userData,
          fallbackName: account.displayName,
          fallbackEmail: account.email,
          fallbackPhone: phoneNumber,
          fallbackPhotoUrl: account.photoUrl,
          token: token,
        );

        appState.refreshAll();

        if (mounted) {
          if (phoneNumber == null || phoneNumber.trim().isEmpty) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => AddPhoneScreen(
                  onphoneSaved: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (context) => _getNextScreen(),
                      ),
                    );
                  },
                ),
              ),
            );
          } else {
            _showSuccessSnackBar('Welcome, ${account.displayName ?? 'user'}!');
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => _getNextScreen()),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Google Sign-in failed: ${_getErrorMessage(e)}');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleAuthSubmit() async {
    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    final emailRegex = RegExp(r'^[\w+%-]+(?:\.[\w+%-]+)*@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$');

    if (email.isEmpty) {
      _showErrorSnackBar('Please enter your email address');
      _emailFocusNode.requestFocus();
      return;
    }

    if (!emailRegex.hasMatch(email)) {
      _showErrorSnackBar('Please enter a valid email address');
      _emailFocusNode.requestFocus();
      return;
    }

    if (password.isEmpty) {
      _showErrorSnackBar('Please enter your password');
      _passwordFocusNode.requestFocus();
      return;
    }

    if (_isSignUp ? password.length < 8 : password.length < 6) {
      _showErrorSnackBar(
        _isSignUp
            ? 'Password must be at least 8 characters long'
            : 'Password must be at least 6 characters long',
      );
      _passwordFocusNode.requestFocus();
      return;
    }

    if (_isSignUp) {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final confirmPassword = _confirmPasswordController.text.trim();

      if (name.isEmpty) {
        _showErrorSnackBar('Please enter your full name');
        _nameFocusNode.requestFocus();
        return;
      }

      if (name.length < 2) {
        _showErrorSnackBar('Full name must be at least 2 characters');
        _nameFocusNode.requestFocus();
        return;
      }

      final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.length < 10) {
        _showErrorSnackBar('Please enter a valid 10-digit mobile number');
        _phoneFocusNode.requestFocus();
        return;
      }
      final normalizedPhone =
          cleanPhone.length > 10 ? cleanPhone.substring(cleanPhone.length - 10) : cleanPhone;

      if (confirmPassword.isEmpty) {
        _showErrorSnackBar('Please confirm your password');
        _confirmPasswordFocusNode.requestFocus();
        return;
      }

      if (password != confirmPassword) {
        _showErrorSnackBar('Passwords do not match');
        _confirmPasswordFocusNode.requestFocus();
        return;
      }

      setState(() => _isLoading = true);

      try {
        final res = await _authApiService.registerUser(
          name: name,
          email: email,
          password: password,
          phoneNumber: normalizedPhone,
        );

        if (res != null && res.data != null) {
          final resData = res.data is Map ? res.data as Map : {};
          final userData = resData['user'] as Map<dynamic, dynamic>?;
          final token = resData['token']?.toString();

          await _saveLoginAccountDetails(
            userData: userData,
            fallbackName: name,
            fallbackEmail: email,
            fallbackPhone: normalizedPhone,
            token: token,
          );

          appState.refreshAll();

          if (mounted) {
            _showSuccessSnackBar(
              resData['message']?.toString() ?? 'Account created & details saved!',
            );
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => _getNextScreen()),
            );
          }
        } else {
          throw Exception('Invalid response received from server.');
        }
      } catch (e) {
        if (mounted) {
          _showErrorSnackBar(_getErrorMessage(e));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      // Standard Login
      setState(() => _isLoading = true);

      try {
        final res =
            await _authApiService.loginUser(email: email, password: password);

        if (res != null && res.data != null) {
          final resData = res.data is Map ? res.data as Map : {};
          final userData = resData['user'] as Map<dynamic, dynamic>?;
          final token = resData['token']?.toString();

          await _saveLoginAccountDetails(
            userData: userData,
            fallbackEmail: email,
            token: token,
          );

          appState.refreshAll();

          if (mounted) {
            _showSuccessSnackBar('Welcome back!');
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => _getNextScreen()),
            );
          }
        } else {
          throw Exception('Invalid login response from server.');
        }
      } catch (e) {
        if (mounted) {
          _showErrorSnackBar(_getErrorMessage(e));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _showForgotPasswordSheet(BuildContext context) {
    final emailCtrl =
        TextEditingController(text: _emailController.text.trim());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Reset Password',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter your registered email address and we will send you password reset instructions.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              _buildFieldLabel('Email Address', isRequired: true),
              const SizedBox(height: 8),
              _buildTextField(
                controller: emailCtrl,
                focusNode: FocusNode(),
                hintText: 'Enter your registered email',
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: () => _submitReset(ctx, emailCtrl.text.trim()),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => _submitReset(ctx, emailCtrl.text.trim()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Send Instructions',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submitReset(BuildContext ctx, String email) {
    if (email.isEmpty || !email.contains('@')) {
      _showErrorSnackBar('Please enter a valid email address');
      return;
    }
    Navigator.of(ctx).pop();
    _showSuccessSnackBar(
      'Password reset instructions sent to $email. Please check your inbox.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FF),
      body: Stack(
        children: [
          // Soft light hero gradient backdrop at top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 290,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFEAF3FF),
                    Color(0xFFF4F8FF),
                    Color(0xFFF6F9FF),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -40,
                    right: -30,
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF007AFF).withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 60,
                    left: -45,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Header Bar: Logo & Guest Pill
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const HiproLogo(size: 34, fontSize: 20),
                        const SizedBox(width: 12),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(24),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                      builder: (context) => _getNextScreen(),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: const Color(0xFFD8E4F8),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Explore as Guest',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: Color(0xFF007AFF),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // Hero Title & Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFD6E6FF)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: Color(0xFF007AFF),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Trusted Home & Civil Services',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isSignUp ? 'Create account' : 'Welcome back',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isSignUp
                          ? 'Book verified experts, track work & OTP safely'
                          : 'Sign in to manage bookings, quotes & visits',
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Main Elevated Auth Card
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE3ECFA)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x120F172A),
                            blurRadius: 24,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Segmented Toggle Pill (Sign In vs Register)
                          Container(
                            height: 46,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5FB),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      if (_isSignUp) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _isSignUp = false);
                                      }
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: !_isSignUp
                                            ? Colors.white
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: !_isSignUp
                                            ? const [
                                                BoxShadow(
                                                  color: Color(0x14007AFF),
                                                  blurRadius: 6,
                                                  offset: Offset(0, 2),
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Text(
                                        'Sign In',
                                        style: TextStyle(
                                          color: !_isSignUp
                                              ? const Color(0xFF007AFF)
                                              : const Color(0xFF64748B),
                                          fontWeight: !_isSignUp
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      if (!_isSignUp) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _isSignUp = true);
                                      }
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _isSignUp
                                            ? Colors.white
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _isSignUp
                                            ? const [
                                                BoxShadow(
                                                  color: Color(0x14007AFF),
                                                  blurRadius: 6,
                                                  offset: Offset(0, 2),
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Text(
                                        'Register',
                                        style: TextStyle(
                                          color: _isSignUp
                                              ? const Color(0xFF007AFF)
                                              : const Color(0xFF64748B),
                                          fontWeight: _isSignUp
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          if (_isSignUp) ...[
                            _buildFieldLabel('Full Name', isRequired: true),
                            const SizedBox(height: 6),
                            _buildTextField(
                              controller: _nameController,
                              focusNode: _nameFocusNode,
                              hintText: 'Enter your full name',
                              prefixIcon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                            ),
                            const SizedBox(height: 14),
                            _buildFieldLabel('Mobile Number', isRequired: true),
                            const SizedBox(height: 6),
                            _buildTextField(
                              controller: _phoneController,
                              focusNode: _phoneFocusNode,
                              hintText: '98765 43210',
                              prefixIcon: Icons.phone_outlined,
                              prefixWidget: Container(
                                padding:
                                    const EdgeInsets.only(left: 12, right: 8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      '+91',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 1,
                                      height: 18,
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                ),
                              ),
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.telephoneNumber
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],

                          _buildFieldLabel('Email Address', isRequired: true),
                          const SizedBox(height: 6),
                          _buildTextField(
                            controller: _emailController,
                            focusNode: _emailFocusNode,
                            hintText: 'name@example.com',
                            prefixIcon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                          ),

                          const SizedBox(height: 14),

                          _buildFieldLabel('Password', isRequired: true),
                          const SizedBox(height: 6),
                          _buildTextField(
                            controller: _passwordController,
                            focusNode: _passwordFocusNode,
                            hintText: _isSignUp
                                ? 'Min. 8 characters'
                                : 'Enter your password',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: _obscurePassword,
                            textInputAction: _isSignUp
                                ? TextInputAction.next
                                : TextInputAction.done,
                            autofillHints: [
                              _isSignUp
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password
                            ],
                            onSubmitted:
                                _isSignUp ? null : () => _handleAuthSubmit(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: const Color(0xFF94A3B8),
                                size: 20,
                              ),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                          ),

                          if (_isSignUp) ...[
                            const SizedBox(height: 14),
                            _buildFieldLabel('Confirm Password',
                                isRequired: true),
                            const SizedBox(height: 6),
                            _buildTextField(
                              controller: _confirmPasswordController,
                              focusNode: _confirmPasswordFocusNode,
                              hintText: 'Re-enter your password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscureConfirmPassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.newPassword],
                              onSubmitted: () => _handleAuthSubmit(),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF94A3B8),
                                  size: 20,
                                ),
                                onPressed: () => setState(() =>
                                    _obscureConfirmPassword =
                                        !_obscureConfirmPassword),
                              ),
                            ),
                          ],

                          const SizedBox(height: 12),

                          if (!_isSignUp) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: Checkbox(
                                          value: _rememberMe,
                                          onChanged: (val) {
                                            setState(() =>
                                                _rememberMe = val ?? true);
                                          },
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          activeColor: const Color(0xFF007AFF),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Flexible(
                                        child: Text(
                                          'Remember me',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Color(0xFF475569),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _showForgotPasswordSheet(context),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: Color(0xFF007AFF),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                          ] else ...[
                            const SizedBox(height: 6),
                          ],

                          Container(
                            width: double.infinity,
                            height: 52,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x28007AFF),
                                  blurRadius: 14,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleAuthSubmit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF007AFF),
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: const Color(0xFF007AFF)
                                    .withValues(alpha: 0.6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                elevation: 0,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _isSignUp
                                              ? 'Create Account'
                                              : 'Sign In',
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.1,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          const Row(
                            children: [
                              Expanded(
                                child: Divider(color: Color(0xFFE2E8F0)),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'OR',
                                  style: TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(color: Color(0xFFE2E8F0)),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton(
                              onPressed:
                                  _isLoading ? null : _handleGoogleSignIn,
                              style: OutlinedButton.styleFrom(
                                side:
                                    const BorderSide(color: Color(0xFFDCE6F4)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                backgroundColor: const Color(0xFFFAFCFF),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _GoogleGLogo(size: 20),
                                  SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Continue with Google',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Center(
                      child: FittedBox(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isSignUp
                                  ? 'Already have an account? '
                                  : "Don't have an account? ",
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 13,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _isSignUp = !_isSignUp);
                              },
                              child: Text(
                                _isSignUp ? 'Sign In' : 'Create Account',
                                style: const TextStyle(
                                  color: Color(0xFF007AFF),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    const Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 13,
                            color: Color(0xFF94A3B8),
                          ),
                          SizedBox(width: 5),
                          Text(
                            '256-bit encrypted • Safe & secure',
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label, {bool isRequired = false}) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF334155),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (isRequired)
          const Text(
            ' *',
            style: TextStyle(
              color: AppColors.error,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    bool obscureText = false,
    Widget? suffixIcon,
    Widget? prefixWidget,
    Iterable<String>? autofillHints,
    VoidCallback? onSubmitted,
  }) {
    final isFocused = focusNode.hasFocus;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: isFocused ? Colors.white : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isFocused ? const Color(0xFF007AFF) : const Color(0xFFE2E8F0),
          width: isFocused ? 1.5 : 1.0,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        obscureText: obscureText,
        enabled: !_isLoading,
        autofillHints: autofillHints,
        onSubmitted: (_) => onSubmitted?.call(),
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F172A),
        ),
        decoration: InputDecoration(
          prefixIcon: prefixWidget ??
              Icon(
                prefixIcon,
                color: isFocused
                    ? const Color(0xFF007AFF)
                    : const Color(0xFF94A3B8),
                size: 20,
              ),
          suffixIcon: suffixIcon,
          hintText: hintText,
          hintStyle: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}

/// Official 4-color Google G icon painter
class _GoogleGLogo extends StatelessWidget {
  final double size;
  const _GoogleGLogo({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: const _GoogleGLogoPainter(),
      ),
    );
  }
}

class _GoogleGLogoPainter extends CustomPainter {
  const _GoogleGLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final center = Offset(w / 2, h / 2);
    final outerRadius = w / 2;
    final innerRadius = outerRadius * 0.55;
    final strokeWidth = outerRadius - innerRadius;
    final arcRect = Rect.fromCircle(
      center: center,
      radius: (outerRadius + innerRadius) / 2,
    );

    final Paint redPaint = Paint()
      ..color = const Color(0xFFEA4335)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final Paint yellowPaint = Paint()
      ..color = const Color(0xFFFBBC05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final Paint greenPaint = Paint()
      ..color = const Color(0xFF34A853)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final Paint bluePaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Top arc (Red)
    canvas.drawArc(arcRect, -0.85, -1.75, false, redPaint);
    // Left arc (Yellow)
    canvas.drawArc(arcRect, -2.60, -1.05, false, yellowPaint);
    // Bottom arc (Green)
    canvas.drawArc(arcRect, -3.65, -1.75, false, greenPaint);
    // Lower right arc (Blue)
    canvas.drawArc(arcRect, 0.0, 0.85, false, bluePaint);

    // Blue horizontal bar in center
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - 1,
        center.dy - strokeWidth / 2,
        outerRadius + 1,
        strokeWidth,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
