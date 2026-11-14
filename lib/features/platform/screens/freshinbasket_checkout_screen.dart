import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../core/services/hipro_payment_service.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/freshinbasket_api_service.dart';
import '../data/platform_api_service.dart';
import '../models/ecommerce_product_model.dart';
import '../models/freshinbasket_models.dart';
import 'freshinbasket_order_success_screen.dart';

class FreshInBasketCheckoutScreen extends StatefulWidget {
  final String categorySlug;
  final String categoryTitle;
  final List<EcommerceProduct> cartProducts;
  final Map<String, int> cartQuantities;
  final Color themeColor;
  final VoidCallback onOrderPlaced;

  const FreshInBasketCheckoutScreen({
    super.key,
    required this.categorySlug,
    required this.categoryTitle,
    required this.cartProducts,
    required this.cartQuantities,
    this.themeColor = const Color(0xFF16A34A),
    required this.onOrderPlaced,
  });

  @override
  State<FreshInBasketCheckoutScreen> createState() =>
      _FreshInBasketCheckoutScreenState();
}

class _FreshInBasketCheckoutScreenState
    extends State<FreshInBasketCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final PlatformApiService _apiService = PlatformApiService();
  final FreshInBasketApiService _fibApiService = FreshInBasketApiService();
  final HiproPaymentService _paymentService = HiproPaymentService();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _landmarkCtrl;
  late final TextEditingController _instructionsCtrl;

  late Map<String, int> _quantities;
  String _selectedPaymentMethod = 'COD'; // 'COD' or 'ONLINE'
  FreshInBasketDeliverySlot? _selectedSlot;
  String? _selectedInstruction;

  bool _isLocating = false;
  bool _isSubmitting = false;
  double? _distanceFromCenter;
  bool _isOutOfDeliveryRadius = false;
  double? _userLat;
  double? _userLng;

  List<FreshInBasketDeliverySlot> _availableSlots = [];
  bool _loadingSlots = true;
  String? _slotsError;

  FreshInBasketStoreInfo _storeInfo = const FreshInBasketStoreInfo();
  bool _isItemsExpanded = true;

  // Bhilwara Railway Station coordinates (central fulfillment reference)
  static const double _stationLat = 25.3504;
  static const double _stationLng = 74.6368;

  @override
  void initState() {
    super.initState();
    _quantities = Map<String, int>.from(widget.cartQuantities);
    final user = UserSession();
    _nameCtrl = TextEditingController(text: user.name ?? '');
    _phoneCtrl = TextEditingController(text: user.phone ?? '');
    _addressCtrl = TextEditingController(
      text: user.selectedCity.isNotEmpty ? '${user.selectedCity}, Rajasthan' : '',
    );
    _landmarkCtrl = TextEditingController();
    _instructionsCtrl = TextEditingController();

    _loadStoreData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _instructionsCtrl.dispose();
    _paymentService.dispose();
    super.dispose();
  }

  Future<void> _loadStoreData() async {
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });

    try {
      final slotsFuture = _fibApiService.fetchDeliverySlots();
      final storeFuture = _fibApiService.fetchStoreSettings();

      final results = await Future.wait([slotsFuture, storeFuture]);
      if (mounted) {
        final slots = results[0] as List<FreshInBasketDeliverySlot>;
        setState(() {
          _availableSlots = slots;
          if (slots.isNotEmpty) {
            _selectedSlot = slots.firstWhere((s) => s.isActive, orElse: () => slots.first);
          }
          _storeInfo = results[1] as FreshInBasketStoreInfo;
          _loadingSlots = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _slotsError = e.toString().replaceFirst('Exception: ', '');
          _loadingSlots = false;
        });
      }
    }
  }

  // Haversine distance calculator (km)
  double _calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    const double r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLng = (lng2 - lng1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  Future<void> _detectCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            AppToast.show(context, message: 'Location permission was denied', isError: true);
          }
          setState(() => _isLocating = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          AppToast.show(context, message: 'Location permission is permanently denied. Please enable in Settings.', isError: true);
        }
        setState(() => _isLocating = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      final dist = _calculateDistance(_stationLat, _stationLng, position.latitude, position.longitude);

      if (mounted) {
        setState(() {
          _userLat = position.latitude;
          _userLng = position.longitude;
          _distanceFromCenter = dist;
          _isOutOfDeliveryRadius = _storeInfo.maxDeliveryRadius > 0 && dist > _storeInfo.maxDeliveryRadius;
          if (_addressCtrl.text.trim().isEmpty || _addressCtrl.text.contains('Rajasthan')) {
            _addressCtrl.text = 'Near Location (${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}), Bhilwara';
          }
          _isLocating = false;
        });

        AppToast.show(
          context,
          message: _isOutOfDeliveryRadius
              ? 'Warning: Selected location is ${dist.toStringAsFixed(1)} km away (outside standard ${_storeInfo.maxDeliveryRadius.toInt()} km radius).'
              : 'Location detected: ~${dist.toStringAsFixed(1)} km from fulfillment hub (Within delivery zone).',
          isError: _isOutOfDeliveryRadius,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLocating = false);
        AppToast.show(context, message: 'Could not fetch GPS coordinates: $e', isError: true);
      }
    }
  }

  // Active Cart Items and Totals
  List<EcommerceProduct> get _activeProducts =>
      widget.cartProducts.where((p) => (_quantities[p.id] ?? 0) > 0).toList();

  double get _itemsSubtotal => _activeProducts.fold(
        0.0,
        (sum, p) => sum + (p.price * (_quantities[p.id] ?? 1)),
      );

  double get _itemsMrpTotal => _activeProducts.fold(
        0.0,
        (sum, p) => sum + ((p.mrp > p.price ? p.mrp : p.price) * (_quantities[p.id] ?? 1)),
      );

  double get _savings => _itemsMrpTotal > _itemsSubtotal ? (_itemsMrpTotal - _itemsSubtotal) : 0.0;

  double get _deliveryFee {
    if (_itemsSubtotal >= _storeInfo.freeDeliveryThreshold || _itemsSubtotal <= 0) {
      return 0.0;
    }
    return _storeInfo.deliveryCharge > 0 ? _storeInfo.deliveryCharge : 30.0;
  }

  double get _grandTotal => _itemsSubtotal + _deliveryFee;

  int get _totalItemCount => _quantities.values.fold(0, (sum, q) => sum + q);

  Future<void> _handlePlaceOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_activeProducts.isEmpty) {
      AppToast.show(context, message: 'Your basket is empty.', isError: true);
      return;
    }

    if (_isOutOfDeliveryRadius) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Outside Primary Delivery Area'),
          content: Text(
            'Your detected location is ${_distanceFromCenter?.toStringAsFixed(1)} km away from our Bhilwara hub (Standard radius: ${_storeInfo.maxDeliveryRadius.toInt()} km). Delivery might take longer. Would you like to proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: widget.themeColor),
              child: const Text('Proceed Anyway', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    if (_selectedPaymentMethod == 'ONLINE') {
      _startRazorpayCheckout();
    } else {
      _executeOrderPlacement(paymentMethod: 'COD');
    }
  }

  void _startRazorpayCheckout() {
    final amountPaise = (_grandTotal * 100).toInt();
    _paymentService.openCheckout(
      context: context,
      amountInPaise: amountPaise,
      merchantName: 'FreshInBasket',
      description: 'Fresh Fruits & Vegetables Order (${_activeProducts.length} items)',
      prefillName: _nameCtrl.text.trim(),
      prefillPhone: _phoneCtrl.text.trim(),
      prefillEmail: UserSession().email ?? '',
      onSuccess: (PaymentSuccessResponse res) {
        _executeOrderPlacement(
          paymentMethod: 'ONLINE',
          paymentId: res.paymentId ?? '',
        );
      },
      onError: (PaymentFailureResponse res) {
        AppToast.show(
          context,
          message: 'Payment failed: ${res.message ?? "Cancelled"}',
          isError: true,
        );
      },
    );
  }

  Future<void> _executeOrderPlacement({
    required String paymentMethod,
    String? paymentId,
  }) async {
    setState(() => _isSubmitting = true);

    try {
      if (_selectedSlot == null) {
        setState(() => _isSubmitting = false);
        AppToast.show(context, message: 'Please select an available delivery slot', isError: true);
        return;
      }

      final slotLabel = '${_selectedSlot!.name} (${_selectedSlot!.displayLabel.isNotEmpty ? _selectedSlot!.displayLabel : _selectedSlot!.name})';

      final itemsPayload = _activeProducts.map((p) => {
        'productId': p.id,
        'name': p.name,
        'price': p.price,
        'unit': p.unit,
        'quantity': _quantities[p.id] ?? 1,
        'imageUrl': p.imageUrl,
      }).toList();

      // Sync with FreshInBasket Cart API
      final itemsForCartApi = _activeProducts.map((p) => {
        'product_id': int.tryParse(p.id) ?? 0,
        'quantity': (_quantities[p.id] ?? 1).toDouble(),
      }).toList();
      await _fibApiService.mergeCartApi(items: itemsForCartApi, token: UserSession().token);

      final fullAddress = '${_addressCtrl.text.trim()}${_landmarkCtrl.text.isNotEmpty ? " (Landmark: ${_landmarkCtrl.text.trim()})" : ""}';
      final notes = '${_selectedInstruction ?? ""}${_instructionsCtrl.text.isNotEmpty ? " • ${_instructionsCtrl.text.trim()}" : ""}'.trim();

      final order = await _apiService.placeOrder(
        categorySlug: widget.categorySlug,
        categoryTitle: widget.categoryTitle,
        customerName: _nameCtrl.text.trim(),
        customerPhone: _phoneCtrl.text.trim(),
        deliveryAddress: fullAddress,
        city: UserSession().selectedCity.isNotEmpty ? UserSession().selectedCity : 'Bhilwara',
        items: itemsPayload,
        totalAmount: _grandTotal,
        paymentMethod: paymentMethod,
        deliverySlot: slotLabel,
        deliveryNotes: notes.isNotEmpty ? notes : null,
        latitude: _userLat,
        longitude: _userLng,
        paymentId: paymentId,
      );

      if (order == null) {
        throw Exception('Server did not return a valid order confirmation');
      }

      widget.onOrderPlaced();

      if (mounted) {
        setState(() => _isSubmitting = false);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => FreshInBasketOrderSuccessScreen(
              orderNumber: order['orderNumber']?.toString() ??
                  order['id']?.toString() ??
                  '${order['order_number'] ?? ""}',
              deliverySlot: slotLabel,
              deliveryAddress: fullAddress,
              paymentMethod: paymentMethod,
              totalAmount: _grandTotal,
              itemCount: _totalItemCount,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        AppToast.show(
          context,
          message: 'Order placement failed: ${e.toString().replaceFirst("Exception: ", "")}',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Checkout',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF16A34A),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'FreshInBasket • Fresh Produce',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
              children: [
                // 1. Delivery Slot Card
                _buildDeliverySlotSection(),

                const SizedBox(height: 14),

                // 2. Delivery Address & GPS Location Card
                _buildAddressSection(),

                const SizedBox(height: 14),

                // 3. Basket Items Review (Expandable)
                _buildItemsReviewSection(),

                const SizedBox(height: 14),

                // 4. Delivery Instructions
                _buildDeliveryInstructionsSection(),

                const SizedBox(height: 14),

                // 5. Payment Method Card
                _buildPaymentMethodSection(),

                const SizedBox(height: 14),

                // 6. Bill Summary & Savings
                _buildBillSummarySection(),
              ],
            ),

            // Sticky Bottom Checkout CTA Bar
            _buildStickyBottomBar(),
          ],
        ),
      ),
    );
  }

  // 1. Delivery Slot Section
  Widget _buildDeliverySlotSection() {
    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            icon: Icons.bolt_rounded,
            iconColor: const Color(0xFFEAB308),
            title: 'Delivery Schedule (Live Slots)',
            badge: 'FRESHINBASKET API',
          ),
          const SizedBox(height: 12),
          if (_loadingSlots) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ] else if (_slotsError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Could not load delivery slots: $_slotsError',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadStoreData,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ] else if (_availableSlots.isEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No delivery slots currently active from FreshInBasket API.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
              ),
            ),
          ] else ...[
            ..._availableSlots.map((slot) {
              final isSelected = _selectedSlot?.id == slot.id;
              final timeWindow = (slot.startTime.isNotEmpty && slot.endTime.isNotEmpty)
                  ? 'Delivery Window: ${slot.startTime.length >= 5 ? slot.startTime.substring(0, 5) : slot.startTime} - ${slot.endTime.length >= 5 ? slot.endTime.substring(0, 5) : slot.endTime}'
                  : 'Assigned Fresh Produce Delivery Slot';

              return _slotRadioTile(
                title: '${slot.name} (${slot.displayLabel.isNotEmpty ? slot.displayLabel : slot.name})',
                subtitle: timeWindow,
                slot: slot,
                isSelected: isSelected,
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _slotRadioTile({
    required String title,
    required String subtitle,
    required FreshInBasketDeliverySlot slot,
    required bool isSelected,
  }) {
    return InkWell(
      onTap: () => setState(() => _selectedSlot = slot),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected ? widget.themeColor : const Color(0xFF94A3B8),
              size: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF334155),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 2. Delivery Address & GPS Location Card
  Widget _buildAddressSection() {
    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionHeader(
                icon: Icons.location_on_rounded,
                iconColor: const Color(0xFF0753ED),
                title: 'Delivery Address',
              ),
              InkWell(
                onTap: _isLocating ? null : _detectCurrentLocation,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _isLocating
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.my_location_rounded,
                              size: 13,
                              color: Color(0xFF1D4ED8),
                            ),
                      const SizedBox(width: 5),
                      Text(
                        _isLocating ? 'Locating...' : 'Use GPS',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (_distanceFromCenter != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _isOutOfDeliveryRadius ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isOutOfDeliveryRadius ? const Color(0xFFFECACA) : const Color(0xFFBBF7D0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isOutOfDeliveryRadius ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
                    color: _isOutOfDeliveryRadius ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isOutOfDeliveryRadius
                          ? 'Location is ${_distanceFromCenter!.toStringAsFixed(1)} km away. Beyond primary ${_storeInfo.maxDeliveryRadius.toInt()} km radius.'
                          : 'Location is ~${_distanceFromCenter!.toStringAsFixed(1)} km away. Within delivery coverage zone.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _isOutOfDeliveryRadius ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Contact Person & Phone Row
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _nameCtrl,
                  style: const TextStyle(fontSize: 13),
                  decoration: _inputDecoration(
                    hint: 'Your Full Name',
                    icon: Icons.person_outline_rounded,
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 13),
                  decoration: _inputDecoration(
                    hint: 'Mobile Number',
                    icon: Icons.phone_outlined,
                  ),
                  validator: (v) => (v == null || v.trim().length < 10) ? '10-digit number' : null,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Full Street Address
          TextFormField(
            controller: _addressCtrl,
            maxLines: 2,
            style: const TextStyle(fontSize: 13),
            decoration: _inputDecoration(
              hint: 'House/Flat No., Building, Street Address',
              icon: Icons.home_outlined,
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter delivery address' : null,
          ),

          const SizedBox(height: 10),

          // Landmark / Area
          TextFormField(
            controller: _landmarkCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: _inputDecoration(
              hint: 'Nearby Landmark / Colony (Optional)',
              icon: Icons.place_outlined,
            ),
          ),
        ],
      ),
    );
  }

  // 3. Basket Items Review Section (Expandable)
  Widget _buildItemsReviewSection() {
    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionHeader(
                icon: Icons.shopping_basket_rounded,
                iconColor: widget.themeColor,
                title: 'Basket Review (${_activeProducts.length} items)',
              ),
              InkWell(
                onTap: () => setState(() => _isItemsExpanded = !_isItemsExpanded),
                child: Row(
                  children: [
                    Text(
                      _isItemsExpanded ? 'Hide' : 'View',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: widget.themeColor,
                      ),
                    ),
                    Icon(
                      _isItemsExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: widget.themeColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isItemsExpanded) ...[
            const SizedBox(height: 12),
            ...List.generate(_activeProducts.length, (idx) {
              final product = _activeProducts[idx];
              final qty = _quantities[product.id] ?? 1;
              final lineTotal = product.price * qty;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: product.imageUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(color: const Color(0xFFF1F5F9)),
                        errorWidget: (_, _, _) => Container(
                          width: 48,
                          height: 48,
                          color: const Color(0xFFF1F5F9),
                          child: const Icon(Icons.eco_rounded, color: Color(0xFF16A34A), size: 24),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '₹${product.price.toInt()} per ${product.unit}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Quantity adjust buttons
                    Container(
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () {
                              setState(() {
                                if (qty > 1) {
                                  _quantities[product.id] = qty - 1;
                                } else {
                                  _quantities.remove(product.id);
                                }
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(Icons.remove, size: 14, color: Color(0xFF0F172A)),
                            ),
                          ),
                          Text(
                            '$qty',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          InkWell(
                            onTap: () {
                              setState(() {
                                _quantities[product.id] = qty + 1;
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(Icons.add, size: 14, color: Color(0xFF0F172A)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '₹${lineTotal.toInt()}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // 4. Delivery Instructions Section
  Widget _buildDeliveryInstructionsSection() {
    final instructions = [
      'Leave at door',
      'Ring doorbell',
      'Call upon arrival',
      'Do not ring bell',
    ];

    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            icon: Icons.note_alt_outlined,
            iconColor: const Color(0xFF6366F1),
            title: 'Delivery Notes (Optional)',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: instructions.map((text) {
              final isSelected = _selectedInstruction == text;
              return FilterChip(
                label: Text(text),
                selected: isSelected,
                onSelected: (val) {
                  setState(() => _selectedInstruction = val ? text : null);
                },
                selectedColor: const Color(0xFFEEF2FF),
                checkmarkColor: const Color(0xFF4F46E5),
                labelStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? const Color(0xFF4338CA) : const Color(0xFF475569),
                ),
                backgroundColor: const Color(0xFFF8FAFC),
                side: BorderSide(
                  color: isSelected ? const Color(0xFF818CF8) : const Color(0xFFE2E8F0),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _instructionsCtrl,
            style: const TextStyle(fontSize: 12),
            decoration: _inputDecoration(
              hint: 'Any other instructions (e.g. gate code, floor number)',
              icon: Icons.chat_bubble_outline_rounded,
            ),
          ),
        ],
      ),
    );
  }

  // 5. Payment Method Section
  Widget _buildPaymentMethodSection() {
    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            icon: Icons.payment_rounded,
            iconColor: const Color(0xFF0284C7),
            title: 'Payment Method',
          ),
          const SizedBox(height: 12),
          _paymentOptionTile(
            method: 'COD',
            title: 'Cash on Delivery (COD)',
            subtitle: 'Pay via cash or UPI QR upon delivery',
            icon: Icons.payments_rounded,
            badge: 'RECOMMENDED',
          ),
          const SizedBox(height: 10),
          _paymentOptionTile(
            method: 'ONLINE',
            title: 'Instant Online Payment',
            subtitle: 'UPI (GPay / PhonePe / Paytm), Cards, Net Banking',
            icon: Icons.credit_card_rounded,
            badge: 'SECURE',
          ),
        ],
      ),
    );
  }

  Widget _paymentOptionTile({
    required String method,
    required String title,
    required String subtitle,
    required IconData icon,
    String? badge,
  }) {
    final isSelected = _selectedPaymentMethod == method;

    return InkWell(
      onTap: () => setState(() => _selectedPaymentMethod = method),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? widget.themeColor : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? widget.themeColor : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF334155),
                        ),
                      ),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? const Color(0xFF15803D) : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.radio_button_off_rounded,
              color: isSelected ? widget.themeColor : const Color(0xFFCBD5E1),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // 6. Bill Summary Section
  Widget _buildBillSummarySection() {
    final neededForFree = _storeInfo.freeDeliveryThreshold - _itemsSubtotal;

    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            icon: Icons.receipt_long_rounded,
            iconColor: const Color(0xFF0F172A),
            title: 'Bill Summary',
          ),
          const SizedBox(height: 12),

          if (_savings > 0)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars_rounded, color: Color(0xFF059669), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Yay! You save ₹${_savings.toInt()} on this farm-fresh basket!',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          _billRow('Items Subtotal', '₹${_itemsSubtotal.toInt()}'),
          const SizedBox(height: 6),
          _billRow(
            'Delivery Charge',
            _deliveryFee == 0 ? 'FREE' : '₹${_deliveryFee.toInt()}',
            isFree: _deliveryFee == 0,
          ),

          if (neededForFree > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: Color(0xFFEAB308), size: 13),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Add ₹${neededForFree.toInt()} more produce for FREE delivery!',
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF854D0E), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Grand Total',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                '₹${_grandTotal.toInt()}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: widget.themeColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Sticky Bottom Bar
  Widget _buildStickyBottomBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL PAYABLE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.4,
                    ),
                  ),
                  Text(
                    '₹${_grandTotal.toInt()}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: widget.themeColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _handlePlaceOrder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.themeColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _selectedPaymentMethod == 'ONLINE'
                                    ? 'Pay ₹${_grandTotal.toInt()}'
                                    : 'Place Order (COD)',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward_rounded, size: 16),
                            ],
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

  // UI Helpers
  Widget _cardContainer({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? badge,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _billRow(String label, String value, {bool isFree = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isFree ? FontWeight.w800 : FontWeight.w600,
            color: isFree ? const Color(0xFF16A34A) : const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
      prefixIcon: Icon(icon, size: 18, color: const Color(0xFF64748B)),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: widget.themeColor, width: 1.5),
      ),
    );
  }
}
