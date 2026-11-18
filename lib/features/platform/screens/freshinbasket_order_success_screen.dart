import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/fib_config.dart';
import 'freshinbasket_order_tracking_screen.dart';

class FreshInBasketOrderSuccessScreen extends StatefulWidget {
  final String orderNumber;
  final String orderId;
  final String deliverySlot;
  final String deliveryAddress;
  final String paymentMethod;
  final double totalAmount;
  final int itemCount;
  final String merchantName;

  /// FIB orders can be tracked on the FIB website. Generic gateway orders
  /// have no FIB tracking page.
  final bool showFibTracking;

  const FreshInBasketOrderSuccessScreen({
    super.key,
    required this.orderNumber,
    this.orderId = '',
    required this.deliverySlot,
    required this.deliveryAddress,
    required this.paymentMethod,
    required this.totalAmount,
    required this.itemCount,
    this.merchantName = 'FreshInBasket',
    this.showFibTracking = true,
  });

  @override
  State<FreshInBasketOrderSuccessScreen> createState() =>
      _FreshInBasketOrderSuccessScreenState();
}

class _FreshInBasketOrderSuccessScreenState
    extends State<FreshInBasketOrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  static const Color _green = Color(0xFF2E7D32);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.01) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  void _trackOrder() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FreshInBasketOrderTrackingScreen(
          orderId: widget.orderId,
          orderNumber: widget.orderNumber,
          themeColor: _green,
        ),
      ),
    );
  }

  void _openWebTracking() async {
    final rawId = widget.orderId.trim().isNotEmpty
        ? widget.orderId.trim()
        : widget.orderNumber.trim();
    final cleanId = rawId.replaceAll('#', '').trim();
    final uri = Uri.parse('${FibConfig.webBaseUrl}/order-success/$cleanId');
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) _showTrackingFallback(uri);
    } catch (_) {
      if (mounted) _showTrackingFallback(uri);
    }
  }

  void _showTrackingFallback(Uri uri) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not open the tracking page. Visit $uri'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = widget.paymentMethod == 'ONLINE';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 16),
                // Animated Success Checkmark Circle
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      color: _green,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _green.withValues(alpha: 0.35),
                          blurRadius: 28,
                          spreadRadius: 4,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 60,
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      const Text(
                        'Order Placed Successfully!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isOnline
                            ? widget.showFibTracking
                                  ? 'Your payment was successful and confirmed. Your farm-fresh produce is being packed!'
                                  : 'Your payment was successful and your order is confirmed.'
                            : widget.showFibTracking
                            ? 'Your fresh produce order is confirmed. Please keep cash or UPI ready at the time of delivery.'
                            : 'Your order is confirmed. Please keep cash or UPI ready at the time of delivery.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF64748B),
                          height: 1.45,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Order Details Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.04),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _buildSummaryRow(
                              icon: Icons.receipt_long_rounded,
                              label: 'Order ID',
                              value: () {
                                final id = widget.orderNumber.trim().isNotEmpty
                                    ? widget.orderNumber.trim()
                                    : widget.orderId.trim();
                                if (id.isEmpty) return 'Confirmed';
                                return id.startsWith('#') ? id : '#$id';
                              }(),
                              isBold: true,
                            ),
                            if (widget.deliverySlot.trim().isNotEmpty) ...[
                              const Divider(
                                height: 20,
                                color: Color(0xFFF1F5F9),
                              ),
                              _buildSummaryRow(
                                icon: Icons.schedule_rounded,
                                label: 'Delivery Window',
                                value: widget.deliverySlot,
                                valueColor: _green,
                              ),
                            ],
                            const Divider(height: 20, color: Color(0xFFF1F5F9)),
                            _buildSummaryRow(
                              icon: isOnline
                                  ? Icons.credit_card_rounded
                                  : Icons.payments_rounded,
                              label: 'Payment Method',
                              value: isOnline
                                  ? 'Paid Online (Razorpay)'
                                  : 'Cash on Delivery (COD)',
                            ),
                            const Divider(height: 20, color: Color(0xFFF1F5F9)),
                            _buildSummaryRow(
                              icon: Icons.shopping_basket_rounded,
                              label: 'Basket',
                              value:
                                  '${widget.itemCount} item${widget.itemCount == 1 ? '' : 's'} • ₹${_formatMoney(widget.totalAmount)}',
                              isBold: true,
                            ),
                            const Divider(height: 20, color: Color(0xFFF1F5F9)),
                            _buildSummaryRow(
                              icon: Icons.location_on_rounded,
                              label: 'Delivery Address',
                              value: widget.deliveryAddress,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // CTA Buttons
                      if (widget.showFibTracking) ...[
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _trackOrder,
                            icon: const Icon(
                              Icons.local_shipping_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Track Order Live',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _green,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _openWebTracking,
                          icon: const Icon(
                            Icons.open_in_browser_rounded,
                            size: 16,
                          ),
                          label: Text(
                            'View on ${widget.merchantName} Website',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF334155),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Back to Home',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
    );
  }

  Widget _buildSummaryRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF475569), size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                  color: valueColor ?? const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
