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
}
