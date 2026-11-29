import 'package:flutter/material.dart';

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/order_repository.dart';
import '../services/auth_service.dart';
import '../models/service_item.dart';

// Захиалгын төлөвүүд
enum OrderStatus { pending, accepted, inProgress, completed, cancelled }

// Захиалгын төлөвийн нэр болон өнгө
extension OrderStatusInfo on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Хүлээгдэж буй';
      case OrderStatus.accepted:
        return 'Хүлээн авсан';
      case OrderStatus.inProgress:
        return 'Гүйцэтгэж буй';
      case OrderStatus.completed:
        return 'Дууссан';
      case OrderStatus.cancelled:
        return 'Цуцлагдсан';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.pending:
        return const Color(0xFFF59E0B);
      case OrderStatus.accepted:
        return const Color(0xFF2563EB);
      case OrderStatus.inProgress:
        return const Color(0xFF0EA5E9);
      case OrderStatus.completed:
        return const Color(0xFF16A34A);
      case OrderStatus.cancelled:
        return const Color(0xFFDC2626);
    }
  }
}

// Захиалгын модель
class MockOrder {
  final String id;
  final String serviceId;
  final DateTime? createdAt;
  final String service;
  String address;
  String phone;
  final String startTime;
  final String endTime;
  String note;
  final String customerId;

  final IconData icon;
  final DateTime date;

  String? providerId;
  String? arrivalTime;

  OrderStatus status;

  // Үнэлгээ
  int? rating;
  String? feedbackType;
  String? feedbackComment;
  DateTime? ratedAt;

  // Цуцлалт
  String? cancellationReason;
  DateTime? cancelledAt;

  MockOrder({
    required this.id,
    this.serviceId = '',
    this.createdAt,
    required this.service,
    required this.icon,
    required this.address,
    required this.phone,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.note,
    required this.status,
    required this.customerId,
    this.providerId,
    this.arrivalTime,
    this.rating,
    this.feedbackType,
    this.feedbackComment,
    this.ratedAt,
    this.cancellationReason,
    this.cancelledAt,
  });

  bool get isRated => rating != null;

  bool get canCancel =>
      status == OrderStatus.pending || status == OrderStatus.accepted;

  // Захиалгыг JSON болгон хувиргах
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serviceId': serviceId,
      'createdAt': createdAt?.toIso8601String(),
      'service': service,
      'address': address,
      'phone': phone,
      'date': date.toIso8601String(),
      'startTime': startTime,
      'endTime': endTime,
      'note': note,
      'customerId': customerId,
      'providerId': providerId,
      'arrivalTime': arrivalTime,
      'status': status.name,
      'rating': rating,
      'feedbackType': feedbackType,
      'feedbackComment': feedbackComment,
      'ratedAt': ratedAt?.toIso8601String(),
      'cancellationReason': cancellationReason,
      'cancelledAt': cancelledAt?.toIso8601String(),
    };
  }

  // JSON өгөгдлөөс захиалга сэргээх
  factory MockOrder.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;

    final restoredStatus = OrderStatus.values.firstWhere(
      (status) => status.name == statusName,
      orElse: () => OrderStatus.pending,
    );

    return MockOrder(
      id: json['id'] as String,
      serviceId: json['serviceId'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      service: json['service'] as String,
      icon: _iconForService(json['service'] as String),
      address: json['address'] as String,
      phone: json['phone'] as String,
      date: DateTime.parse(json['date'] as String),
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      note: json['note'] as String? ?? '',
      customerId: json['customerId'] as String? ?? '',
      providerId: json['providerId'] as String?,
      arrivalTime: json['arrivalTime'] as String?,
      status: restoredStatus,
      rating: (json['rating'] as num?)?.toInt(),
      feedbackType: json['feedbackType'] as String?,
      feedbackComment: json['feedbackComment'] as String?,
      ratedAt: json['ratedAt'] == null
          ? null
          : DateTime.parse(json['ratedAt'] as String),
      cancellationReason: json['cancellationReason'] as String?,
      cancelledAt: json['cancelledAt'] == null
          ? null
          : DateTime.parse(json['cancelledAt'] as String),
    );
  }

  // Үйлчилгээний нэрээр icon сэргээх
  static IconData _iconForService(String service) {
    switch (service) {
      case 'Ус хүргэлт':
        return Icons.water_drop_rounded;

      case 'Шатахуун хүргэлт':
        return Icons.local_gas_station_rounded;

      case 'Хог тээвэр':
        return Icons.delete_outline_rounded;

      case 'Цахилгааны үйлчилгээ':
        return Icons.electrical_services_rounded;

      case 'Ачаа тээвэр':
      case 'Ачаа зөөвөр':
      case 'Ачаа сав баглаа боодол':
        return Icons.local_shipping_rounded;

      case 'Зүлэг хадах':
        return Icons.grass_rounded;

      default:
        return Icons.home_repair_service_rounded;
    }
  }
}

class MockOrders extends ChangeNotifier {
  MockOrders._();
  static final instance = MockOrders._();
  final List<MockOrder> orders = [];
  final _db = FirebaseFirestore.instance;
  final _repo = OrderRepository.instance;
  StreamSubscription<User?>? _auth;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _provider;
  StreamSubscription<List<MockOrder>>? _own, _pending;
  List<MockOrder> _owned = [], _available = [];
  int _session = 0, _pendingVersion = 0;
  String? error;

  Future<void> loadOrders() async {
    _auth ??= FirebaseAuth.instance.authStateChanges().listen(_connect);
  }

  Future<void> _connect(User? user) async {
    final version = ++_session;
    ++_pendingVersion;
    final own = _own, pending = _pending, provider = _provider;
    _own = null;
    _pending = null;
    _provider = null;
    orders.clear();
    _owned = [];
    _available = [];
    error = null;
    notifyListeners();
    try {
      await own?.cancel();
      await pending?.cancel();
      await provider?.cancel();
      if (user == null || version != _session) return;
      final profile = await AuthService.instance.getUserData(user.uid);
      if (version != _session) return;
      final collection = _db.collection('orders');
      if (profile.isAdmin) {
        _listenOwn(collection, version);
      } else if (profile.isCustomer) {
        _listenOwn(
          collection.where('customerId', isEqualTo: user.uid),
          version,
        );
      } else if (profile.isProvider) {
        _listenOwn(
          collection.where('providerId', isEqualTo: user.uid),
          version,
        );
        _provider = _db
            .collection('providers')
            .doc(user.uid)
            .snapshots()
            .listen((doc) {
              if (version != _session) return;
              final data = doc.data();
              final ids = data?['isAvailable'] == true
                  ? (data?['serviceIds'] as List? ?? []).cast<String>()
                  : <String>[];
              _watchPending(ids, version);
            }, onError: (Object e) => _fail(version, e));
      }
    } catch (e) {
      _fail(version, e);
    }
  }

  void _listenOwn(Query<Map<String, dynamic>> query, int version) {
    _own = query
        .snapshots()
        .asyncMap((snapshot) => _convert(snapshot, true))
        .listen((items) {
          if (version != _session) return;
          _owned = items;
          _publish();
        }, onError: (Object e) => _fail(version, e));
  }

  Future<void> _watchPending(List<String> ids, int version) async {
    final generation = ++_pendingVersion;
    final previous = _pending;
    _pending = null;
    _available = [];
    _publish();
    await previous?.cancel();
    if (version != _session || generation != _pendingVersion || ids.isEmpty) {
      return;
    }
    _pending = _db
        .collection('orders')
        .where('status', isEqualTo: 'pending')
        .where('serviceId', whereIn: ids)
        .snapshots()
        .asyncMap((snapshot) => _convert(snapshot, false))
        .listen(
          (items) {
            if (version != _session || generation != _pendingVersion) return;
            _available = items;
            _publish();
          },
          onError: (Object e) {
            if (generation == _pendingVersion) _fail(version, e);
          },
        );
  }

  Future<List<MockOrder>> _convert(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    bool privateDetails,
  ) async {
    return Future.wait(
      snapshot.docs.map((doc) async {
        final data = doc.data();
        final details = privateDetails
            ? await _repo.getOrderDetails(doc.id)
            : <String, dynamic>{};
        final service = services.firstWhere((s) => s.id == data['serviceId']);
        final status = data['status'] == 'in_progress'
            ? 'inProgress'
            : data['status'];
        return MockOrder(
          id: doc.id,
          serviceId: data['serviceId'] as String,
          createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
          service: service.title,
          icon: service.icon,
          address:
              details['address'] as String? ?? 'Хүлээн авсны дараа харагдана',
          phone: details['phone'] as String? ?? '',
          note: details['note'] as String? ?? '',
          customerId: data['customerId'] as String,
          providerId: data['providerId'] as String?,
          date: (data['date'] as Timestamp).toDate(),
          startTime: data['startTime'] as String,
          endTime: data['endTime'] as String,
          arrivalTime: data['arrivalTime'] as String?,
          status: OrderStatus.values.byName(status as String),
          rating: data['rating'] as int?,
          feedbackType: data['feedbackType'] as String?,
          feedbackComment: data['feedbackComment'] as String?,
          ratedAt: (data['ratedAt'] as Timestamp?)?.toDate(),
          cancellationReason: data['cancellationReason'] as String?,
          cancelledAt: (data['cancelledAt'] as Timestamp?)?.toDate(),
        );
      }),
    );
  }

  void _publish() {
    final old = {for (final o in orders) o.id: o};
    final merged = {
      for (final o in _available) o.id: o,
      for (final o in _owned) o.id: o,
    };
    final next = merged.values.map((fresh) {
      final o = old[fresh.id];
      if (o == null) return fresh;
      o.address = fresh.address;
      o.phone = fresh.phone;
      o.note = fresh.note;
      o.providerId = fresh.providerId;
      o.arrivalTime = fresh.arrivalTime;
      o.status = fresh.status;
      o.rating = fresh.rating;
      o.feedbackType = fresh.feedbackType;
      o.feedbackComment = fresh.feedbackComment;
      o.ratedAt = fresh.ratedAt;
      o.cancellationReason = fresh.cancellationReason;
      o.cancelledAt = fresh.cancelledAt;
      return o;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    orders
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  void _fail(int version, Object e) {
    if (version != _session) return;
    error = e.toString();
    debugPrint('Firestore orders error: $e');
    notifyListeners();
  }

  Future<void> acceptOrder(MockOrder order, String arrivalTime) =>
      _repo.acceptOrder(orderId: order.id, arrivalTime: arrivalTime);

  Future<void> advanceOrder(MockOrder order) async {
    if (order.status == OrderStatus.accepted) {
      await _repo.startOrder(order.id);
    } else if (order.status == OrderStatus.inProgress) {
      await _repo.completeOrder(order.id);
    } else {
      throw StateError('Захиалгын төлөв тохирохгүй.');
    }
  }

  Future<bool> cancelOrder({
    required MockOrder order,
    required String reason,
  }) async {
    try {
      await _repo.cancelOrder(orderId: order.id, reason: reason);
      return true;
    } catch (e) {
      debugPrint('Cancel order: $e');
      return false;
    }
  }

  Future<bool> submitRating({
    required MockOrder order,
    required int rating,
    required String feedbackType,
    required String comment,
  }) async {
    try {
      await _repo.rateOrder(
        orderId: order.id,
        rating: rating,
        feedbackType: feedbackType,
        feedbackComment: comment,
      );
      return true;
    } catch (e) {
      debugPrint('Rate order: $e');
      return false;
    }
  }
}
