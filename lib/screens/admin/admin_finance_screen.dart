import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/service_item.dart';

class AdminFinanceScreen extends StatefulWidget {
  const AdminFinanceScreen({super.key});
  @override
  State<AdminFinanceScreen> createState() => _AdminFinanceScreenState();
}

class _AdminFinanceScreenState extends State<AdminFinanceScreen> {
  static const blue = Color(0xFF078ED4);
  static const navy = Color(0xFF172B4D);
  late final _stream = FirebaseFirestore.instance
      .collection('orders')
      .snapshots();
  String filter = 'all';
  String money(int amount) =>
      '${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')} ₮';
  String serviceName(dynamic id) {
    for (final service in services) {
      if (service.id == id) return service.title;
    }
    return 'Үйлчилгээ';
  }

  bool paid(Map<String, dynamic> d) =>
      d['demoPaidAt'] is Timestamp &&
      d['demoPaymentAmount'] is int &&
      d['demoPaymentAmount'] == d['totalPrice'];
  bool priced(Map<String, dynamic> d) =>
      d['totalPrice'] is int && (d['totalPrice'] as int) > 0;
  Widget metric(String label, String value, Color color) => Card(
    color: Colors.white,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF2F9FF),
    appBar: AppBar(
      title: const Text('Санхүүгийн тайлан'),
      backgroundColor: Colors.white,
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Төлбөрийн мэдээлэл авах боломжгүй байна.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final completed = snapshot.data!.docs
            .where((doc) => doc.data()['status'] == 'completed')
            .toList();
        final valid = completed.where((doc) => priced(doc.data())).toList();
        final settled = valid.where((doc) => paid(doc.data())).toList();
        final pending = valid.where((doc) => !paid(doc.data())).toList();
        int sum(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) =>
            docs.fold<int>(
              0,
              (total, doc) => total + (doc.data()['totalPrice'] as int),
            );
        final visible =
            (filter == 'paid'
                    ? settled
                    : filter == 'pending'
                    ? pending
                    : valid)
                .toList();
        DateTime date(Map<String, dynamic> d) =>
            ((d['demoPaidAt'] ?? d['updatedAt'] ?? d['createdAt'])
                    as Timestamp?)
                ?.toDate() ??
            DateTime(1970);
        visible.sort((a, b) => date(b.data()).compareTo(date(a.data())));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Төлбөрийн тойм',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            const Text('Туршилтын гүйлгээ • Бодит орлого биш'),
            const SizedBox(height: 12),
            metric(
              'Нийт төлөгдсөн',
              money(sum(settled)),
              Colors.green.shade700,
            ),
            metric(
              'Төлбөр хүлээгдэж буй',
              money(sum(pending)),
              Colors.orange.shade800,
            ),
            Row(
              children: [
                Expanded(child: metric('Төлөгдсөн', '${settled.length}', blue)),
                Expanded(
                  child: metric('Төлөгдөөгүй', '${pending.length}', navy),
                ),
              ],
            ),
            if (completed.length != valid.length)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'Үнэ бүртгэгдээгүй ${completed.length - valid.length} дууссан захиалгыг дүнд оруулаагүй.',
                ),
              ),
            const SizedBox(height: 20),
            const Text(
              'Төлбөрийн түүх',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const {
                  'all': 'Бүгд',
                  'paid': 'Төлөгдсөн',
                  'pending': 'Төлөгдөөгүй',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: filter == entry.key,
                    onSelected: (_) => setState(() => filter = entry.key),
                  ),
              ],
            ),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Төлбөрийн бүртгэл байхгүй байна.')),
              ),
            for (final doc in visible)
              Card(
                color: Colors.white,
                elevation: 0,
                child: ListTile(
                  leading: Icon(
                    paid(doc.data())
                        ? Icons.check_circle_outline
                        : Icons.schedule,
                    color: paid(doc.data()) ? Colors.green : Colors.orange,
                  ),
                  title: Text(serviceName(doc.data()['serviceId'])),
                  subtitle: Text(
                    '${paid(doc.data()) ? 'Төлөгдсөн' : 'Төлөгдөөгүй'} • ${date(doc.data()).toLocal().toString().substring(0, 16)}',
                  ),
                  trailing: Text(
                    money(doc.data()['totalPrice'] as int),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
