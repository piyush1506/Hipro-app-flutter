import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../data/fib_auth_service.dart';
import '../data/freshinbasket_api_service.dart';
import '../models/freshinbasket_models.dart';
import '../widgets/fib_login_sheet.dart';
import 'freshinbasket_order_tracking_screen.dart';
import 'freshinbasket_profile_screen.dart';

class FreshInBasketOrdersScreen extends StatefulWidget {
  final Color themeColor;
  final bool isRootTab;
  final VoidCallback? onOpenDrawer;

  const FreshInBasketOrdersScreen({
    super.key,
    this.themeColor = const Color(0xFF2E7D32),
    this.isRootTab = false,
    this.onOpenDrawer,
  });

  @override
  State<FreshInBasketOrdersScreen> createState() =>
      _FreshInBasketOrdersScreenState();
}

class _FreshInBasketOrdersScreenState extends State<FreshInBasketOrdersScreen> {
  final FreshInBasketApiService _apiService = FreshInBasketApiService();
  final FibAuthService _fibAuth = FibAuthService.instance;

  List<FibOrder> _orders = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    await _fibAuth.ensureLoaded();
    if (!mounted) return;
    if (!_fibAuth.isAuthenticated) {
      setState(() {
        _orders = [];
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await _apiService.fetchOrders();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _connectAccount() async {
    final session = await showFibLoginSheet(context);
    if (session != null && mounted) {
      await _loadOrders();
    }
  }

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.01) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'DELIVERED':
      case 'CONFIRMED':
        return widget.themeColor;
      case 'CANCELLED':
      case 'UNDELIVERED':
        return const Color(0xFFDC2626);
      case 'OUT_FOR_DELIVERY':
        return const Color(0xFF0F172A);
      case 'PENDING':
      default:
        return const Color(0xFF475569);
    }
  }

  Color _statusBgColor(String status) {
    switch (status.toUpperCase()) {
      case 'DELIVERED':
      case 'CONFIRMED':
        return const Color(0xFFDCFCE7);
      case 'CANCELLED':
      case 'UNDELIVERED':
        return const Color(0xFFFEE2E2);
      case 'OUT_FOR_DELIVERY':
      case 'PENDING':
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = _fibAuth.isAuthenticated;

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
          'My FreshInBasket Orders',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.person_outline_rounded,
              color: Color(0xFF0F172A),
            ),
            tooltip: 'FreshInBasket Profile',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FreshInBasketProfileScreen(
                    themeColor: widget.themeColor,
                  ),
                ),
              );
              if (mounted) _loadOrders();
            },
          ),
          if (isAuthenticated)
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0F172A)),
              tooltip: 'Refresh Orders',
              onPressed: _loadOrders,
            ),
        ],
      ),
      body: !isAuthenticated
          ? _buildUnauthenticatedState()
          : _isLoading && _orders.isEmpty
              ? _buildShimmerLoading()
              : _errorMessage != null && _orders.isEmpty
                  ? _buildErrorState()
                  : _orders.isEmpty
                      ? _buildEmptyState()
                      : RefreshIndicator(
                          color: widget.themeColor,
                          onRefresh: _loadOrders,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            itemCount: _orders.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _buildOrderCard(_orders[index]);
                            },
                          ),
                        ),
    );
  }

  Widget _buildUnauthenticatedState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.storefront_rounded,
                size: 44,
                color: widget.themeColor,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sign in to FreshInBasket',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sign in with your mobile OTP to view order history and live track your fresh deliveries.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _connectAccount,
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text(
                  'Connect Account',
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
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE2E8F0),
      highlightColor: const Color(0xFFF8FAFC),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          height: 130,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_basket_outlined,
                size: 44,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No Orders Yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'You haven\'t placed any FreshInBasket orders yet. Explore fresh fruits and vegetables to get started!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Start Shopping'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: Color(0xFFEF4444),
            ),
            const SizedBox(height: 14),
            const Text(
              'Failed to load orders',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _loadOrders,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(FibOrder order) {
    final statusColor = _statusColor(order.status);
    final statusBg = _statusBgColor(order.status);
    final itemsPreview = order.items.isNotEmpty
        ? order.items.map((i) => i.productName).take(3).join(', ') +
            (order.items.length > 3
                ? ' +${order.items.length - 3} more'
                : '')
        : '${order.itemCount} item(s)';

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FreshInBasketOrderTrackingScreen(
              orderId: '${order.id}',
              orderNumber: order.orderNumber,
              initialOrder: order,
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
            // Top Row: Order ID & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      size: 16,
                      color: Color(0xFF0F172A),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Order #${order.displayOrderNumber}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    order.statusDisplay,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Date & Delivery Slot
            Row(
              children: [
                if (order.formattedDate.isNotEmpty) ...[
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 12,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    order.formattedDate,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (order.deliverySlot.isNotEmpty) ...[
                  const Icon(
                    Icons.schedule_rounded,
                    size: 12,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      order.deliverySlot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 8),

            // Items Preview
            Text(
              itemsPreview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF334155),
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 10),

            // Bottom Row: Price & Track Action Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text(
                      'Total: ',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      '₹${_formatMoney(order.totalAmount)}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      'Track Order',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: widget.themeColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: widget.themeColor,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
