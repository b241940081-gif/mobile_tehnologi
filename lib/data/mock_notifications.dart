import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/notification_repository.dart';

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

  final NotificationRepository _repository = NotificationRepository.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final List<AppNotification> _notifications = [];

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _notificationSubscription;

  int _session = 0;

  bool isLoading = false;

  String? error;

  // Firebase Authentication болон мэдэгдлийг холбох
  Future<void> loadNotifications() async {
    if (_authSubscription != null) return;

    _authSubscription = _auth.authStateChanges().listen((user) {
      unawaited(_connect(user));
    });
  }

  // Хэрэглэгч солигдоход мэдэгдлийг шинэчлэх
  Future<void> _connect(User? user) async {
    final session = ++_session;

    final previous = _notificationSubscription;
    _notificationSubscription = null;

    _notifications.clear();

    error = null;
    isLoading = user != null;

    notifyListeners();

    await previous?.cancel();

    if (session != _session) return;

    if (user == null || _auth.currentUser?.uid != user.uid) {
      return;
    }

    // Firestore-оос бодит цагийн горимоор авах
    _notificationSubscription = _repository.watchNotifications().listen(
      (snapshot) {
        if (session != _session || _auth.currentUser?.uid != user.uid) {
          return;
        }

        _notifications
          ..clear()
          ..addAll(snapshot.docs.map(AppNotification.fromFirestore));

        _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        isLoading = false;
        error = null;

        notifyListeners();
      },
      onError: (Object exception) {
        if (session != _session || _auth.currentUser?.uid != user.uid) {
          return;
        }

        isLoading = false;
        error = 'Мэдэгдэл авах боломжгүй байна.';

        debugPrint('Notification error: $exception');

        notifyListeners();
      },
    );
  }

  // Тухайн хэрэглэгчийн мэдэгдлийн жагсаалт
  List<AppNotification> forRole(NotificationRole role) {
    return _notifications
        .where((notification) => notification.role == role)
        .toList();
  }

  // Уншаагүй мэдэгдлийн тоо
  int unreadCount(NotificationRole role) {
    return _notifications
        .where(
          (notification) => notification.role == role && !notification.isRead,
        )
        .length;
  }

  // Нэг мэдэгдлийг уншсан болгох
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

  // Бүх мэдэгдлийг уншсан болгох
  Future<void> markAllAsRead(NotificationRole role) async {
    if (_auth.currentUser == null) return;
    if (unreadCount(role) == 0) return;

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

    _authSubscription?.cancel();
    _notificationSubscription?.cancel();

    super.dispose();
  }
}
