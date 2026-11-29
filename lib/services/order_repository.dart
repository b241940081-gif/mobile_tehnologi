import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/order_model.dart';
import '../models/service_tariff.dart';
import 'notification_repository.dart';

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
    required ServiceTariff tariff,
    required Map<String, int> quantities,
  }) async {
    final uid = _uid;

    if (address.trim().isEmpty || phone.trim().isEmpty) {
      throw ArgumentError('Хаяг болон утсаа оруулна уу.');
    }

    if (tariff.serviceId != serviceId) {
      throw ArgumentError('Үйлчилгээний тариф тохирохгүй байна.');
    }

    if (quantities.isEmpty) {
      throw ArgumentError('Хийлгэх ажлаа сонгоно уу.');
    }

    final totalPrice = tariff.calculateTotal(quantities);

    if (totalPrice <= 0 || totalPrice > 100000000) {
      throw ArgumentError('Нийт төлбөрийн дүн буруу байна.');
    }

    final tariffItems = <Map<String, dynamic>>[];

    for (final item in tariff.items) {
      final quantity = quantities[item.id] ?? 0;

      if (quantity > 0) {
        tariffItems.add({
          'id': item.id,
          'unitPrice': item.unitPrice,
          'quantity': quantity,
        });
      }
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

    batch.set(orderRef, {
      ...order.toMap(),
      'pricingType': 'tariff',
      'unitPrice': totalPrice,
      'unit': 'order',
      'quantity': 1,
      'callFee': tariff.callFee,
      'tariffItems': tariffItems,
      'totalPrice': totalPrice,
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

  // CUSTOMER: Тарифтай захиалга үүсгэх
  Future<String> createTariffOrder({
    required String serviceId,
    required String address,
    required String phone,
    required DateTime date,
    required String startTime,
    required String endTime,
    required String note,
    required ServiceTariff tariff,
    required Map<String, int> quantities,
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

    final total = tariff.calculateTotal(quantities);

    if (tariff.serviceId != serviceId || total <= 0) {
      throw ArgumentError('Тариф буруу байна.');
    }

    final selected = <Map<String, dynamic>>[
      for (final item in tariff.items)
        if ((quantities[item.id] ?? 0) > 0)
          {
            'id': item.id,
            'unitPrice': item.unitPrice,
            'quantity': quantities[item.id]!,
          },
    ];

    batch.set(orderRef, {
      ...order.toMap(),
      'pricingType': 'tariff',
      'unitPrice': total,
      'unit': 'order',
      'quantity': 1,
      'totalPrice': total,
      'callFee': tariff.callFee,
      'tariffItems': selected,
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

      final startTime = data['startTime'] as String;
      final endTime = data['endTime'] as String;

      if (!RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(arrivalTime)) {
        throw ArgumentError('Ирэх цагийн формат буруу байна.');
      }

      if (arrivalTime.compareTo(startTime) < 0 ||
          arrivalTime.compareTo(endTime) > 0) {
        throw ArgumentError('Ирэх цаг захиалгын хугацаанд багтах ёстой.');
      }

      // Захиалгын төлөвийг шинэчлэх
      transaction.update(ref, {
        'providerId': uid,
        'arrivalTime': arrivalTime,
        'status': 'accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // CUSTOMER-д мэдэгдэл үүсгэх
      NotificationRepository.instance.addOrderNotification(
        transaction: transaction,
        recipientId: data['customerId'] as String,
        orderId: orderId,
        event: 'accepted',
        title: 'Захиалга хүлээн авлаа',
        message: 'Үйлчилгээ үзүүлэгч таны захиалгыг хүлээн авлаа.',
        role: 'customer',
      );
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

  // Захиалгын төлөв өөрчлөх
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

      // Захиалгын төлөв шинэчлэх
      transaction.update(ref, {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final completed = newStatus == 'completed';

      // CUSTOMER-д мэдэгдэл үүсгэх
      NotificationRepository.instance.addOrderNotification(
        transaction: transaction,
        recipientId: data['customerId'] as String,
        orderId: orderId,
        event: newStatus,
        title: completed ? 'Үйлчилгээ дууслаа' : 'Үйлчилгээ эхэллээ',
        message: completed
            ? 'Таны захиалсан үйлчилгээ дууслаа.'
            : 'Үйлчилгээ үзүүлэгч ажлаа эхлүүллээ.',
        role: 'customer',
      );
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

      // Захиалгыг цуцлах
      transaction.update(ref, {
        'status': 'cancelled',
        'cancellationReason': reason.trim(),
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final providerId = data['providerId'];

      // PROVIDER-д мэдэгдэл үүсгэх
      if (providerId is String && providerId.isNotEmpty) {
        NotificationRepository.instance.addOrderNotification(
          transaction: transaction,
          recipientId: providerId,
          orderId: orderId,
          event: 'cancelled',
          title: 'Захиалга цуцлагдлаа',
          message: 'Хэрэглэгч захиалгаа цуцалсан байна.',
          role: 'provider',
        );
      }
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

      // Үнэлгээ хадгалах
      transaction.update(ref, {
        'rating': rating,
        'feedbackType': feedbackType,
        'feedbackComment': feedbackComment.trim(),
        'ratedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final providerId = data['providerId'];

      // PROVIDER-д мэдэгдэл үүсгэх
      if (providerId is String && providerId.isNotEmpty) {
        NotificationRepository.instance.addOrderNotification(
          transaction: transaction,
          recipientId: providerId,
          orderId: orderId,
          event: 'rated',
          title: 'Шинэ үнэлгээ ирлээ',
          message: 'Хэрэглэгч таны үйлчилгээнд үнэлгээ өглөө.',
          role: 'provider',
        );
      }
    });
  }

  // Захиалгуудыг огноогоор эрэмбэлэх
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
