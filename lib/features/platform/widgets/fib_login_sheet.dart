import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/session/user_session.dart';
import '../data/fib_auth_service.dart';

/// Shows the FreshInBasket phone-OTP login flow.
///
/// Returns the authenticated session, or null when the customer closes the
/// sheet. FIB tokens are stored separately from the Hipro session.
Future<FibAuthSession?> showFibLoginSheet(
  BuildContext context, {
  String? initialPhone,
  String? initialName,
}) {
  return showModalBottomSheet<FibAuthSession>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        FibLoginSheet(initialPhone: initialPhone, initialName: initialName),
  );
}

enum _FibLoginStep { phone, otp, name }

class FibLoginSheet extends StatefulWidget {
  final String? initialPhone;
  final String? initialName;

  const FibLoginSheet({super.key, this.initialPhone, this.initialName});

  @override
  State<FibLoginSheet> createState() => _FibLoginSheetState();
}

class _FibLoginSheetState extends State<FibLoginSheet> {
  static const Color _green = Color(0xFF2E7D32);

  final FibAuthService _auth = FibAuthService.instance;
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();

  _FibLoginStep _step = _FibLoginStep.phone;
  String? _requestId;
  FibAuthSession? _verifiedSession;
  String? _error;
  bool _loading = false;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _phoneCtrl.text = _digitsOnly(widget.initialPhone ?? '');
    _nameCtrl.text = widget.initialName?.trim() ?? '';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String _digitsOnly(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10) return digits.substring(digits.length - 10);
    return digits;
  }

  Future<void> _sendOtp() async {
    final phone = _digitsOnly(_phoneCtrl.text);
    if (phone.length != 10) {
      setState(() => _error = 'Please enter a valid 10-digit mobile number.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final requestId = await _auth.sendOtp(phone);
      if (!mounted) return;
      setState(() {
        _requestId = requestId;
        _step = _FibLoginStep.otp;
        _loading = false;
        _otpCtrl.clear();
        _startResendTimer();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(e);
      });
    }
  }

  Future<void> _syncAccountDetailsToHiproSession(FibAuthSession? session) async {
    final fibUser = session?.user ?? _auth.user;
    if (fibUser == null) return;
    final cleanPhone = _digitsOnly(
      fibUser.phoneNumber.isNotEmpty ? fibUser.phoneNumber : _phoneCtrl.text,
    );
    final cleanName = fibUser.username.trim().isNotEmpty
        ? fibUser.username.trim()
        : _nameCtrl.text.trim();
    final appSession = UserSession();

    if (cleanPhone.length == 10 &&
        (appSession.phone == null || appSession.phone!.trim().isEmpty)) {
      await appSession.setPhone(cleanPhone);
    }
    if (cleanName.isNotEmpty &&
        (appSession.name == null || appSession.name!.trim().isEmpty)) {
      await appSession.setUser(name: cleanName);
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpCtrl.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'Please enter the 6-digit OTP.');
      return;
    }
    final requestId = _requestId;
    if (requestId == null || requestId.isEmpty) {
      setState(() => _error = 'Please request a new OTP.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = await _auth.verifyOtp(
        phoneNumber: _phoneCtrl.text,
        otpCode: otp,
        requestId: requestId,
      );
      await _syncAccountDetailsToHiproSession(session);
      if (!mounted) return;

      if (session.isNewUser || !session.user.hasName) {
        setState(() {
          _verifiedSession = session;
          _step = _FibLoginStep.name;
          _loading = false;
        });
        return;
      }

      TextInput.finishAutofillContext(shouldSave: true);
      Navigator.of(context).pop(session);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(e);
      });
    }
  }

  Future<void> _saveName() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 3) {
      setState(
        () => _error = 'Please enter your full name (at least 3 letters).',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _auth.updateName(name);
      final latestSession = _auth.session ?? _verifiedSession;
      await _syncAccountDetailsToHiproSession(latestSession);
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: true);
      Navigator.of(context).pop(latestSession);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(e);
      });
    }
  }

  void _startResendTimer() {
    _timer?.cancel();
    _resendSeconds = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendSeconds -= 1;
        if (_resendSeconds <= 0) timer.cancel();
      });
    });
  }

  void _changePhone() {
    _timer?.cancel();
    setState(() {
      _step = _FibLoginStep.phone;
      _requestId = null;
      _otpCtrl.clear();
      _error = null;
      _resendSeconds = 0;
    });
  }

  String _message(Object error) {
    if (error is FibApiException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: _green,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sign in to FreshInBasket',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Sign in with your mobile OTP to place and track orders.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 17,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB91C1C),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_step == _FibLoginStep.phone) ..._buildPhoneStep(),
                if (_step == _FibLoginStep.otp) ..._buildOtpStep(),
                if (_step == _FibLoginStep.name) ..._buildNameStep(),
                const SizedBox(height: 18),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Your mobile number is used only to verify your '
                        'FreshInBasket orders securely via OTP.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF94A3B8),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildPhoneStep() {
    return [
      const Text(
        'Use the mobile number linked to your FreshInBasket account. '
        'A new account is created automatically if you do not have one.',
        style: TextStyle(
          fontSize: 12.5,
          color: Color(0xFF475569),
          height: 1.45,
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Mobile number',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
        ),
      ),
      const SizedBox(height: 7),
      TextField(
        controller: _phoneCtrl,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F172A),
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(10),
        ],
        decoration: _inputDecoration(
          hint: '9876543210',
          prefix: const Padding(
            padding: EdgeInsets.only(left: 14, right: 8),
            child: Text(
              '+91',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ),
        onSubmitted: (_) => _sendOtp(),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: _loading ? null : _sendOtp,
          style: _primaryButtonStyle(),
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('Send OTP'),
        ),
      ),
    ];
  }

  List<Widget> _buildOtpStep() {
    return [
      Text(
        'Enter the 6-digit code sent to +91 ${_phoneCtrl.text}.',
        style: const TextStyle(
          fontSize: 12.5,
          color: Color(0xFF475569),
          height: 1.45,
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'One-time password',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
        ),
      ),
      const SizedBox(height: 7),
      TextField(
        controller: _otpCtrl,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 8,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        decoration: _inputDecoration(hint: '••••••'),
        onSubmitted: (_) => _verifyOtp(),
      ),
      const SizedBox(height: 14),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: _loading ? null : _changePhone,
            child: const Text('Change number'),
          ),
          if (_resendSeconds > 0)
            Text(
              'Resend in ${_resendSeconds}s',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF94A3B8),
                fontWeight: FontWeight.w600,
              ),
            )
          else
            TextButton(
              onPressed: _loading ? null : _sendOtp,
              child: const Text('Resend OTP'),
            ),
        ],
      ),
      SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: _loading ? null : _verifyOtp,
          style: _primaryButtonStyle(),
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('Verify & Continue'),
        ),
      ),
    ];
  }

  List<Widget> _buildNameStep() {
    return [
      const Text(
        'Your FreshInBasket account is verified. Add your name so the delivery '
        'partner can identify you.',
        style: TextStyle(
          fontSize: 12.5,
          color: Color(0xFF475569),
          height: 1.45,
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Full name',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
        ),
      ),
      const SizedBox(height: 7),
      TextField(
        controller: _nameCtrl,
        textCapitalization: TextCapitalization.words,
        autofillHints: const [AutofillHints.name],
        decoration: _inputDecoration(hint: 'Your full name'),
        onSubmitted: (_) => _saveName(),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: _loading ? null : _saveName,
          style: _primaryButtonStyle(),
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save & Continue'),
        ),
      ),
    ];
  }

  InputDecoration _inputDecoration({required String hint, Widget? prefix}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: prefix,
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _green, width: 1.5),
      ),
    );
  }

  ButtonStyle _primaryButtonStyle() {
    return ElevatedButton.styleFrom(
      backgroundColor: _green,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
    );
  }
}
