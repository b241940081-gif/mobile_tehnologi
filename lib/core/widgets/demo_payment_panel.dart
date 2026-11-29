import '../../models/service_tariff.dart';
import '../../services/notification_repository.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class DemoPaymentPanel extends StatefulWidget {
  final String orderId;
  final bool allowPay;

  const DemoPaymentPanel({
    super.key,
    required this.orderId,
    this.allowPay = false,
  });

  @override
  State<DemoPaymentPanel> createState() => _DemoPaymentPanelState();
}

class _DemoPaymentPanelState extends State<DemoPaymentPanel> {
  bool busy = false;

  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('orders').doc(widget.orderId);

  late final stream = ref.snapshots();

  String money(int amount) => amount.toString().replaceAllMapped(
    RegExp(r"\B(?=(\d{3})+(?!\d))"),
    (_) => ",",
  );

  // Үйлчилгээний нэр болон хэмжих нэгж авах
  String itemTitle(dynamic id) {
    for (final tariff in defaultTariffs) {
      for (final item in tariff.items) {
        if (item.id == id) {
          return '${item.title} (${item.unit})';
        }
      }
    }

    return id.toString();
  }

  // CUSTOMER: Туршилтын төлбөр төлөх
  Future<void> pay(int shownAmount) async {
    if (busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Төлбөр баталгаажуулах'),
        content: Text(
          '${money(shownAmount)} ₮-ийн туршилтын гүйлгээг '
          'баталгаажуулах уу? Бодит мөнгө шилжихгүй.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Буцах'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Баталгаажуулах'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true || busy) return;

    setState(() => busy = true);

    try {
      await FirebaseFirestore.instance.runTransaction<void>((tx) async {
        final data = (await tx.get(ref)).data();

        // Төлбөрийн нөхцөл шалгах
        if (data == null ||
            data['customerId'] != FirebaseAuth.instance.currentUser?.uid ||
            data['status'] != 'completed' ||
            data['totalPrice'] != shownAmount ||
            shownAmount <= 0) {
          throw StateError('Төлбөрийн нөхцөл өөрчлөгдсөн.');
        }

        // Давхар төлбөрөөс хамгаалах
        if (data['demoPaidAt'] != null) return;

        // Төлбөрийн мэдээлэл шинэчлэх
        tx.update(ref, {
          'demoPaidAt': FieldValue.serverTimestamp(),
          'demoPaymentAmount': shownAmount,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // PROVIDER-д төлбөрийн мэдэгдэл үүсгэх
        final providerId = data['providerId'];

        if (providerId is String && providerId.isNotEmpty) {
          NotificationRepository.instance.addOrderNotification(
            transaction: tx,
            recipientId: providerId,
            orderId: widget.orderId,
            event: 'paid',
            title: 'Төлбөр баталгаажлаа',
            message: 'Туршилтын төлбөр амжилттай бүртгэгдлээ.',
            role: 'provider',
          );
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Туршилтын төлбөр амжилттай бүртгэгдлээ.'),
          ),
        );
      }
    } catch (error) {
      debugPrint('Demo payment error: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Төлбөр бүртгэх боломжгүй. Дахин оролдоно уу.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Төлбөрийн мэдээлэл авах боломжгүй.');
      }

      if (!snapshot.hasData) {
        return const LinearProgressIndicator();
      }

      final data = snapshot.data?.data();
      final amount = data?['totalPrice'];

      if (data == null || amount is! int || amount <= 0) {
        return const SizedBox.shrink();
      }

      final paid = data['demoPaidAt'] != null;
      final cancelled = data['status'] == 'cancelled';
      final completed = data['status'] == 'completed';

      final canPay =
          widget.allowPay &&
          !paid &&
          completed &&
          data['customerId'] == FirebaseAuth.instance.currentUser?.uid;

      final color = paid
          ? const Color(0xFF15803D)
          : cancelled
          ? const Color(0xFF64748B)
          : const Color(0xFFB45309);

      final status = paid
          ? 'Төлөгдсөн'
          : cancelled
          ? 'Цуцлагдсан'
          : 'Төлөгдөөгүй';

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FBFE),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCEAF5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Color(0xFF078FD3),
                  size: 21,
                ),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Төлбөрийн мэдээлэл',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF183451),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Text(
              'Үйлчилгээний нийт төлбөр',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),

            const SizedBox(height: 4),

            Text(
              '${money(amount)} ₮',
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: Color(0xFF183451),
              ),
            ),

            // Үйлчилгээний үнийн задаргаа
            if (data['pricingType'] == 'tariff' &&
                data['tariffItems'] is List) ...[
              const Divider(),

              for (final line in (data['tariffItems'] as List).whereType<Map>())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${itemTitle(line['id'])}: '
                    '${line['quantity']} × '
                    '${money(line['unitPrice'] as int)} ₮',
                  ),
                ),

              Text(
                'Дуудлагын төлбөр: '
                '${money(data['callFee'] as int)} ₮',
              ),
            ],

            const SizedBox(height: 10),

            // Төлбөрийн төлөв
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    paid
                        ? Icons.check_circle_outline
                        : cancelled
                        ? Icons.cancel_outlined
                        : Icons.schedule,
                    color: color,
                    size: 16,
                  ),

                  const SizedBox(width: 6),

                  Text(
                    status,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Төлбөрийн төлөвийн тайлбар
            Text(
              paid
                  ? 'Туршилтын гүйлгээ баталгаажсан.'
                  : cancelled
                  ? 'Төлбөр шаардахгүй.'
                  : !completed
                  ? 'Үйлчилгээ дууссаны дараа төлнө.'
                  : widget.allowPay
                  ? 'Та төлбөрөө баталгаажуулна уу.'
                  : 'Хэрэглэгчийн төлбөрийг хүлээж байна.',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),

            // Зөвхөн CUSTOMER төлбөр төлөх боломжтой
            if (canPay) ...[
              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : () => pay(amount),
                  icon: const Icon(Icons.payment),
                  label: Text(busy ? 'Баталгаажуулж байна...' : 'Төлбөр төлөх'),
                ),
              ),
            ],

            const SizedBox(height: 8),

            const Text(
              'Туршилтын горим',
              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    },
  );
}
