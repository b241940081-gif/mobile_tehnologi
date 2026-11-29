import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_price.dart';
import 'auth_service.dart';

class PricingRepository {
  PricingRepository._();

  static final PricingRepository instance = PricingRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('service_prices');

  Future<void> _requireAdmin() async {
    final user = await AuthService.instance.getCurrentUserData();

    if (user == null || !user.isAdmin) {
      throw StateError('Зөвхөн Admin үнэ тохируулах боломжтой.');
    }
  }

  Future<int> seedPrices() async {
    await _requireAdmin();

    int count = 0;

    for (final price in defaultServicePrices) {
      final ref = _collection.doc(price.serviceId);

      final added = await _db.runTransaction<bool>((tx) async {
        final doc = await tx.get(ref);

        if (doc.exists) return false;

        tx.set(ref, {
          ...price.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (added) count++;
    }

    return count;
  }

  Future<ServicePrice?> getPrice(String serviceId) async {
    final doc = await _collection.doc(serviceId).get();

    final data = doc.data();

    if (data == null) return null;

    return ServicePrice.fromMap(doc.id, data);
  }

  Stream<ServicePrice?> watchPrice(String serviceId) {
    return _collection.doc(serviceId).snapshots().map((doc) {
      final data = doc.data();

      if (data == null) return null;

      return ServicePrice.fromMap(doc.id, data);
    });
  }

  Stream<List<ServicePrice>> watchPrices() {
    return _collection.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => ServicePrice.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> updatePrice(ServicePrice price) async {
    await _requireAdmin();

    if (!['fixed', 'quantity', 'quote'].contains(price.pricingType)) {
      throw ArgumentError('Үнийн төрөл буруу.');
    }

    if (price.isQuote ? price.unitPrice != 0 : price.unitPrice <= 0) {
      throw ArgumentError('Үнийн дүн буруу.');
    }

    if (price.unit.trim().isEmpty ||
        price.unit.length > 30 ||
        price.unitPrice > 100000000) {
      throw ArgumentError('Үнийн мэдээлэл буруу.');
    }

    await _collection.doc(price.serviceId).set({
      ...price.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
