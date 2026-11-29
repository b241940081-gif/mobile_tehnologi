import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/notification_repository.dart';
import '../services/auth_service.dart';
import 'mock_orders.dart';
import 'mock_services.dart';

enum NotificationRole { customer, provider }

class AppNotification {
  final String id;
  final NotificationRole role;
  final String title;
  final String message;
  final DateTime createdAt;
  final String? orderId;

  bool isRead;

  AppNotification({
    required this.id,
    required this.role,
    required this.title,
    required this.message,
    required this.createdAt,
    this.orderId,
    this.isRead = false,
  });

  factory AppNotification.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final timestamp = data['createdAt'];

    return AppNotification(
      id: doc.id,
      role: data['role'] == 'provider'
          ? NotificationRole.provider
          : NotificationRole.customer,
      title: data['title'] as String? ?? '',
      message: data['message'] as String? ?? '',
      orderId: data['orderId'] as String?,
      createdAt: timestamp is Timestamp ? timestamp.toDate() : DateTime.now(),
      isRead: data['isRead'] == true,
    );
  }
}

class MockNotifications extends ChangeNotifier {
  MockNotifications._();

  static final MockNotifications instance = MockNotifications._();

  final _repository = NotificationRepository.instance;
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  final List<AppNotification> _notifications = [];
  final Set<String> _processing = {};

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _notificationSubscription;

  int _session = 0;

  String? _providerUid;

  bool _notificationsReady = false;
  bool isLoading = false;

  String? error;

  Future<void> loadNotifications() async {
    if (_authSubscription != null) return;

    MockOrders.instance.addListener(_syncNewOrders);
    MockServices.instance.addListener(_syncNewOrders);

    _authSubscription = _auth.authStateChanges().listen((user) {
      unawaited(_connect(user));
    });
  }

  Future<void> _connect(User? user) async {
    final session = ++_session;

    final previous = _notificationSubscription;

    _notificationSubscription = null;
    _providerUid = null;
    _notificationsReady = false;

    _processing.clear();
    _notifications.clear();

    error = null;
    isLoading = user != null;

    notifyListeners();

    await previous?.cancel();

    if (session != _session || user == null) return;

    try {
      final profile = await AuthService.instance.getUserData(user.uid);

      if (session != _session || _auth.currentUser?.uid != user.uid) {
        return;
      }

      if (profile.isProvider) {
        _providerUid = user.uid;
      }

      _notificationSubscription = _repository.watchNotifications().listen(
        (snapshot) {
          if (session != _session || _auth.currentUser?.uid != user.uid) {
            return;
          }

          _notifications
            ..clear()
            ..addAll(snapshot.docs.map(AppNotification.fromFirestore));

          _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          _notificationsReady = true;
          isLoading = false;
          error = null;

          notifyListeners();
          _syncNewOrders();
        },
        onError: (Object exception) {
          if (session != _session) return;

          _notificationsReady = false;
          isLoading = false;
          error = 'Мэдэгдэл авах боломжгүй байна.';

          debugPrint('Notification error: $exception');

          notifyListeners();
        },
      );
    } catch (exception) {
      if (session != _session) return;

      isLoading = false;
      error = 'Мэдэгдэл ачаалахад алдаа гарлаа.';

      debugPrint('Notification connection: $exception');

      notifyListeners();
    }
  }

  // Provider-д боломжит шинэ захиалгыг мэдэгдэх
  void _syncNewOrders() {
    final uid = _providerUid;

    if (uid == null || _auth.currentUser?.uid != uid || !_notificationsReady) {
      return;
    }

    for (final order in MockOrders.instance.orders) {
      if (order.status != OrderStatus.pending ||
          order.providerId != null ||
          order.createdAt == null ||
          !MockServices.instance.isActive(order.serviceId)) {
        continue;
      }

      final notificationId = '${order.id}_new_order';

      final exists = _notifications.any(
        (notification) => notification.id == notificationId,
      );

      if (exists || _processing.contains(notificationId)) {
        continue;
      }

      _processing.add(notificationId);

      unawaited(
        _createNewOrderNotification(uid, order.id, notificationId, _session),
      );
    }
  }

  Future<void> _createNewOrderNotification(
    String uid,
    String orderId,
    String notificationId,
    int session,
  ) async {
    final ref = _repository.notificationRef(
      recipientId: uid,
      orderId: orderId,
      event: 'new_order',
    );

    try {
      await _db.runTransaction<void>((transaction) async {
        if (session != _session || _auth.currentUser?.uid != uid) {
          return;
        }

        final existing = await transaction.get(ref);

        if (existing.exists) return;

        final order = await transaction.get(
          _db.collection('orders').doc(orderId),
        );

        final data = order.data();

        if (data == null ||
            data['status'] != 'pending' ||
            data['providerId'] != null ||
            session != _session ||
            _auth.currentUser?.uid != uid) {
          return;
        }

        _repository.addOrderNotification(
          transaction: transaction,
          recipientId: uid,
          orderId: orderId,
          event: 'new_order',
          title: 'Шинэ захиалга ирлээ',
          message: 'Таны үзүүлдэг үйлчилгээнд шинэ захиалга бүртгэгдлээ.',
          role: 'provider',
        );
      });
    } catch (exception) {
      debugPrint('New order notification: $exception');
    } finally {
      if (session == _session) {
        _processing.remove(notificationId);
      }
    }
  }

  List<AppNotification> forRole(NotificationRole role) {
    return _notifications
        .where((notification) => notification.role == role)
        .toList();
  }

  int unreadCount(NotificationRole role) {
    return _notifications
        .where(
          (notification) => notification.role == role && !notification.isRead,
        )
        .length;
  }

  Future<void> markAsRead(String id) async {
    final exists = _notifications.any(
      (notification) => notification.id == id && !notification.isRead,
    );

    if (!exists || _auth.currentUser == null) return;

    final session = _session;

    try {
      await _repository.markAsRead(id);
    } catch (exception) {
      if (session != _session) return;

      error = 'Мэдэгдлийг шинэчлэх боломжгүй байна.';

      debugPrint('Mark notification error: $exception');

      notifyListeners();
    }
  }

  Future<void> markAllAsRead(NotificationRole role) async {
    if (_auth.currentUser == null || unreadCount(role) == 0) {
      return;
    }

    final session = _session;

    try {
      await _repository.markAllAsRead();
    } catch (exception) {
      if (session != _session) return;

      error = 'Мэдэгдлүүдийг шинэчлэх боломжгүй байна.';

      debugPrint('Mark all notifications error: $exception');

      notifyListeners();
    }
  }

  @override
  void dispose() {
    _session++;

    MockOrders.instance.removeListener(_syncNewOrders);
    MockServices.instance.removeListener(_syncNewOrders);

    _authSubscription?.cancel();
    _notificationSubscription?.cancel();

    super.dispose();
  }
}
