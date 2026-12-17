import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipro_app/features/platform/data/fib_auth_service.dart';
import 'package:hipro_app/features/platform/models/ecommerce_product_model.dart';
import 'package:hipro_app/features/platform/models/freshinbasket_models.dart';

void main() {
  group('EcommerceProduct', () {
    test('parses FIB string prices, unit objects and fractional steps', () {
      final product = EcommerceProduct.fromJson({
        'id': 102,
        'name': 'Sweet Lime (Mausmi)',
        'price': '50.00',
        'mrp': '60.00',
        'unit': {'id': 1, 'name': 'kg', 'slug': 'kg'},
        'stock': 50,
        'order_step': '0.50',
        'min_order_qty': '0.00',
        'tax_percentage': '5.00',
        'category_names': ['fruits'],
        'image_url': 'https://example.com/lime.jpg',
        'is_active': true,
      });

      expect(product.id, '102');
      expect(product.name, 'Sweet Lime (Mausmi)');
      expect(product.price, 50);
      expect(product.mrp, 60);
      expect(product.unit, 'kg');
      expect(product.category, 'Fruits');
      expect(product.quantityStep, 0.5);
      expect(product.minimumQuantity, 0.5);
      expect(product.taxPercentage, 5);
      expect(product.inStock, isTrue);
    });

    test('clamps quantities to the step, stock and minimum', () {
      final product = EcommerceProduct.fromJson({
        'id': 1,
        'name': 'Tomato',
        'price': 40,
        'stock': 15,
        'order_step': 0.5,
        'min_order_qty': 0,
      });

      expect(product.clampQuantity(0.1), 0.5);
      expect(product.clampQuantity(1.0), 1.0);
      expect(product.clampQuantity(100), 15.0);
    });

    test(
      'marks zero-stock products unavailable and absent stock as available',
      () {
        final soldOut = EcommerceProduct.fromJson({
          'id': 1,
          'name': 'Sold out',
          'price': '10.00',
          'stock': 0,
        });
        final unlimited = EcommerceProduct.fromJson({
          'id': 2,
          'name': 'Unlimited',
          'price': '10.00',
        });

        expect(soldOut.inStock, isFalse);
        expect(unlimited.inStock, isTrue);
      },
    );
  });

  group('FibCart', () {
    test('parses a list response and normalises empty variants to null', () {
      final cart = FibCart.fromJson([
        {
          'items': [
            {
              'id': 11,
              'product': 102,
              'name': 'Sweet Lime',
              'price': '50.00',
              'quantity': '0.50',
              'unit': {'name': 'kg'},
              'tax_percentage': '5.00',
              'order_step': '0.50',
              'min_order_qty': '0.00',
              'stock': 50,
              'sub_product': null,
            },
            {
              'id': 12,
              'product': 25,
              'name': 'Tomato',
              'price': '40.00',
              'quantity': '1.00',
              'unit': 'kg',
              'sub_product': 0,
            },
          ],
        },
      ]);

      expect(cart.items.length, 2);
      expect(cart.items[0].productId, 102);
      expect(cart.items[0].subProductId, isNull);
      expect(cart.items[0].quantity, 0.5);
      expect(cart.items[1].subProductId, isNull);
      expect(cart.computedSubtotal, 65);
      expect(cart.computedTax, 1.25);
      expect(cart.payableTotal, 66.25);
    });

    test('keeps numeric sub-product ids', () {
      final cart = FibCart.fromJson({
        'items': [
          {
            'product': 10,
            'name': 'Variant',
            'price': 20,
            'quantity': 1,
            'sub_product': {'id': 7},
          },
        ],
      });

      expect(cart.items.single.subProductId, 7);
    });

    test('prefers server totals over local arithmetic', () {
      final cart = FibCart.fromJson({
        'items': [
          {
            'product': 1,
            'name': 'Item',
            'price': 50,
            'quantity': 1,
            'tax_percentage': 5,
          },
        ],
        'subtotal': '50.00',
        'delivery_charge': '10.00',
        'grand_total': '62.50',
        'free_delivery_threshold': '200.00',
      });

      expect(cart.payableTotal, 62.5);
      expect(cart.deliveryCharge, 10);
      expect(cart.freeDeliveryThreshold, 200);
    });

    test('handles an empty cart response', () {
      final cart = FibCart.fromJson(<dynamic>[]);
      expect(cart.items, isEmpty);
      expect(cart.payableTotal, 0);
    });
  });

  group('FibPaymentOrder', () {
    test('parses Razorpay order fields from strings and numbers', () {
      final fromNumbers = FibPaymentOrder.fromJson({
        'key': 'rzp_test_123',
        'amount': 6650,
        'currency': 'INR',
        'order_id': 'order_abc',
      });
      final fromStrings = FibPaymentOrder.fromJson({
        'key': 'rzp_test_123',
        'amount': '6650',
        'order_id': 'order_abc',
      });

      expect(fromNumbers.key, 'rzp_test_123');
      expect(fromNumbers.amount, 6650);
      expect(fromNumbers.currency, 'INR');
      expect(fromNumbers.orderId, 'order_abc');
      expect(fromStrings.amount, 6650);
      expect(fromStrings.currency, 'INR');
    });
  });

  group('FibAuth models', () {
    test('reads the user returned by FIB login', () {
      final user = FibUser.fromJson({
        'id': 5,
        'username': 'Asha',
        'email': 'asha@example.com',
        'phone_number': '9876543210',
      });

      expect(user.id, '5');
      expect(user.hasName, isTrue);
      expect(user.displayName, 'Asha');
      expect(user.phoneNumber, '9876543210');
    });

    test('falls back to phone or a generic display name', () {
      expect(
        const FibUser(phoneNumber: '9876543210').displayName,
        '9876543210',
      );
      expect(const FibUser().displayName, 'FreshInBasket customer');
    });

    test('extracts error from list responses without throwing index error', () {
      final dioErr = DioException(
        requestOptions: RequestOptions(path: '/api/v1/payment/cod/'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/payment/cod/'),
          statusCode: 400,
          data: ['Cart cannot be empty', 'Please add items'],
        ),
      );
      final ex = fibExceptionFromDio(dioErr);
      expect(ex.message, 'Cart cannot be empty');
      expect(ex.statusCode, 400);
    });
  });

  group('FibOrder & FibOrderItem', () {
    test('parses FIB order with items and calculates tracking steps', () {
      final json = {
        'id': 789,
        'order_number': 'ORD-98765',
        'status': 'OUT_FOR_DELIVERY',
        'subtotal': '250.00',
        'delivery_charge': '30.00',
        'total_amount': '280.00',
        'delivery_address': 'Flat 101, Green Heights, Bhilwara',
        'delivery_slot': 'Morning (07:00 - 10:00)',
        'is_paid': true,
        'payment_method': 'ONLINE',
        'created_at': '2026-11-18T10:30:00Z',
        'items': [
          {
            'id': 1,
            'product': {'id': 10, 'name': 'Fresh Apples', 'image_url': 'https://example.com/apple.jpg'},
            'quantity': '2.0',
            'unit_name': 'kg',
            'unit_price': '100.00',
            'total_price': '200.00',
          },
          {
            'id': 2,
            'product_id': 20,
            'product_name': 'Fresh Mint (Pudina)',
            'quantity': 1,
            'unit': 'bunch',
            'price': '50.00',
          },
        ],
      };

      final order = FibOrder.fromJson(json);

      expect(order.id, 789);
      expect(order.orderNumber, 'ORD-98765');
      expect(order.displayOrderNumber, 'ORD-98765');
      expect(order.status, 'OUT_FOR_DELIVERY');
      expect(order.statusDisplay, 'Out for Delivery');
      expect(order.trackingStepIndex, 2);
      expect(order.isCancellable, isFalse);
      expect(order.isDelivered, isFalse);
      expect(order.isCancelled, isFalse);
      expect(order.subtotal, 250.0);
      expect(order.deliveryCharge, 30.0);
      expect(order.totalAmount, 280.0);
      expect(order.isPaid, isTrue);
      expect(order.items.length, 2);

      final item1 = order.items[0];
      expect(item1.productId, 10);
      expect(item1.productName, 'Fresh Apples');
      expect(item1.quantity, 2.0);
      expect(item1.unitName, 'kg');
      expect(item1.unitPrice, 100.0);
      expect(item1.totalPrice, 200.0);

      final item2 = order.items[1];
      expect(item2.productId, 20);
      expect(item2.productName, 'Fresh Mint (Pudina)');
      expect(item2.quantity, 1.0);
      expect(item2.unitName, 'bunch');
      expect(item2.unitPrice, 50.0);
      expect(item2.totalPrice, 50.0);
    });

    test('marks PENDING and CONFIRMED orders as cancellable', () {
      final pending = FibOrder.fromJson({'id': 1, 'status': 'PENDING'});
      final confirmed = FibOrder.fromJson({'id': 2, 'status': 'CONFIRMED'});
      final cancelled = FibOrder.fromJson({'id': 3, 'status': 'CANCELLED'});

      expect(pending.isCancellable, isTrue);
      expect(pending.trackingStepIndex, 0);

      expect(confirmed.isCancellable, isTrue);
      expect(confirmed.trackingStepIndex, 1);

      expect(cancelled.isCancellable, isFalse);
      expect(cancelled.isCancelled, isTrue);
      expect(cancelled.trackingStepIndex, -1);
    });
  });
}
