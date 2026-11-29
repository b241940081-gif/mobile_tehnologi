import 'package:flutter/material.dart';

import '../../models/service_item.dart';
import '../../models/service_tariff.dart';
import '../../services/tariff_repository.dart';

class AdminTariffScreen extends StatefulWidget {
  const AdminTariffScreen({super.key});
  @override
  State<AdminTariffScreen> createState() => _AdminTariffScreenState();
}

class _AdminTariffScreenState extends State<AdminTariffScreen> {
  final repo = TariffRepository.instance;
  late final stream = repo.watchAll();
  bool busy = false;
  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Амжилттай хадгаллаа.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Алдаа: $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Нэгдсэн тариф')),
    body: StreamBuilder<List<ServiceTariff>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Алдаа: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final tariffs = {for (final t in snapshot.data!) t.serviceId: t};
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${tariffs.length} / ${defaultTariffs.length} тариф бүртгэгдсэн',
                ),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await repo.seed();
                        }),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Анхны тариф бүртгэх'),
                ),
                const SizedBox(height: 12),
                for (final base in defaultTariffs)
                  Card(
                    child: ExpansionTile(
                      title: Text(
                        services
                            .firstWhere((s) => s.id == base.serviceId)
                            .title,
                      ),
                      subtitle: Text(
                        tariffs.containsKey(base.serviceId)
                            ? 'Дуудлага: ${tariffs[base.serviceId]!.callFee} ₮'
                            : 'Бүртгэгдээгүй',
                      ),
                      children: [
                        for (final item
                            in (tariffs[base.serviceId] ?? base).items)
                          ListTile(
                            title: Text(item.title),
                            subtitle: Text(
                              '${item.unitPrice} ₮ / ${item.unit}',
                            ),
                          ),
                        TextButton.icon(
                          onPressed:
                              busy || !tariffs.containsKey(base.serviceId)
                              ? null
                              : () async {
                                  final result =
                                      await showDialog<ServiceTariff>(
                                        context: context,
                                        builder: (_) => _TariffDialog(
                                          tariff: tariffs[base.serviceId]!,
                                        ),
                                      );
                                  if (!mounted || result == null) return;
                                  await run(() => repo.save(result));
                                },
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Тариф засах'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TariffDialog extends StatefulWidget {
  final ServiceTariff tariff;
  const _TariffDialog({required this.tariff});
  @override
  State<_TariffDialog> createState() => _TariffDialogState();
}

class _TariffDialogState extends State<_TariffDialog> {
  final form = GlobalKey<FormState>();
  late final fee = TextEditingController(text: '${widget.tariff.callFee}');
  late final prices = [
    for (final i in widget.tariff.items)
      TextEditingController(text: '${i.unitPrice}'),
  ];
  @override
  void dispose() {
    fee.dispose();
    for (final c in prices) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(String label, TextEditingController controller, int minimum) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: label,
            suffixText: '₮',
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            final n = int.tryParse(value ?? '');
            return n == null || n < minimum || n > 100000000
                ? 'Зөв дүн оруулна уу'
                : null;
          },
        ),
      );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Тариф засах'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field('Дуудлагын төлбөр', fee, 0),
              for (var i = 0; i < prices.length; i++)
                field(widget.tariff.items[i].title, prices[i], 1),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Болих'),
      ),
      FilledButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(
            context,
            ServiceTariff(widget.tariff.serviceId, int.parse(fee.text), [
              for (var i = 0; i < prices.length; i++)
                TariffItem(
                  widget.tariff.items[i].id,
                  widget.tariff.items[i].title,
                  int.parse(prices[i].text),
                  widget.tariff.items[i].unit,
                ),
            ]),
          );
        },
        child: const Text('Хадгалах'),
      ),
    ],
  );
}
