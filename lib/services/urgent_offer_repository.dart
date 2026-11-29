import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/urgent_offer.dart';

class UrgentOfferRepository {
  UrgentOfferRepository._();

  static final instance = UrgentOfferRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _offers =>
      _db.collection('urgent_offers');

  String get uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Хэрэглэгч нэвтрээгүй байна.');
    }

    return user.uid;
  }

  UrgentOffer _convert(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Захиалгын санал олдсонгүй.');
    }

    final createdAt = (data['createdAt'] as Timestamp).toDate();

    return UrgentOffer(
      id: doc.id,
      orderId: data['orderId'] as String,
      customerId: data['customerId'] as String,
      providerId: data['providerId'] as String,
      serviceId: data['serviceId'] as String,
      distanceKm: (data['distanceKm'] as num).toDouble(),
      totalPrice: data['totalPrice'] as int,
      createdAt: createdAt,
      expiresAt: createdAt.add(const Duration(seconds: 30)),
      status: UrgentOfferStatus.values.byName(data['status'] as String),
    );
  }

  // Provider: Өөрт ирсэн саналуудыг хянах.
  Stream<List<UrgentOffer>> watchProviderOffers() {
    return _offers.where('providerId', isEqualTo: uid).snapshots().map((
      snapshot,
    ) {
      final offers = snapshot.docs
          .where((doc) => doc.data()['createdAt'] is Timestamp)
          .map(_convert)
          .toList();

      offers.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return offers;
    });
  }

  // Customer: Өөрийн илгээсэн саналуудыг хянах.
  Stream<List<UrgentOffer>> watchCustomerOffers() {
    return _offers.where('customerId', isEqualTo: uid).snapshots().map((
      snapshot,
    ) {
      final offers = snapshot.docs
          .where((doc) => doc.data()['createdAt'] is Timestamp)
          .map(_convert)
          .toList();

      offers.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return offers;
    });
  }

  // Тухайн саналын төлөвийг бодит хугацаанд хянах.
  Stream<UrgentOffer?> watchOffer(String offerId) {
    return _offers.doc(offerId).snapshots().map((doc) {
      if (!doc.exists || doc.data()?['createdAt'] is! Timestamp) {
        return null;
      }

      return _convert(doc);
    });
  }
}
