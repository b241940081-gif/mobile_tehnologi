import 'package:flutter_test/flutter_test.dart';
import 'package:tusgo_v2/models/order_model.dart';

void main() {
  OrderModel createTestOrder({
    String status = 'pending',
    String? providerId,
    String? arrivalTime,
    int? rating,
  }) {
    return OrderModel(
      id: 'test-order-001',
      customerId: 'test-customer-001',
      providerId: providerId,
      serviceId: 'water',
      date: DateTime(2026, 12, 1),
      startTime: '10:00',
      endTime: '14:00',
      arrivalTime: arrivalTime,
      status: status,
      rating: rating,
    );
  }

  group('TusGo Order Model Tests', () {
    test('New order has pending status', () {
      final order = createTestOrder();

      expect(order.isPending, isTrue);
      expect(order.providerId, isNull);
      expect(order.arrivalTime, isNull);
      expect(order.rating, isNull);
    });

    test('Accepted order contains provider and arrival time', () {
      final order = createTestOrder(
        status: 'accepted',
        providerId: 'test-provider-001',
        arrivalTime: '11:00',
      );

      expect(order.isAccepted, isTrue);
      expect(order.providerId, 'test-provider-001');
      expect(order.arrivalTime, '11:00');
    });

    test('In progress order has correct status', () {
      final order = createTestOrder(status: 'in_progress');

      expect(order.isInProgress, isTrue);
      expect(order.canCancel, isFalse);
    });

    test('Completed order has correct status', () {
      final order = createTestOrder(status: 'completed');

      expect(order.isCompleted, isTrue);
      expect(order.isPending, isFalse);
    });

    test('Pending and accepted orders can be cancelled', () {
      final pending = createTestOrder();

      final accepted = createTestOrder(status: 'accepted');

      expect(pending.canCancel, isTrue);
      expect(accepted.canCancel, isTrue);
    });

    test('Completed order cannot be cancelled', () {
      final order = createTestOrder(status: 'completed');

      expect(order.canCancel, isFalse);
    });

    test('Completed unrated order can be rated', () {
      final order = createTestOrder(status: 'completed');

      expect(order.canRate, isTrue);
    });

    test('Rated order cannot be rated again', () {
      final order = createTestOrder(status: 'completed', rating: 9);

      expect(order.rating, 9);
      expect(order.canRate, isFalse);
    });

    test('Cancelled order cannot be cancelled or rated', () {
      final order = createTestOrder(status: 'cancelled');

      expect(order.isCancelled, isTrue);
      expect(order.canCancel, isFalse);
      expect(order.canRate, isFalse);
    });
  });
}
