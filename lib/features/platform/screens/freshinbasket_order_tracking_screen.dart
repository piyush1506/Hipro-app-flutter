import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/fib_config.dart';
import '../data/freshinbasket_api_service.dart';
import '../models/freshinbasket_models.dart';

class FreshInBasketOrderTrackingScreen extends StatefulWidget {
  final String orderId;
  final String orderNumber;
  final FibOrder? initialOrder;
  final Color themeColor;

  const FreshInBasketOrderTrackingScreen({
    super.key,
    required this.orderId,
    this.orderNumber = '',
    this.initialOrder,
    this.themeColor = const Color(0xFF2E7D32),
  });

  @override
  State<FreshInBasketOrderTrackingScreen> createState() =>
      _FreshInBasketOrderTrackingScreenState();
}

class _FreshInBasketOrderTrackingScreenState
    extends State<FreshInBasketOrderTrackingScreen> {
  final FreshInBasketApiService _apiService = FreshInBasketApiService();

  FibOrder? _order;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
    _loadOrder();
  }

  String get _displayId {
    if (_order != null && _order!.displayOrderNumber.isNotEmpty) {
      return _order!.displayOrderNumber;
    }
    if (widget.orderNumber.trim().isNotEmpty) {
      return widget.orderNumber.trim();
    }
    if (widget.orderId.trim().isNotEmpty) {
      return widget.orderId.trim();
    }
    return 'Order';
  }

  String get _lookupId {
    final raw = widget.orderId.trim().isNotEmpty
        ? widget.orderId.trim()
        : widget.orderNumber.trim();
    return raw.replaceAll('#', '').trim();
  }

  Future<void> _loadOrder() async {
    final lookup = _lookupId;
    if (lookup.isEmpty) return;

    if (_order == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final fetched = await _apiService.fetchOrder(lookup);
      if (!mounted) return;
      setState(() {
        _order = fetched;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      // If we don't have an order yet, show error; otherwise keep current order silently
      setState(() {
        _isLoading = false;
        if (_order == null) {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        }
      });
    }
  }

  Future<void> _openWebTracking() async {
    final cleanId = _displayId.replaceAll('#', '').trim();
    final uri = Uri.parse('${FibConfig.webBaseUrl}/order-success/$cleanId');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open tracking link: $uri'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _callSupport() async {
    final uri = Uri.parse('tel:+919929120242');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Store Contact: +91 99291 20242'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmCancelOrder() async {
    final order = _order;
    if (order == null || !order.isCancellable) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel this order?'),
        content: Text(
          'Are you sure you want to cancel order #${order.displayOrderNumber}? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Order'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isLoading = true);
      try {
        await _apiService.cancelOrder(order.id > 0 ? order.id : order.orderNumber);
        await _loadOrder();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Order cancelled successfully.'),
              backgroundColor: Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to cancel order: $e'),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditAddressDialog() async {
    final order = _order;
    if (order == null || !order.isCancellable) return;

    final controller = TextEditingController(text: order.deliveryAddress);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Update Delivery Address'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter complete house/street address',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.themeColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Address'),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty && mounted) {
      setState(() => _isLoading = true);
      try {
        await _apiService.updateOrderAddress(
          orderId: order.id > 0 ? order.id : order.orderNumber,
          deliveryAddress: controller.text.trim(),
        );
        await _loadOrder();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Delivery address updated.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update address: $e'),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.01) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Track Order',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              '#$_displayId',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0F172A)),
            tooltip: 'Refresh Status',
            onPressed: _loadOrder,
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded, color: Color(0xFF0F172A)),
            tooltip: 'Open on Website',
            onPressed: _openWebTracking,
          ),
        ],
      ),
      body: _isLoading && order == null
          ? _buildLoadingState()
          : _errorMessage != null && order == null
              ? _buildErrorState()
              : RefreshIndicator(
                  color: widget.themeColor,
                  onRefresh: _loadOrder,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Status Banner & Stepper Card
                        _buildTrackingStepperCard(order!),

                        const SizedBox(height: 14),

                        // 2. Delivery Slot & Timing Card
                        _buildDeliverySlotCard(order),

                        const SizedBox(height: 14),

                        // 3. Delivery Address Card
                        _buildAddressCard(order),

                        const SizedBox(height: 14),

                        // 4. Order Items Card
                        _buildItemsCard(order),

                        const SizedBox(height: 14),

                        // 5. Bill Summary Card
                        _buildBillSummaryCard(order),

                        const SizedBox(height: 18),

                        // 6. Support & Actions
                        _buildActionsCard(order),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildLoadingState() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE2E8F0),
      highlightColor: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(height: 180, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))),
            const SizedBox(height: 14),
            Container(height: 80, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))),
            const SizedBox(height: 14),
            Container(height: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))),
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
            const Icon(Icons.error_outline_rounded, size: 54, color: Color(0xFFEF4444)),
            const SizedBox(height: 14),
            const Text(
              'Could not load order tracking',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadOrder,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackingStepperCard(FibOrder order) {
    final isCancelled = order.isCancelled;
    final stepIndex = order.trackingStepIndex;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Status Badge
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCancelled
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCancelled
                          ? Icons.cancel_rounded
                          : Icons.check_circle_rounded,
                      size: 14,
                      color: isCancelled
                          ? const Color(0xFFDC2626)
                          : widget.themeColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      order.statusDisplay,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isCancelled
                            ? const Color(0xFFDC2626)
                            : widget.themeColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (order.formattedDate.isNotEmpty)
                Text(
                  order.formattedDate,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
            ],
          ),

          const SizedBox(height: 16),

          if (isCancelled)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This order was cancelled. Any online payment is automatically initiated for refund by FreshInBasket.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            _buildTrackingStep(
              title: 'Order Placed',
              description: 'Your order was successfully received by FreshInBasket.',
              isDone: stepIndex >= 0,
              isActive: stepIndex == 0,
              isFirst: true,
              isLast: false,
            ),
            _buildTrackingStep(
              title: 'Confirmed & Packing',
              description: 'Store is selecting and packing fresh farm produce.',
              isDone: stepIndex >= 1,
              isActive: stepIndex == 1,
              isFirst: false,
              isLast: false,
            ),
            _buildTrackingStep(
              title: 'Out for Delivery',
              description: 'Delivery partner has picked up your basket.',
              isDone: stepIndex >= 2,
              isActive: stepIndex == 2,
              isFirst: false,
              isLast: false,
            ),
            _buildTrackingStep(
              title: 'Delivered',
              description: 'Basket delivered safely at your address.',
              isDone: stepIndex >= 3,
              isActive: stepIndex == 3,
              isFirst: false,
              isLast: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTrackingStep({
    required String title,
    required String description,
    required bool isDone,
    required bool isActive,
    required bool isFirst,
    required bool isLast,
  }) {
    final activeColor = widget.themeColor;
    const inactiveColor = Color(0xFFCBD5E1);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step Circle and Line
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? activeColor : Colors.white,
                  border: Border.all(
                    color: isDone ? activeColor : inactiveColor,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: isDone
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: inactiveColor,
                          ),
                        ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: isDone && !isActive ? activeColor : inactiveColor,
                  ),
                ),
            ],
          ),

          const SizedBox(width: 12),

          // Step Details
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isActive || isDone
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isActive || isDone
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliverySlotCard(FibOrder order) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.schedule_rounded, color: Color(0xFF0F172A), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delivery Slot',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  order.deliverySlot.isNotEmpty
                      ? order.deliverySlot
                      : 'Morning (30 minutes - 60 minutes)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressCard(FibOrder order) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: Color(0xFF0F172A), size: 18),
              const SizedBox(width: 8),
              const Text(
                'Delivery Address',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              if (order.isCancellable)
                TextButton(
                  onPressed: _showEditAddressDialog,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: widget.themeColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.deliveryAddress.isNotEmpty
                ? order.deliveryAddress
                : 'Address provided during checkout',
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF475569),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsCard(FibOrder order) {
    if (order.items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.shopping_basket_outlined, size: 18, color: Color(0xFF0F172A)),
            const SizedBox(width: 8),
            Text(
              '${order.itemCount} items ordered',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shopping_basket_outlined, color: Color(0xFF0F172A), size: 18),
              const SizedBox(width: 8),
              Text(
                'Basket Items (${order.items.length})',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),
          ...order.items.map((item) {
            final qtyStr = (item.quantity - item.quantity.roundToDouble()).abs() < 0.0001
                ? item.quantity.toInt().toString()
                : item.quantity.toString();

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: item.productImageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: item.productImageUrl,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              width: 44,
                              height: 44,
                              color: const Color(0xFFF1F5F9),
                            ),
                            errorWidget: (_, _, _) => Container(
                              width: 44,
                              height: 44,
                              color: const Color(0xFFF1F5F9),
                              child: const Icon(Icons.image, size: 20, color: Colors.grey),
                            ),
                          )
                        : Container(
                            width: 44,
                            height: 44,
                            color: const Color(0xFFF1F5F9),
                            child: const Icon(Icons.eco_rounded, size: 20, color: Colors.grey),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$qtyStr ${item.unitName}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${_formatMoney(item.totalPrice > 0 ? item.totalPrice : (item.unitPrice * item.quantity))}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildBillSummaryCard(FibOrder order) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bill Summary',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          _buildBillRow('Subtotal', '₹${_formatMoney(order.subtotal > 0 ? order.subtotal : order.totalAmount)}'),
          const SizedBox(height: 6),
          _buildBillRow(
            'Delivery Charge',
            order.deliveryCharge == 0 ? 'FREE' : '₹${_formatMoney(order.deliveryCharge)}',
            valueColor: order.deliveryCharge == 0 ? widget.themeColor : null,
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 8),
          _buildBillRow(
            'Total Amount',
            '₹${_formatMoney(order.totalAmount)}',
            isBold: true,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: order.isPaid
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.isPaid
                      ? 'PAID ONLINE'
                      : order.paymentMethod.toUpperCase() == 'COD'
                          ? 'CASH ON DELIVERY'
                          : order.paymentMethod.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: order.isPaid
                        ? widget.themeColor
                        : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillRow(String label, String value, {bool isBold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 13.5 : 12,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
            color: isBold ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14 : 12.5,
            fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
            color: valueColor ?? (isBold ? const Color(0xFF0F172A) : const Color(0xFF1E293B)),
          ),
        ),
      ],
    );
  }

  Widget _buildActionsCard(FibOrder order) {
    return Column(
      children: [
        if (order.isCancellable) ...[
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _confirmCancelOrder,
              icon: const Icon(Icons.cancel_outlined, size: 16),
              label: const Text(
                'Cancel Order',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _callSupport,
                  icon: const Icon(Icons.phone_in_talk_outlined, size: 16),
                  label: const Text(
                    'Call Support',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text(
                    'Store Home',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
