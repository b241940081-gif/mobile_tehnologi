import 'package:flutter/material.dart';

import '../../models/service_item.dart';
import '../../models/service_price.dart';
import '../../services/pricing_repository.dart';
import 'admin_tariff_screen.dart';

class AdminPricingScreen extends StatefulWidget {
  const AdminPricingScreen({super.key});

  @override
  State<AdminPricingScreen> createState() => _AdminPricingScreenState();
}

class _AdminPricingScreenState extends State<AdminPricingScreen> {
  static const blue = Color(0xFF078FD3);
  static const navy = Color(0xFF192F54);
  static const background = Color(0xFFF1F9FF);

  final repository = PricingRepository.instance;

  late final Stream<List<ServicePrice>> priceStream;

  bool isSeeding = false;

  @override
  void initState() {
    super.initState();
    priceStream = repository.watchPrices();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> seedPrices() async {
    if (isSeeding) return;

    setState(() => isSeeding = true);

    try {
      final count = await repository.seedPrices();

      showMessage(
        count == 0
            ? 'Бүх үнэ бүртгэгдсэн байна.'
            : '$count үйлчилгээний үнэ үүсгэлээ.',
      );
    } catch (e) {
      showMessage('Алдаа: $e');
    } finally {
      if (mounted) {
        setState(() => isSeeding = false);
      }
    }
  }

  String priceLabel(ServicePrice? price) {
    if (price == null) {
      return 'Үнэ тохируулаагүй';
    }

    if (price.isQuote) {
      return 'Үнэ тохиролцоно';
    }

    if (price.isFixed) {
      return '${price.unitPrice} ₮';
    }

    return '${price.unitPrice} ₮ / ${price.unit}';
  }

  Future<void> editPrice(ServiceItem service, ServicePrice? current) async {
    final result = await showDialog<ServicePrice>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PriceDialog(service: service, current: current),
    );

    if (!mounted || result == null) return;

    try {
      await repository.updatePrice(result);
      showMessage('Үнэ амжилттай хадгалагдлаа.');
    } catch (e) {
      showMessage('Хадгалах үед алдаа гарлаа: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Нэгдсэн тариф',
            icon: const Icon(Icons.list_alt),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminTariffScreen()),
            ),
          ),
        ],
        backgroundColor: Colors.white,
        title: const Text(
          'Үнийн тохиргоо',
          style: TextStyle(color: navy, fontWeight: FontWeight.w800),
        ),
      ),
      body: StreamBuilder<List<ServicePrice>>(
        stream: priceStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Үнэ ачаалахад алдаа гарлаа: '
                '${snapshot.error}',
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final prices = {
            for (final price in snapshot.data!) price.serviceId: price,
          };

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: blue,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Үйлчилгээний үнэ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${services.where((s) => prices.containsKey(s.id)).length}'
                          ' / ${services.length} үнэ тохируулсан',
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: isSeeding ? null : seedPrices,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: blue,
                          ),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: Text(
                            isSeeding ? 'Бүртгэж байна...' : 'Анхны үнэ үүсгэх',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ...services.map((service) {
                    final price = prices[service.id];

                    return Card(
                      color: Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFDFF4FF),
                          child: Icon(service.icon, color: blue),
                        ),
                        title: Text(
                          service.title,
                          style: const TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            priceLabel(price),
                            style: const TextStyle(
                              color: blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Үнэ засах',
                          icon: const Icon(Icons.edit_outlined, color: blue),
                          onPressed: () => editPrice(service, price),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PriceDialog extends StatefulWidget {
  final ServiceItem service;
  final ServicePrice? current;

  const _PriceDialog({required this.service, required this.current});

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final formKey = GlobalKey<FormState>();

  late String pricingType;
  late TextEditingController priceController;
  late TextEditingController unitController;

  @override
  void initState() {
    super.initState();

    pricingType = widget.current?.pricingType ?? 'fixed';

    priceController = TextEditingController(
      text: '${widget.current?.unitPrice ?? 0}',
    );

    unitController = TextEditingController(
      text: widget.current?.unit ?? 'удаа',
    );
  }

  @override
  void dispose() {
    priceController.dispose();
    unitController.dispose();
    super.dispose();
  }

  void save() {
    if (!formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      ServicePrice(
        serviceId: widget.service.id,
        pricingType: pricingType,
        unitPrice: pricingType == 'quote'
            ? 0
            : int.parse(priceController.text.trim()),
        unit: unitController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.service.title),
      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: pricingType,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Үнийн төрөл',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'fixed', child: Text('Тогтмол үнэ')),
                  DropdownMenuItem(
                    value: 'quantity',
                    child: Text('Тоо хэмжээгээр'),
                  ),
                  DropdownMenuItem(
                    value: 'quote',
                    child: Text('Үнэ тохиролцох'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => pricingType = value);
                },
              ),
              const SizedBox(height: 16),
              if (pricingType != 'quote')
                TextFormField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Нэгж үнэ',
                    suffixText: '₮',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final price = int.tryParse(value?.trim() ?? '');

                    if (price == null || price <= 0 || price > 100000000) {
                      return 'Зөв үнийн дүн оруулна уу.';
                    }

                    return null;
                  },
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: unitController,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Хэмжих нэгж',
                  hintText: 'литр, цаг, м², удаа',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Хэмжих нэгж оруулна уу.';
                  }

                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Болих'),
        ),
        FilledButton(onPressed: save, child: const Text('Хадгалах')),
      ],
    );
  }
}
