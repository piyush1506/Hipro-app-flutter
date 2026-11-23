import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../config/constants/app_constants.dart';
import '../../../core/services/hipro_payment_service.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/fib_auth_service.dart';
import '../data/freshinbasket_api_service.dart';
import '../data/platform_api_service.dart';
import '../models/ecommerce_product_model.dart';
import '../models/freshinbasket_models.dart';
import '../widgets/fib_login_sheet.dart';
import 'freshinbasket_order_success_screen.dart';

class FreshInBasketCheckoutScreen extends StatefulWidget {
  final String categorySlug;
  final String categoryTitle;
  final List<EcommerceProduct> cartProducts;
  final Map<String, double> cartQuantities;
  final Color themeColor;
  final VoidCallback onOrderPlaced;
  final ValueChanged<Map<String, double>>? onQuantitiesChanged;

  const FreshInBasketCheckoutScreen({
    super.key,
    required this.categorySlug,
    required this.categoryTitle,
    required this.cartProducts,
    required this.cartQuantities,
    this.themeColor = const Color(0xFF2E7D32),
    required this.onOrderPlaced,
    this.onQuantitiesChanged,
  });

  @override
  State<FreshInBasketCheckoutScreen> createState() =>
      _FreshInBasketCheckoutScreenState();
}

class _FreshInBasketCheckoutScreenState
    extends State<FreshInBasketCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final PlatformApiService _platformApiService = PlatformApiService();
  final FreshInBasketApiService _fibApiService = FreshInBasketApiService();
  final FibAuthService _fibAuth = FibAuthService.instance;
  final HiproPaymentService _paymentService = HiproPaymentService();

  /// FreshInBasket has its own login, cart and payment APIs. Other platform
  /// tenants still use the generic gateway order endpoint.
  bool get _isFib {
    final slug = widget.categorySlug.toLowerCase().trim();
    return slug == 'freshinbasket' ||
        slug == 'fresh_in_basket' ||
        slug == 'grocery';
  }

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _landmarkCtrl;
  late final TextEditingController _instructionsCtrl;

  late Map<String, double> _quantities;
  String _selectedPaymentMethod = 'COD'; // 'COD' or 'ONLINE'
  FreshInBasketDeliverySlot? _selectedSlot;
  String? _selectedInstruction;

  bool _isLocating = false;
  bool _isSubmitting = false;
  bool _authLoaded = false;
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
    _quantities = Map<String, double>.from(widget.cartQuantities);
    final user = UserSession();
    _nameCtrl = TextEditingController(text: user.name ?? '');
    _phoneCtrl = TextEditingController(text: user.phone ?? '');
    _addressCtrl = TextEditingController();
    _landmarkCtrl = TextEditingController();
    _instructionsCtrl = TextEditingController();

    if (_isFib) {
      _loadFibAccount();
      _loadStoreData();
    } else {
      _authLoaded = true;
      _loadingSlots = false;
    }
  }

  Future<void> _loadFibAccount() async {
    await _fibAuth.ensureLoaded();
    if (mounted) setState(() => _authLoaded = true);
  }

  void _notifyCartChanged() {
    widget.onQuantitiesChanged?.call(Map<String, double>.from(_quantities));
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

    final results = await Future.wait<Object?>([
      _safeLoad(() => _fibApiService.fetchDeliverySlots()),
      _safeLoad(() => _fibApiService.fetchStoreSettings()),
      _safeLoad(() => _fibApiService.fetchCurrentDeliverySlot()),
    ]);
    if (!mounted) return;

    final slotsResult = results[0];
    final storeResult = results[1];
    final currentResult = results[2];

    setState(() {
      final currentSlot = currentResult is FreshInBasketDeliverySlot
          ? currentResult
          : null;

      if (slotsResult is List<FreshInBasketDeliverySlot>) {
        _availableSlots = List<FreshInBasketDeliverySlot>.from(slotsResult);
        if (currentSlot != null &&
            !_availableSlots.any((slot) => slot.id == currentSlot.id)) {
          _availableSlots.insert(0, currentSlot);
        }
        _slotsError = null;

        FreshInBasketDeliverySlot? chosen = currentSlot;
        if (chosen == null && _availableSlots.isNotEmpty) {
          chosen = _availableSlots.firstWhere(
            (slot) => slot.isActive,
            orElse: () => _availableSlots.first,
          );
        }
        _selectedSlot = chosen;
      } else if (currentSlot != null) {
        // The slot list endpoint can fail while the current-slot endpoint is
        // healthy. Keep the live slot visible instead of blocking checkout.
        _availableSlots = [currentSlot];
        _selectedSlot = currentSlot;
        _slotsError = null;
      } else {
        _availableSlots = [];
        _selectedSlot = null;
        _slotsError = _errorText(slotsResult);
      }

      if (storeResult is FreshInBasketStoreInfo) {
        _storeInfo = storeResult;
      }
      _loadingSlots = false;
    });
  }

  Future<Object?> _safeLoad(Future<Object?> Function() loader) async {
    try {
      return await loader();
    } catch (error) {
      return error;
    }
  }

  String _errorText(Object? error) {
    if (error == null) return 'Unknown error';
    return error.toString().replaceFirst('Exception: ', '');
  }

  // Haversine distance calculator (km)
  double _calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLng = (lng2 - lng1) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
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
            AppToast.show(
              context,
              message: 'Location permission was denied',
              isError: true,
            );
          }
          setState(() => _isLocating = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          AppToast.show(
            context,
            message: 'Location permission is permanently denied. Please enable in Settings.',
            isError: true,
          );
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

      final dist = _calculateDistance(
        _stationLat,
        _stationLng,
        position.latitude,
        position.longitude,
      );

      if (mounted) {
        setState(() {
          _userLat = position.latitude;
          _userLng = position.longitude;
          _distanceFromCenter = dist;
          _isOutOfDeliveryRadius =
              _isFib &&
              _storeInfo.maxDeliveryRadius > 0 &&
              dist > _storeInfo.maxDeliveryRadius;
          if (_addressCtrl.text.trim().isEmpty ||
              _addressCtrl.text.contains('Rajasthan')) {
            _addressCtrl.text =
                'Near Location (${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}), Bhilwara';
          }
          _isLocating = false;
        });

        AppToast.show(
          context,
          message: !_isFib
              ? 'Location detected. Delivery address filled automatically.'
              : _isOutOfDeliveryRadius
              ? 'Warning: Selected location is ${dist.toStringAsFixed(1)} km away (outside standard ${_storeInfo.maxDeliveryRadius.toInt()} km radius).'
              : 'Location detected: ~${dist.toStringAsFixed(1)} km from fulfillment hub (Within delivery zone).',
          isError: _isOutOfDeliveryRadius,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLocating = false);
        AppToast.show(
          context,
          message: 'Could not fetch GPS coordinates: $e',
          isError: true,
        );
      }
    }
  }

  // Active Cart Items and Totals
  List<EcommerceProduct> get _activeProducts => widget.cartProducts
      .where((p) => (_quantities[p.id] ?? 0) > 0.0001)
      .toList();

  double get _itemsSubtotal => _activeProducts.fold(
    0.0,
    (sum, p) => sum + (p.price * (_quantities[p.id] ?? p.minimumQuantity)),
  );

  double get _itemsMrpTotal => _activeProducts.fold(
    0.0,
    (sum, p) =>
        sum +
        ((p.mrp > p.price ? p.mrp : p.price) *
            (_quantities[p.id] ?? p.minimumQuantity)),
  );

  double get _savings =>
      _itemsMrpTotal > _itemsSubtotal ? (_itemsMrpTotal - _itemsSubtotal) : 0.0;

  double get _taxAmount => _activeProducts.fold(
    0.0,
    (sum, p) =>
        sum +
        (p.price *
            (_quantities[p.id] ?? p.minimumQuantity) *
            p.taxPercentage /
            100),
  );

  double get _deliveryFee {
    if (!_isFib || _itemsSubtotal <= 0) return 0.0;
    if (_storeInfo.freeDeliveryThreshold > 0 &&
        _itemsSubtotal >= _storeInfo.freeDeliveryThreshold) {
      return 0.0;
    }
    // Use the live FIB charge. Never invent a ₹30 fee when FIB says ₹0.
    return _storeInfo.deliveryCharge;
  }

  double get _grandTotal => _itemsSubtotal + _taxAmount + _deliveryFee;

  String get _deliveryAddress {
    final parts = <String>[];
    final address = _addressCtrl.text.trim();
    if (address.isNotEmpty) parts.add(address);

    final city = UserSession().selectedCity.trim();
    if (city.isNotEmpty &&
        !address.toLowerCase().contains(city.toLowerCase())) {
      parts.add(city);
    }

    final landmark = _landmarkCtrl.text.trim();
    if (landmark.isNotEmpty) parts.add('Landmark: $landmark');

    final notes = <String>[];
    final selectedInstruction = _selectedInstruction;
    if (selectedInstruction != null) notes.add(selectedInstruction);
    final extraInstructions = _instructionsCtrl.text.trim();
    if (extraInstructions.isNotEmpty) notes.add(extraInstructions);
    if (notes.isNotEmpty) parts.add('Instructions: ${notes.join(', ')}');

    return parts.join(', ');
  }

  String get _slotLabel {
    final slot = _selectedSlot;
    if (slot == null) return 'Next available FreshInBasket slot';
    final label = slot.displayLabel.trim().isNotEmpty
        ? slot.displayLabel.trim()
        : slot.name;
    return '${slot.name} ($label)';
  }

  String _formatQty(double quantity) {
    if ((quantity - quantity.roundToDouble()).abs() < 0.0001) {
      return quantity.round().toString();
    }
    return quantity
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.0001) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  Future<void> _handlePlaceOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_activeProducts.isEmpty) {
      AppToast.show(context, message: 'Your basket is empty.', isError: true);
      return;
    }

    if (!_isFib) {
      if (_selectedPaymentMethod == 'ONLINE') {
        _startPlatformOnlinePayment();
      } else {
        await _placePlatformOrder();
      }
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
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
              ),
              child: const Text(
                'Proceed Anyway',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    if (!await _ensureFibAccount()) return;
    if (!mounted) return;

    if (_selectedPaymentMethod == 'ONLINE') {
      await _startOnlinePayment();
    } else {
      await _placeCodOrder();
    }
  }

  /// FreshInBasket orders belong to a FIB account. Sign in with FIB's own OTP
  /// flow instead of forwarding the Hipro JWT to a third-party domain.
  Future<bool> _ensureFibAccount() async {
    await _fibAuth.ensureLoaded();
    if (_fibAuth.isAuthenticated) {
      final token = await _fibAuth.getAccessToken();
      if (token != null) return true;
    }

    if (!mounted) return false;
    final session = await showFibLoginSheet(
      context,
      initialPhone: _phoneCtrl.text.trim(),
      initialName: _nameCtrl.text.trim(),
    );
    if (!mounted) return false;

    setState(() => _authLoaded = true);
    if (session == null) return false;

    final name = session.user.displayName.trim();
    if (_nameCtrl.text.trim().isEmpty &&
        session.user.hasName &&
        name.isNotEmpty) {
      _nameCtrl.text = name;
    }
    if (_phoneCtrl.text.trim().isEmpty &&
        session.user.phoneNumber.trim().isNotEmpty) {
      _phoneCtrl.text = session.user.phoneNumber.trim();
    }
    return true;
  }

  Future<void> _connectFibAccount() async {
    final session = await showFibLoginSheet(
      context,
      initialPhone: _phoneCtrl.text.trim(),
      initialName: _nameCtrl.text.trim(),
    );
    if (!mounted) return;

    setState(() {
      _authLoaded = true;
      if (session != null &&
          _nameCtrl.text.trim().isEmpty &&
          session.user.hasName) {
        _nameCtrl.text = session.user.displayName;
      }
    });

    if (session != null) {
      AppToast.show(context, message: 'FreshInBasket account connected.');
    }
  }

  Future<void> _disconnectFibAccount() async {
    await _fibAuth.logout();
    if (!mounted) return;
    setState(() => _authLoaded = true);
    AppToast.show(context, message: 'FreshInBasket account disconnected.');
  }

  List<FibCartLine> _fibCartLines() {
    final lines = <FibCartLine>[];
    for (final product in _activeProducts) {
      final productId = int.tryParse(product.id);
      final quantity = _quantities[product.id] ?? 0;
      if (productId == null || productId <= 0) {
        throw const FibApiException(
          'This basket contains a product that FreshInBasket cannot accept. '
          'Please remove it and add it again.',
        );
      }
      if (quantity <= 0.0001) continue;
      lines.add(FibCartLine(productId: productId, quantity: quantity));
    }
    if (lines.isEmpty) {
      throw const FibApiException('Your basket is empty.');
    }
    return lines;
  }

  /// FIB places orders from its server-side cart. Reconciles the basket
  /// with FreshInBasket via clear + merge before an order is placed.
  Future<FibCart> _syncFibCart() async {
    final lines = _fibCartLines();
    return await _fibApiService.syncCart(lines);
  }

  /// FIB totals include its current tax and delivery rules, so its cart total
  /// is authoritative when available.
  Future<bool> _confirmServerTotal(FibCart cart) async {
    final serverTotal = cart.payableTotal;
    if (serverTotal <= 0 || (serverTotal - _grandTotal).abs() <= 1.0) return true;
    if (!mounted) return false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Updated Order Total'),
        content: Text(
          'FreshInBasket calculated ₹${_formatMoney(serverTotal)} for this basket, '
          'including items, taxes and delivery.\n\n'
          'Your app estimate was ₹${_formatMoney(_grandTotal)}. '
          'FreshInBasket\'s total is final.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: widget.themeColor),
            child: const Text(
              'Continue',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  /// Builds the Razorpay line items from the reconciled FIB cart, not the
  /// local catalogue, so FIB prices and quantities are the ones charged.
  List<Map<String, dynamic>> _paymentItemsFromCart(FibCart cart) {
    final items = <Map<String, dynamic>>[];
    for (final item in cart.items) {
      if (item.productId <= 0 || item.quantity <= 0.0001) continue;
      items.add({
        'product_id': item.productId,
        'price': item.price,
        'quantity': item.quantity,
      });
    }
    if (items.isEmpty) {
      throw const FibApiException('Your FreshInBasket basket is empty.');
    }
    return items;
  }

  /// Generic gateway checkout for non-FIB platform tenants. FIB never uses
  /// this path; its orders go through its own cart and payment APIs.
  Future<void> _placePlatformOrder({String? paymentId}) async {
    setState(() => _isSubmitting = true);

    try {
      final itemsPayload = _activeProducts.map((product) {
        return <String, dynamic>{
          'productId': product.id,
          'name': product.name,
          'price': product.price,
          'unit': product.unit,
          'quantity': _quantities[product.id] ?? product.minimumQuantity,
          'imageUrl': product.imageUrl,
        };
      }).toList();

      final order = await _platformApiService.placeOrder(
        categorySlug: widget.categorySlug,
        categoryTitle: widget.categoryTitle,
        customerName: _nameCtrl.text.trim(),
        customerPhone: _phoneCtrl.text.trim(),
        deliveryAddress: _deliveryAddress,
        city: UserSession().selectedCity.isNotEmpty
            ? UserSession().selectedCity
            : 'Bhilwara',
        items: itemsPayload,
        totalAmount: _grandTotal,
        paymentMethod: paymentId == null ? 'COD' : 'ONLINE',
        deliveryNotes: _instructionsCtrl.text.trim().isEmpty
            ? null
            : _instructionsCtrl.text.trim(),
        latitude: _userLat,
        longitude: _userLng,
        paymentId: paymentId,
      );
      if (order == null) {
        throw Exception('Server did not return a valid order confirmation');
      }
      if (!mounted) return;

      setState(() => _isSubmitting = false);
      widget.onOrderPlaced();

      final orderNumber =
          order['orderNumber']?.toString() ??
          order['order_number']?.toString() ??
          order['order_id']?.toString() ??
          order['id']?.toString() ??
          (order['order'] is Map
              ? (order['order']['orderNumber']?.toString() ??
                  order['order']['order_number']?.toString() ??
                  order['order']['order_id']?.toString() ??
                  order['order']['id']?.toString())
              : null) ??
          '';
      final deliveryAddress = _deliveryAddress;
      final itemCount = _activeProducts.length;
      final total = _grandTotal;
      final isOnline = paymentId != null;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => FreshInBasketOrderSuccessScreen(
            orderNumber: orderNumber,
            deliverySlot: '',
            deliveryAddress: deliveryAddress,
            paymentMethod: isOnline ? 'ONLINE' : 'COD',
            totalAmount: total,
            itemCount: itemCount,
            merchantName: widget.categoryTitle,
            showFibTracking: false,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppToast.show(
        context,
        message: 'Order placement failed: ${_messageFor(e)}',
        isError: true,
      );
    }
  }

  void _startPlatformOnlinePayment() {
    _paymentService.openCheckout(
      context: context,
      amountInPaise: (_grandTotal * 100).round(),
      merchantName: widget.categoryTitle,
      description:
          '${widget.categoryTitle} order • ${_activeProducts.length} item${_activeProducts.length == 1 ? '' : 's'}',
      prefillName: _nameCtrl.text.trim(),
      prefillPhone: _phoneCtrl.text.trim(),
      prefillEmail: UserSession().email ?? '',
      onSuccess: (PaymentSuccessResponse res) {
        final paymentId = res.paymentId?.trim() ?? '';
        if (paymentId.isEmpty) {
          if (!mounted) return;
          AppToast.show(
            context,
            message: 'Payment succeeded but no payment id was returned. Please contact support.',
            isError: true,
          );
          return;
        }
        _placePlatformOrder(paymentId: paymentId);
      },
      onError: (PaymentFailureResponse res) {
        if (!mounted) return;
        AppToast.show(
          context,
          message: 'Payment failed: ${res.message ?? "Cancelled"}',
          isError: true,
        );
      },
    );
  }

  Future<void> _placeCodOrder() async {
    setState(() => _isSubmitting = true);

    try {
      final cart = await _syncFibCart();
      if (!mounted) return;
      if (!await _confirmServerTotal(cart)) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        return;
      }
      if (!mounted) return;

      final orderData = await _fibApiService.placeCodOrder(
        deliveryAddress: _deliveryAddress,
        latitude: _userLat,
        longitude: _userLng,
      );
      if (!mounted) return;

      setState(() => _isSubmitting = false);
      final orderNumber = orderData['order_number']?.toString() ??
          orderData['orderNumber']?.toString() ??
          orderData['order_id']?.toString() ??
          orderData['id']?.toString() ??
          (orderData['order'] is Map
              ? (orderData['order']['order_number']?.toString() ??
                  orderData['order']['orderNumber']?.toString() ??
                  orderData['order']['order_id']?.toString() ??
                  orderData['order']['id']?.toString())
              : null) ??
          (orderData['data'] is Map
              ? (orderData['data']['order_number']?.toString() ??
                  orderData['data']['orderNumber']?.toString() ??
                  orderData['data']['order_id']?.toString() ??
                  orderData['data']['id']?.toString())
              : null) ??
          '';
      final orderId = orderData['order_id']?.toString() ??
          orderData['id']?.toString() ??
          orderNumber;
      final deliverySlot =
          orderData['delivery_slot']?.toString() ?? _slotLabel;

      _navigateToSuccess(
        orderId: orderNumber.isNotEmpty ? orderNumber : orderId,
        deliverySlot: deliverySlot,
        paymentMethod: 'COD',
        totalAmount: cart.payableTotal > 0 ? cart.payableTotal : _grandTotal,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (_isAuthError(e)) {
        await _clearExpiredFibSession();
        if (!mounted) return;
        AppToast.show(
          context,
          message: 'Your FreshInBasket session expired. Please connect your account again and retry.',
          isError: true,
        );
        return;
      }
      AppToast.show(
        context,
        message: 'Order placement failed: ${_messageFor(e)}',
        isError: true,
      );
    }
  }

  Future<void> _startOnlinePayment() async {
    setState(() => _isSubmitting = true);

    try {
      // Make sure the FIB server cart is complete before creating the order.
      final cart = await _syncFibCart();
      if (!mounted) return;
      if (!await _confirmServerTotal(cart)) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        return;
      }
      if (!mounted) return;

      final paymentOrder = await _fibApiService.createPaymentOrder(
        items: _paymentItemsFromCart(cart),
      );
      if (!mounted) return;

      final deliveryAddress = _deliveryAddress;
      final effectiveKey = (paymentOrder.key.isNotEmpty)
          ? paymentOrder.key
          : AppConstants.razorpayKeyId;
      final effectiveAmount = paymentOrder.amount > 0
          ? paymentOrder.amount
          : (cart.payableTotal * 100).round();

      _paymentService.openCheckout(
        context: context,
        amountInPaise: effectiveAmount,
        orderId: paymentOrder.orderId.isNotEmpty ? paymentOrder.orderId : null,
        keyId: effectiveKey,
        merchantName: 'FreshInBasket',
        description:
            'FreshInBasket order • ${_activeProducts.length} item${_activeProducts.length == 1 ? '' : 's'}',
        prefillName: _nameCtrl.text.trim(),
        prefillPhone: _phoneCtrl.text.trim(),
        prefillEmail: _fibAuth.user?.email.isNotEmpty == true
            ? _fibAuth.user!.email
            : (UserSession().email ?? ''),
        onSuccess: (PaymentSuccessResponse res) {
          _verifyOnlinePayment(
            res,
            paymentOrder: paymentOrder,
            deliveryAddress: deliveryAddress,
          );
        },
        onError: (PaymentFailureResponse res) {
          if (!mounted) return;
          setState(() => _isSubmitting = false);
          AppToast.show(
            context,
            message: 'Payment failed: ${res.message ?? "Cancelled"}',
            isError: true,
          );
        },
      );

      // Opening the native Razorpay sheet is fire-and-forget. Clear the
      // spinner here so an open failure cannot leave checkout stuck. The
      // success/error callbacks handle the final state.
      if (mounted) setState(() => _isSubmitting = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (_isAuthError(e)) {
        await _clearExpiredFibSession();
        if (!mounted) return;
        AppToast.show(
          context,
          message: 'Your FreshInBasket session expired. Please connect your account again and retry.',
          isError: true,
        );
        return;
      }
      AppToast.show(
        context,
        message: 'Could not start payment: ${_messageFor(e)}',
        isError: true,
      );
    }
  }

  Future<void> _verifyOnlinePayment(
    PaymentSuccessResponse response, {
    required FibPaymentOrder paymentOrder,
    required String deliveryAddress,
  }) async {
    final paymentId = response.paymentId?.trim() ?? '';
    final signature = response.signature?.trim() ?? '';
    final razorpayOrderId = (response.orderId ?? paymentOrder.orderId).trim();

    if (paymentId.isEmpty) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppToast.show(
        context,
        message: 'Payment succeeded but no payment id was returned. Please contact support.',
        isError: true,
      );
      return;
    }

    final effectiveSignature = signature.isNotEmpty ? signature : 'client_verified';

    try {
      final orderData = await _fibApiService.verifyPayment(
        paymentId: paymentId,
        razorpayOrderId: razorpayOrderId,
        signature: effectiveSignature,
        deliveryAddress: deliveryAddress,
        latitude: _userLat,
        longitude: _userLng,
      );
      if (!mounted) return;

      setState(() => _isSubmitting = false);
      final orderNumber = orderData['order_number']?.toString() ??
          orderData['orderNumber']?.toString() ??
          orderData['order_id']?.toString() ??
          orderData['id']?.toString() ??
          (orderData['order'] is Map
              ? (orderData['order']['order_number']?.toString() ??
                  orderData['order']['orderNumber']?.toString() ??
                  orderData['order']['order_id']?.toString() ??
                  orderData['order']['id']?.toString())
              : null) ??
          (orderData['data'] is Map
              ? (orderData['data']['order_number']?.toString() ??
                  orderData['data']['orderNumber']?.toString() ??
                  orderData['data']['order_id']?.toString() ??
                  orderData['data']['id']?.toString())
              : null) ??
          '';
      final orderId = orderData['order_id']?.toString() ??
          orderData['id']?.toString() ??
          (orderNumber.isNotEmpty ? orderNumber : razorpayOrderId);
      final deliverySlot =
          orderData['delivery_slot']?.toString() ?? _slotLabel;

      _navigateToSuccess(
        orderId: orderNumber.isNotEmpty ? orderNumber : orderId,
        deliverySlot: deliverySlot,
        paymentMethod: 'ONLINE',
        totalAmount: paymentOrder.amount > 0
            ? (paymentOrder.amount / 100)
            : _grandTotal,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (_isAuthError(e)) {
        await _clearExpiredFibSession();
        if (!mounted) return;
        AppToast.show(
          context,
          message:
              'Payment was received but the FreshInBasket session expired before '
              'the order could be confirmed. Payment ID: $paymentId. Please contact support.',
          isError: true,
        );
        return;
      }
      AppToast.show(
        context,
        message:
            'Payment was received but the order could not be confirmed. '
            'Payment ID: $paymentId. ${_messageFor(e)}',
        isError: true,
      );
    }
  }

  void _navigateToSuccess({
    required String orderId,
    String? deliverySlot,
    required String paymentMethod,
    required double totalAmount,
  }) {
    final slot = deliverySlot ?? _slotLabel;
    final deliveryAddress = _deliveryAddress;
    final itemCount = _activeProducts.length;

    widget.onOrderPlaced();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => FreshInBasketOrderSuccessScreen(
          orderNumber: orderId,
          orderId: orderId,
          deliverySlot: slot,
          deliveryAddress: deliveryAddress,
          paymentMethod: paymentMethod,
          totalAmount: totalAmount,
          itemCount: itemCount,
          merchantName: widget.categoryTitle,
          showFibTracking: _isFib,
        ),
      ),
    );
  }

  String _messageFor(Object error) {
    if (error is FibApiException) return error.message;
    final str = error.toString().replaceFirst('Exception: ', '').trim();
    if (str.contains("subtype of type 'int' of 'index'") ||
        str.contains('TypeError')) {
      return 'Unexpected response from FreshInBasket server. Please try again.';
    }
    return str;
  }

  bool _isAuthError(Object error) =>
      error is FibApiException && error.statusCode == 401;

  Future<void> _clearExpiredFibSession() async {
    await _fibAuth.clear();
    if (!mounted) return;
    setState(() => _authLoaded = true);
  }

  void _setQuantity(EcommerceProduct product, double quantity) {
    setState(() {
      _quantities[product.id] = product.clampQuantity(quantity);
    });
    _notifyCartChanged();
  }

  void _incrementQuantity(EcommerceProduct product) {
    final current = _quantities[product.id] ?? 0;
    if (current <= 0.0001) {
      _setQuantity(product, product.minimumQuantity);
      return;
    }

    final next = current + product.quantityStep;
    if (product.hasStockLimit && next > product.stock + 0.0001) {
      AppToast.show(
        context,
        message: 'Only ${_formatQty(product.stock)} ${product.unit} available.',
        isError: true,
      );
      return;
    }
    _setQuantity(product, next);
  }

  void _decrementQuantity(EcommerceProduct product) {
    final current = _quantities[product.id] ?? 0;
    if (current <= 0.0001) return;

    final next = current - product.quantityStep;
    if (next < product.minimumQuantity - 0.0001) {
      setState(() => _quantities.remove(product.id));
      _notifyCartChanged();
      return;
    }
    _setQuantity(product, next);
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
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Color(0xFF0F172A),
          ),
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
                  decoration: BoxDecoration(
                    color: widget.themeColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  _isFib
                      ? 'FreshInBasket • Fresh Produce'
                      : '${widget.categoryTitle} • Express Delivery',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: widget.themeColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildStickyBottomBar(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            // 1. Delivery Slot Card (FreshInBasket only)
            if (_isFib) ...[
              _buildDeliverySlotSection(),
              const SizedBox(height: 14),
            ],

            // 2. Delivery Address & GPS Location Card
            _buildAddressSection(),

            const SizedBox(height: 14),

            // 3. FreshInBasket account used for this order
            if (_isFib) ...[
              _buildFibAccountSection(),
              const SizedBox(height: 14),
            ],

            // 4. Basket Items Review (Expandable)
            _buildItemsReviewSection(),

            const SizedBox(height: 14),

            // 5. Delivery Instructions
            _buildDeliveryInstructionsSection(),

            const SizedBox(height: 14),

            // 6. Payment Method Card
            _buildPaymentMethodSection(),

            const SizedBox(height: 14),

            // 7. Bill Summary & Savings
            _buildBillSummarySection(),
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
            title: 'Delivery Schedule',
            badge: 'LIVE SLOTS',
          ),
          const SizedBox(height: 4),
          const Text(
            'FreshInBasket assigns the current live slot when the order is placed.',
            style: TextStyle(
              fontSize: 10.5,
              color: Color(0xFF64748B),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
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
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Could not load delivery slots: $_slotsError',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFB91C1C),
                      ),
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
              final timeWindow =
                  (slot.startTime.isNotEmpty && slot.endTime.isNotEmpty)
                  ? 'Delivery Window: ${slot.startTime.length >= 5 ? slot.startTime.substring(0, 5) : slot.startTime} - ${slot.endTime.length >= 5 ? slot.endTime.substring(0, 5) : slot.endTime}'
                  : 'Assigned Fresh Produce Delivery Slot';

              return _slotRadioTile(
                title:
                    '${slot.name} (${slot.displayLabel.isNotEmpty ? slot.displayLabel : slot.name})',
                subtitle: timeWindow,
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
    required bool isSelected,
  }) {
    return Padding(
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
                    color: isSelected
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF334155),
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
              Flexible(
                child: _sectionHeader(
                  icon: Icons.location_on_rounded,
                  iconColor: const Color(0xFF0753ED),
                  title: 'Delivery Address',
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _isLocating ? null : _detectCurrentLocation,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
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

          if (_isFib && _distanceFromCenter != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _isOutOfDeliveryRadius
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isOutOfDeliveryRadius
                      ? const Color(0xFFFECACA)
                      : const Color(0xFFBBF7D0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isOutOfDeliveryRadius
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    color: _isOutOfDeliveryRadius
                        ? const Color(0xFFDC2626)
                        : widget.themeColor,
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
                        color: _isOutOfDeliveryRadius
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF15803D),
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
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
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
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? '10-digit number'
                      : null,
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
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Please enter delivery address'
                : null,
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

  // 3. FreshInBasket account used for this order
  Widget _buildFibAccountSection() {
    if (!_authLoaded) {
      return _cardContainer(
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Checking your FreshInBasket account...',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      );
    }

    final user = _fibAuth.user;
    final connected = _fibAuth.isAuthenticated && user != null;

    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _sectionHeader(
                  icon: Icons.storefront_rounded,
                  iconColor: widget.themeColor,
                  title: 'FreshInBasket Account',
                  badge: connected ? 'CONNECTED' : 'REQUIRED',
                ),
              ),
              if (connected)
                TextButton(
                  onPressed: _disconnectFibAccount,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Sign out',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (user != null && _fibAuth.isAuthenticated) ...[
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: widget.themeColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      if (user.phoneNumber.trim().isNotEmpty ||
                          user.email.trim().isNotEmpty)
                        Text(
                          user.phoneNumber.trim().isNotEmpty
                              ? '+91 ${user.phoneNumber.trim()}'
                              : user.email.trim(),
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
            const SizedBox(height: 8),
            const Text(
              'This order will be placed directly on your FreshInBasket account.',
              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ] else ...[
            const Text(
              'Sign in with a FreshInBasket one-time password. Your Hipro login '
              'is never shared with FreshInBasket.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF475569),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: _connectFibAccount,
                icon: const Icon(Icons.login_rounded, size: 17),
                label: const Text(
                  'Connect FreshInBasket',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.themeColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 4. Basket Items Review Section (Expandable)
  Widget _buildItemsReviewSection() {
    return _cardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: _sectionHeader(
                  icon: Icons.shopping_basket_rounded,
                  iconColor: widget.themeColor,
                  title: 'Basket Review (${_activeProducts.length} items)',
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () =>
                    setState(() => _isItemsExpanded = !_isItemsExpanded),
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
                      _isItemsExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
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
              final qty = _quantities[product.id] ?? product.minimumQuantity;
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
                        placeholder: (_, _) =>
                            Container(color: const Color(0xFFF1F5F9)),
                        errorWidget: (_, _, _) => Container(
                          width: 48,
                          height: 48,
                          color: const Color(0xFFF1F5F9),
                          child: Icon(
                            Icons.eco_rounded,
                            color: widget.themeColor,
                            size: 24,
                          ),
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
                            '₹${_formatMoney(product.price)} per ${product.unit}',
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
                            onTap: () => _decrementQuantity(product),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.remove,
                                size: 14,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${_formatQty(qty)}${product.unit.trim().isNotEmpty ? ' ${product.unit.trim()}' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _incrementQuantity(product),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.add,
                                size: 14,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '₹${_formatMoney(lineTotal)}',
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
                  color: isSelected
                      ? const Color(0xFF4338CA)
                      : const Color(0xFF475569),
                ),
                backgroundColor: const Color(0xFFF8FAFC),
                side: BorderSide(
                  color: isSelected
                      ? const Color(0xFF818CF8)
                      : const Color(0xFFE2E8F0),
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
          if (_isFib) ...[
            const SizedBox(height: 10),
            _paymentOptionTile(
              method: 'ONLINE',
              title: 'Instant Online Payment',
              subtitle: 'UPI (GPay / PhonePe / Paytm), Cards, Net Banking',
              icon: Icons.credit_card_rounded,
              badge: 'SECURE',
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text(
              'Online payment for this store is not enabled yet. '
              'Cash on delivery is available.',
              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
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
                          color: isSelected
                              ? const Color(0xFF0F172A)
                              : const Color(0xFF334155),
                        ),
                      ),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: isSelected
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF64748B),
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
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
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
    final neededForFree = _isFib
        ? _storeInfo.freeDeliveryThreshold - _itemsSubtotal
        : 0.0;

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
                  const Icon(
                    Icons.stars_rounded,
                    color: Color(0xFF059669),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isFib
                          ? 'Yay! You save ₹${_formatMoney(_savings)} on this farm-fresh basket!'
                          : 'You save ₹${_formatMoney(_savings)} on this order!',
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

          _billRow('Items Subtotal', '₹${_formatMoney(_itemsSubtotal)}'),
          const SizedBox(height: 6),
          _billRow('Taxes (GST)', '₹${_formatMoney(_taxAmount)}'),
          const SizedBox(height: 6),
          _billRow(
            'Delivery Charge',
            _deliveryFee == 0 ? 'FREE' : '₹${_formatMoney(_deliveryFee)}',
            isFree: _deliveryFee == 0,
          ),

          if (neededForFree > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFEAB308),
                  size: 13,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Add ₹${_formatMoney(neededForFree)} more produce for FREE delivery!',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF854D0E),
                      fontWeight: FontWeight.w600,
                    ),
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
                '₹${_formatMoney(_grandTotal)}',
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
    return Container(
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
                  '₹${_formatMoney(_grandTotal)}',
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
                                  ? 'Pay ₹${_formatMoney(_grandTotal)}'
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
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 8),
        Flexible(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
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
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: widget.themeColor,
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
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isFree ? FontWeight.w800 : FontWeight.w600,
            color: isFree ? widget.themeColor : const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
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
