import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/order_model.dart';
import '../models/service_price.dart';

class OrderRepository {
  OrderRepository._();

  static final OrderRepository instance = OrderRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('orders');

  CollectionReference<Map<String, dynamic>> get _details =>
      _db.collection('order_details');

  String get _uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Хэрэглэгч нэвтрээгүй байна.');
    }

    return user.uid;
  }

  // CUSTOMER: Захиалга үүсгэх
  Future<String> createOrder({
    required String serviceId,
    required String address,
    required String phone,
    required DateTime date,
    required String startTime,
    required String endTime,
    required String note,
    required ServicePrice price,
    required int quantity,
  }) async {
    final uid = _uid;

    if (address.trim().isEmpty || phone.trim().isEmpty) {
      throw ArgumentError('Хаяг болон утсаа оруулна уу.');
    }

    final orderRef = _orders.doc();

    final order = OrderModel(
      id: orderRef.id,
      customerId: uid,
      serviceId: serviceId,
      date: date,
      startTime: startTime,
      endTime: endTime,
    );

    final batch = _db.batch();

    if (price.serviceId != serviceId ||
        quantity < 1 ||
        quantity > 100000 ||
        (!price.isQuantity && quantity != 1)) {
      throw ArgumentError('Үнийн мэдээлэл буруу.');
    }
    batch.set(orderRef, {
      ...order.toMap(),
      'pricingType': price.pricingType,
      'unitPrice': price.unitPrice,
      'unit': price.unit,
      'quantity': quantity,
      'totalPrice': price.calculateTotal(quantity),
    });

    batch.set(_details.doc(orderRef.id), {
      'customerId': uid,
      'address': address.trim(),
      'phone': phone.trim(),
      'note': note.trim(),
    });

    await batch.commit();

    return orderRef.id;
  }

  // CUSTOMER: Өөрийн захиалгууд
  Stream<List<OrderModel>> watchCustomerOrders() {
    return _orders
        .where('customerId', isEqualTo: _uid)
        .snapshots()
        .map(_convertOrders);
  }

  // PROVIDER: Боломжит шинэ захиалгууд
  Stream<List<OrderModel>> watchAvailableOrders(List<String> serviceIds) {
    if (serviceIds.isEmpty) {
      return Stream.value(<OrderModel>[]);
    }

    return _orders
        .where('status', isEqualTo: 'pending')
        .where('serviceId', whereIn: serviceIds)
        .snapshots()
        .map(_convertOrders);
  }

  // PROVIDER: Өөрийн хүлээн авсан захиалгууд
  Stream<List<OrderModel>> watchProviderOrders() {
    return _orders
        .where('providerId', isEqualTo: _uid)
        .snapshots()
        .map(_convertOrders);
  }

  // ADMIN: Бүх захиалга
  Stream<List<OrderModel>> watchAllOrders() {
    return _orders.snapshots().map(_convertOrders);
  }

  // Нэг захиалгын өөрчлөлтийг хянах
  Stream<OrderModel> watchOrder(String orderId) {
    return _orders
        .doc(orderId)
        .snapshots()
        .map((doc) => OrderModel.fromFirestore(doc));
  }

  // Захиалгын хувийн мэдээлэл
  Future<Map<String, dynamic>> getOrderDetails(String orderId) async {
    final doc = await _details.doc(orderId).get();

    if (!doc.exists) {
      throw StateError('Захиалгын мэдээлэл олдсонгүй.');
    }

    return doc.data()!;
  }

  // PROVIDER: Захиалга хүлээн авах
  Future<void> acceptOrder({
    required String orderId,
    required String arrivalTime,
  }) async {
    final uid = _uid;
    final ref = _orders.doc(orderId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        throw StateError('Захиалга олдсонгүй.');
      }

      final data = snapshot.data()!;

      if (data['status'] != 'pending' || data['providerId'] != null) {
        throw StateError('Захиалгыг өөр үйлчилгээ үзүүлэгч авсан байна.');
      }

      transaction.update(ref, {
        'providerId': uid,
        'arrivalTime': arrivalTime,
        'status': 'accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // PROVIDER: Үйлчилгээ эхлүүлэх
  Future<void> startOrder(String orderId) async {
    await _changeProviderStatus(
      orderId: orderId,
      expectedStatus: 'accepted',
      newStatus: 'in_progress',
    );
  }

  // PROVIDER: Үйлчилгээ дуусгах
  Future<void> completeOrder(String orderId) async {
    await _changeProviderStatus(
      orderId: orderId,
      expectedStatus: 'in_progress',
      newStatus: 'completed',
    );
  }

  Future<void> _changeProviderStatus({
    required String orderId,
    required String expectedStatus,
    required String newStatus,
  }) async {
    final uid = _uid;
    final ref = _orders.doc(orderId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Захиалга олдсонгүй.');
      }

      if (data['providerId'] != uid) {
        throw StateError('Энэ захиалга таных биш байна.');
      }

      if (data['status'] != expectedStatus) {
        throw StateError('Захиалгын төлөв тохирохгүй байна.');
      }

      transaction.update(ref, {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // CUSTOMER: Захиалга цуцлах
  Future<void> cancelOrder({
    required String orderId,
    required String reason,
  }) async {
    final uid = _uid;
    final ref = _orders.doc(orderId);

    if (reason.trim().isEmpty) {
      throw ArgumentError('Цуцлах шалтгаанаа оруулна уу.');
    }

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Захиалга олдсонгүй.');
      }

      if (data['customerId'] != uid) {
        throw StateError('Энэ захиалга таных биш байна.');
      }

      if (data['status'] != 'pending' && data['status'] != 'accepted') {
        throw StateError('Захиалгыг цуцлах боломжгүй.');
      }

      transaction.update(ref, {
        'status': 'cancelled',
        'cancellationReason': reason.trim(),
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // CUSTOMER: Үнэлгээ өгөх
  Future<void> rateOrder({
    required String orderId,
    required int rating,
    required String feedbackType,
    required String feedbackComment,
  }) async {
    if (rating < 1 || rating > 10) {
      throw ArgumentError('Үнэлгээ 1-10 хооронд байна.');
    }

    final uid = _uid;
    final ref = _orders.doc(orderId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Захиалга олдсонгүй.');
      }

      if (data['customerId'] != uid) {
        throw StateError('Энэ захиалга таных биш байна.');
      }

      if (data['status'] != 'completed' || data['rating'] != null) {
        throw StateError('Үнэлгээ өгөх боломжгүй байна.');
      }

      transaction.update(ref, {
        'rating': rating,
        'feedbackType': feedbackType,
        'feedbackComment': feedbackComment.trim(),
        'ratedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  List<OrderModel> _convertOrders(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final orders = snapshot.docs.map(OrderModel.fromFirestore).toList();

    orders.sort((a, b) {
      final aDate = a.createdAt ?? a.date;
      final bDate = b.createdAt ?? b.date;

      return bDate.compareTo(aDate);
    });

    return orders;
  }
}
