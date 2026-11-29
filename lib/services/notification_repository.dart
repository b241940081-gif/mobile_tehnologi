import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationRepository {
  NotificationRepository._();

  static final instance = NotificationRepository._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _notifications(String uid) {
    return _db.collection('users').doc(uid).collection('notifications');
  }

  String get uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Хэрэглэгч нэвтрээгүй байна.');
    }

    return user.uid;
  }

  // Мэдэгдлийг бодит хугацаанд авах
  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications() {
    return _notifications(uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Нэг мэдэгдлийг уншсан болгох
  Future<void> markAsRead(String notificationId) async {
    await _notifications(uid).doc(notificationId).update({'isRead': true});
  }

  // Бүх мэдэгдлийг уншсан болгох
  Future<void> markAllAsRead() async {
    final collection = _notifications(uid);

    final snapshot = await collection.where('isRead', isEqualTo: false).get();

    for (var i = 0; i < snapshot.docs.length; i += 400) {
      final batch = _db.batch();

      for (final doc in snapshot.docs.skip(i).take(400)) {
        batch.update(doc.reference, {'isRead': true});
      }

      await batch.commit();
    }
  }

  DocumentReference<Map<String, dynamic>> notificationRef({
    required String recipientId,
    required String orderId,
    required String event,
  }) {
    return _notifications(recipientId).doc('${orderId}_$event');
  }

  void addOrderNotification({
    required Transaction transaction,
    required String recipientId,
    required String orderId,
    required String event,
    required String title,
    required String message,
    required String role,
  }) {
    transaction.set(
      notificationRef(recipientId: recipientId, orderId: orderId, event: event),
      {
        'orderId': orderId,
        'event': event,
        'title': title,
        'message': message,
        'role': role,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }
}
