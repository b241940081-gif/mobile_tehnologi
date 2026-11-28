import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_item.dart';
import 'auth_service.dart';

class ServiceRepository {
  ServiceRepository._();

  static final ServiceRepository instance = ServiceRepository._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('services');

  // Admin эрх шалгах
  Future<void> _requireAdmin() async {
    final user = await AuthService.instance.getCurrentUserData();

    if (user == null || !user.isAdmin) {
      throw StateError('Зөвхөн Admin хийх боломжтой.');
    }
  }

  // 14 үйлчилгээг Firestore-д бүртгэх
  Future<int> seedServices() async {
    await _requireAdmin();

    int addedCount = 0;

    for (int i = 0; i < services.length; i++) {
      final service = services[i];
      final ref = _collection.doc(service.id);

      final added = await _firestore.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(ref);

        // Өмнө бүртгэгдсэн бол дахин үүсгэхгүй
        if (snapshot.exists) {
          return false;
        }

        transaction.set(ref, {
          'title': service.title,
          'description': service.description,
          'imagePath': 'assets/images/services/${service.id}.jpg',
          'isActive': true,
          'sortOrder': i + 1,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (added) {
        addedCount++;
      }
    }

    return addedCount;
  }

  // Бүх үйлчилгээг авах
  Future<QuerySnapshot<Map<String, dynamic>>> getServices() {
    return _collection.orderBy('sortOrder').get();
  }

  // Үйлчилгээний өөрчлөлтийг Realtime хянах
  Stream<QuerySnapshot<Map<String, dynamic>>> watchServices() {
    return _collection.orderBy('sortOrder').snapshots();
  }

  // Үйлчилгээ идэвхжүүлэх, идэвхгүй болгох
  Future<void> setActive(String serviceId, bool active) async {
    await _requireAdmin();

    await _collection.doc(serviceId).update({
      'isActive': active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
