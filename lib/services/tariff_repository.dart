import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_tariff.dart';
import 'auth_service.dart';

class TariffRepository {
  TariffRepository._();
  static final instance = TariffRepository._();
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _ref =>
      _db.collection('service_tariffs');

  Future<void> _requireAdmin() async {
    final user = await AuthService.instance.getCurrentUserData();
    if (user == null || !user.isAdmin) {
      throw StateError('Зөвхөн Admin тариф удирдана.');
    }
  }

  ServiceTariff decode(String id, Map<String, dynamic> data) {
    final base = defaultTariffs.firstWhere((t) => t.serviceId == id);
    final prices = Map<String, dynamic>.from(data['prices'] as Map);
    return ServiceTariff(id, data['callFee'] as int, [
      for (final item in base.items)
        TariffItem(item.id, item.title, prices[item.id] as int, item.unit),
    ]);
  }

  Map<String, dynamic> encode(ServiceTariff tariff) => {
    'callFee': tariff.callFee,
    'prices': {for (final item in tariff.items) item.id: item.unitPrice},
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Stream<List<ServiceTariff>> watchAll() => _ref.snapshots().map(
    (s) => [for (final doc in s.docs) decode(doc.id, doc.data())],
  );

  Stream<ServiceTariff?> watch(String id) =>
      _ref.doc(id).snapshots().map((doc) {
        final data = doc.data();
        return data == null ? null : decode(id, data);
      });

  Future<int> seed() async {
    await _requireAdmin();
    var count = 0;
    for (final tariff in defaultTariffs) {
      final ref = _ref.doc(tariff.serviceId);
      final added = await _db.runTransaction<bool>((tx) async {
        if ((await tx.get(ref)).exists) return false;
        tx.set(ref, encode(tariff));
        return true;
      });
      if (added) count++;
    }
    return count;
  }

  Future<void> save(ServiceTariff tariff) async {
    await _requireAdmin();
    if (tariff.callFee < 0 ||
        tariff.callFee > 100000000 ||
        tariff.items.any((i) => i.unitPrice <= 0 || i.unitPrice > 100000000)) {
      throw ArgumentError('Тарифын дүн буруу.');
    }
    await _ref.doc(tariff.serviceId).set(encode(tariff));
  }
}
