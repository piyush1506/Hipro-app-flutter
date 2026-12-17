import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/session/user_session.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/fib_auth_service.dart';
import '../data/fib_config.dart';
import '../data/freshinbasket_api_service.dart';
import '../models/freshinbasket_models.dart';
import '../widgets/fib_login_sheet.dart';
import 'freshinbasket_orders_screen.dart';

class FreshInBasketProfileScreen extends StatefulWidget {
  final Color themeColor;
  final bool isRootTab;
  final VoidCallback? onOpenDrawer;

  const FreshInBasketProfileScreen({
    super.key,
    this.themeColor = const Color(0xFF2E7D32),
    this.isRootTab = false,
    this.onOpenDrawer,
  });

  @override
  State<FreshInBasketProfileScreen> createState() =>
      _FreshInBasketProfileScreenState();
}

class _FreshInBasketProfileScreenState
    extends State<FreshInBasketProfileScreen> {
  final FibAuthService _fibAuth = FibAuthService.instance;
  final FreshInBasketApiService _apiService = FreshInBasketApiService();

  bool _isLoading = true;
  int? _ordersCount;
  FreshInBasketStoreInfo _storeInfo = const FreshInBasketStoreInfo();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool refreshRemote = false}) async {
    await _fibAuth.ensureLoaded();
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final futures = <Future<void>>[
        _apiService.fetchStoreSettings().then((info) {
          _storeInfo = info;
        }).catchError((_) {}),
      ];

      if (_fibAuth.isAuthenticated) {
        if (refreshRemote) {
          futures.add(
            _fibAuth.fetchProfile().then((_) {}).catchError((_) {}),
          );
        }
        futures.add(
          _apiService.fetchOrders().then((orders) {
            _ordersCount = orders.length;
          }).catchError((_) {}),
        );
      } else {
        _ordersCount = null;
      }

      await Future.wait(futures);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _connectAccount() async {
    final user = UserSession();
    final session = await showFibLoginSheet(
      context,
      initialPhone: user.phone,
      initialName: user.name,
    );
    if (!mounted) return;
    if (session != null) {
      AppToast.show(context, message: 'FreshInBasket account connected.');
      await _loadData(refreshRemote: true);
    }
  }

  Future<void> _editName() async {
    final currentName = _fibAuth.user?.username.trim() ?? '';
    final controller = TextEditingController(text: currentName);
    String? errorText;
    bool isSaving = false;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: SafeArea(
                  top: false,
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
                      const SizedBox(height: 16),
                      const Text(
                        'Edit Profile Name',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'This name is shown to the delivery partner for your orders.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: controller,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          hintText: 'Enter full name',
                          errorText: errorText,
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: widget.themeColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = controller.text.trim();
                                  if (name.length < 3) {
                                    setSheetState(() {
                                      errorText =
                                          'Enter at least 3 characters.';
                                    });
                                    return;
                                  }
                                  setSheetState(() {
                                    isSaving = true;
                                    errorText = null;
                                  });
                                  try {
                                    await _fibAuth.updateName(name);
                                    if (ctx.mounted) Navigator.pop(ctx, true);
                                  } catch (e) {
                                    setSheetState(() {
                                      isSaving = false;
                                      errorText = e
                                          .toString()
                                          .replaceFirst('Exception: ', '');
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.themeColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save Name',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (updated == true && mounted) {
      setState(() {});
      AppToast.show(context, message: 'Profile name updated.');
    }
  }

  Future<void> _disconnectAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Disconnect FreshInBasket?'),
        content: const Text(
          'You will need to verify an OTP again to place or track FreshInBasket orders. Your Hipro account stays signed in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await _fibAuth.logout();
    if (!mounted) return;
    AppToast.show(context, message: 'FreshInBasket account disconnected.');
    await _loadData();
  }

  Future<void> _callSupport() async {
    final uri = Uri.parse('tel:+919929120242');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        AppToast.show(context, message: 'Store helpline: +91 99291 20242');
      }
    }
  }

  Future<void> _openWebsite() async {
    final uri = Uri.parse(FibConfig.webBaseUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        AppToast.show(
          context,
          message: 'Visit ${FibConfig.webBaseUrl}',
        );
      }
    }
  }

  String _formatMoney(double value) {
    if ((value - value.roundToDouble()).abs() < 0.01) {
      return value.round().toString();
    }
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = _fibAuth.isAuthenticated && _fibAuth.user != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: widget.isRootTab
            ? IconButton(
                icon: const Icon(
                  Icons.menu_rounded,
                  size: 24,
                  color: Color(0xFF0F172A),
                ),
                onPressed: widget.onOpenDrawer,
              )
            : IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: Color(0xFF0F172A),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
        title: const Text(
          'FreshInBasket Profile',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (isAuthenticated)
            IconButton(
              icon: const Icon(
                Icons.refresh_rounded,
                color: Color(0xFF475569),
                size: 21,
              ),
              tooltip: 'Refresh Profile',
              onPressed: () => _loadData(refreshRemote: true),
            ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: widget.themeColor,
              ),
            )
          : RefreshIndicator(
              color: widget.themeColor,
              onRefresh: () => _loadData(refreshRemote: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  if (!isAuthenticated)
                    _buildDisconnectedState()
                  else
                    _buildConnectedHeaderCard(),
                  const SizedBox(height: 14),
                  if (isAuthenticated) ...[
                    _buildQuickStatsRow(),
                    const SizedBox(height: 14),
                  ],
                  _buildStoreInfoCard(),
                  const SizedBox(height: 14),
                  _buildMenuCard(isAuthenticated: isAuthenticated),
                  if (isAuthenticated) ...[
                    const SizedBox(height: 16),
                    _buildDisconnectButton(),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildDisconnectedState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.storefront_rounded,
              color: widget.themeColor,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Connect Your FreshInBasket Account',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Sign in with a quick mobile OTP to manage your FreshInBasket profile, track fresh deliveries, and view past orders.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _connectAccount,
              icon: const Icon(Icons.login_rounded, size: 17),
              label: const Text(
                'Connect with OTP',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectedHeaderCard() {
    final user = _fibAuth.user!;
    final displayName = user.displayName;
    final initials = displayName
        .trim()
        .split(' ')
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: const Color(0xFFDCFCE7),
                child: Text(
                  initials.isEmpty ? 'F' : initials,
                  style: TextStyle(
                    color: widget.themeColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Text(
                        'FRESHINBASKET MEMBER',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: widget.themeColor,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _editName,
                tooltip: 'Edit Name',
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.phone_outlined,
                size: 15,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 8),
              Text(
                user.phoneNumber.trim().isNotEmpty
                    ? '+91 ${user.phoneNumber.trim()}'
                    : 'Phone not available',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
          if (user.email.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.email_outlined,
                  size: 15,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    user.email.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickStatsRow() {
    final city = UserSession().selectedCity.isNotEmpty
        ? UserSession().selectedCity
        : 'Bhilwara';

    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FreshInBasketOrdersScreen(
                    themeColor: widget.themeColor,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 18,
                    color: widget.themeColor,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _ordersCount != null ? '$_ordersCount' : '—',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Total Orders',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: Color(0xFF0F172A),
                ),
                const SizedBox(height: 8),
                Text(
                  city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Delivery Area',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStoreInfoCard() {
    final freeText = _storeInfo.freeDeliveryThreshold > 0
        ? 'Free delivery above ₹${_formatMoney(_storeInfo.freeDeliveryThreshold)}'
        : 'Live delivery pricing at checkout';
    final chargeText = _storeInfo.deliveryCharge > 0
        ? 'Standard fee: ₹${_formatMoney(_storeInfo.deliveryCharge)}'
        : 'Standard fee: Free';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.local_shipping_outlined,
              size: 18,
              color: widget.themeColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  freeText,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$chargeText • Within ${_storeInfo.maxDeliveryRadius.toInt()} km hub radius',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({required bool isAuthenticated}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _buildMenuItem(
            icon: Icons.receipt_long_outlined,
            label: 'My FreshInBasket Orders',
            subtitle: 'View order history & live tracking',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FreshInBasketOrdersScreen(
                    themeColor: widget.themeColor,
                  ),
                ),
              );
            },
          ),
          if (isAuthenticated) ...[
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            _buildMenuItem(
              icon: Icons.person_outline_rounded,
              label: 'Edit Display Name',
              subtitle: _fibAuth.user?.displayName,
              onTap: _editName,
            ),
          ],
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          _buildMenuItem(
            icon: Icons.phone_in_talk_outlined,
            label: 'Store Help & Support',
            subtitle: '+91 99291 20242',
            onTap: _callSupport,
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          _buildMenuItem(
            icon: Icons.open_in_browser_rounded,
            label: 'FreshInBasket Website',
            subtitle: FibConfig.webBaseUrl.replaceFirst('https://', ''),
            onTap: _openWebsite,
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFFCBD5E1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDisconnectButton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFEE2E2)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _disconnectAccount,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Disconnect FreshInBasket Account',
                    style: TextStyle(
                      color: Color(0xFFDC2626),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFDC2626),
                  size: 19,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
