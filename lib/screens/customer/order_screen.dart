import 'package:flutter/material.dart';

import '../../models/service_item.dart';
import '../../models/service_tariff.dart';
import '../../services/tariff_repository.dart';
import '../../services/order_repository.dart';
import '../../data/mock_services.dart';

import 'package:geolocator/geolocator.dart';

import '../../services/location_service.dart';
import '../../services/smart_matching_service.dart';

class OrderScreen extends StatefulWidget {
  final ServiceItem service;

  const OrderScreen({super.key, required this.service});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const blue = Color(0xFF078FD3);
  static const navy = Color(0xFF183451);
  static const background = Color(0xFFF1F7FC);
  static const border = Color(0xFFDCEAF5);
  static const muted = Color(0xFF64748B);

  final formKey = GlobalKey<FormState>();

  final addressController = TextEditingController();
  final phoneController = TextEditingController();
  final noteController = TextEditingController();

  final quantities = <String, int>{};

  late final Stream<ServiceTariff?> priceStream;

  bool isSubmitting = false;
  bool isUrgent = false;
  bool isLocating = false;
  Position? customerLocation;

  DateTime selectedDate = DateTime.now();

  TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);

  TimeOfDay endTime = const TimeOfDay(hour: 12, minute: 0);

  Future<void> getCustomerLocation() async {
    if (isLocating) return;

    setState(() => isLocating = true);

    try {
      final position = await LocationService.instance.getCurrentLocation();

      if (!mounted) return;

      setState(() {
        customerLocation = position;
      });

      message('Таны байршлыг амжилттай тодорхойллоо.');
    } catch (error) {
      if (!mounted) return;

      message('Байршил авах боломжгүй: $error');
    } finally {
      if (mounted) {
        setState(() => isLocating = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();

    priceStream = TariffRepository.instance.watch(widget.service.id);
  }

  @override
  void dispose() {
    addressController.dispose();
    phoneController.dispose();
    noteController.dispose();
    super.dispose();
  }

  String money(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
  }

  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  int total(ServiceTariff? tariff) {
    if (tariff == null) return 0;

    try {
      return tariff.calculateTotal(quantities);
    } catch (_) {
      return 0;
    }
  }

  void changeQuantity(String id, int value) {
    if (isSubmitting) return;

    setState(() {
      if (value <= 0) {
        quantities.remove(id);
      } else if (value <= 10000) {
        quantities[id] = value;
      }
    });
  }

  Future<void> selectDate() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, 12, 31),
    );

    if (!mounted || date == null) return;

    setState(() => selectedDate = date);
  }

  Future<void> selectTime(bool isStart) async {
    final time = await showTimePicker(
      context: context,
      initialTime: isStart ? startTime : endTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (!mounted || time == null) return;

    setState(() {
      if (isStart) {
        startTime = time;
      } else {
        endTime = time;
      }
    });
  }

  Future<void> searchNearestProviders() async {
    if (isSubmitting || isLocating) return;

    final location = customerLocation;

    if (location == null) {
      message('Эхлээд GPS байршлаа тодорхойлно уу.');
      return;
    }

    if (!MockServices.instance.isActive(widget.service.id)) {
      message('Үйлчилгээ идэвхгүй байна.');
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final matching = SmartMatchingService.instance;

      final candidates = await matching.loadCandidates(
        serviceId: widget.service.id,
        busyProviderIds: const <String>{},
      );
      debugPrint('========== MATCHING DEBUG ==========');

      debugPrint('Service ID: ${widget.service.id}');

      debugPrint('Firebase candidates: ${candidates.length}');

      for (final candidate in candidates) {
        final distance = LocationService.instance.distanceInKm(
          startLatitude: location.latitude,
          startLongitude: location.longitude,
          endLatitude: candidate.latitude,
          endLongitude: candidate.longitude,
        );

        final age = DateTime.now().difference(candidate.updatedAt).inSeconds;

        debugPrint('Available: ${candidate.isAvailable}');
        debugPrint('Services: ${candidate.serviceIds}');
        debugPrint('Location age: $age seconds');
        debugPrint('Distance: ${distance.toStringAsFixed(2)} km');
      }

      debugPrint('====================================');
      final results = matching.findProviders(
        serviceId: widget.service.id,
        customerLatitude: location.latitude,
        customerLongitude: location.longitude,
        candidates: candidates,
      );

      if (!mounted) return;

      if (results.isEmpty) {
        message('10 км дотор тохирох үйлчилгээ үзүүлэгч олдсонгүй.');
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Row(
              children: [
                Icon(Icons.bolt_rounded, color: Color(0xFF078FD3)),
                SizedBox(width: 8),
                Expanded(child: Text('Smart Matching')),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${results.length} боломжит Provider олдлоо.',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    ...results.asMap().entries.map((entry) {
                      final index = entry.key;
                      final result = entry.value;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: index == 0
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFF1F7FC),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: index == 0
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF078FD3),
                            foregroundColor: Colors.white,
                            child: Text('${index + 1}'),
                          ),
                          title: Text('Үйлчилгээ үзүүлэгч ${index + 1}'),
                          subtitle: Text(
                            index == 0
                                ? 'Хамгийн ойр сонголт'
                                : 'Дараагийн сонголт',
                          ),
                          trailing: Text(
                            '~${result.distanceKm.toStringAsFixed(1)} км',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Хаах'),
              ),
            ],
          );
        },
      );
    } catch (error) {
      debugPrint('SMART MATCHING ERROR: $error');

      if (!mounted) return;

      message('Provider хайхад алдаа гарлаа: $error');
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  Future<void> submitOrder(ServiceTariff tariff) async {
    if (isSubmitting) return;

    if (isUrgent) {
      await searchNearestProviders();
      return;
    }
    if (!MockServices.instance.isActive(widget.service.id)) {
      message('Үйлчилгээ одоогоор идэвхгүй байна.');
      return;
    }

    if (quantities.isEmpty || total(tariff) <= 0) {
      message('Хийлгэх ажлаа сонгоно уу.');
      return;
    }

    if (addressController.text.trim().isEmpty) {
      message('Үйлчилгээ авах хаягаа оруулна уу.');
      return;
    }

    if (addressController.text.trim().length > 500) {
      message('Хаяг хэт урт байна.');
      return;
    }

    if (!RegExp(r'^\d{8}$').hasMatch(phoneController.text.trim())) {
      message('8 оронтой утасны дугаар оруулна уу.');
      return;
    }

    if (!formKey.currentState!.validate()) return;
    if (formatTime(startTime).compareTo(formatTime(endTime)) >= 0) {
      message('Дуусах цаг эхлэх цагаас хойш байх ёстой.');
      return;
    }

    setState(() => isSubmitting = true);

    try {
      await OrderRepository.instance.createOrder(
        serviceId: widget.service.id,
        address: addressController.text.trim(),
        phone: phoneController.text.trim(),
        note: noteController.text.trim(),
        date: selectedDate,
        startTime: formatTime(startTime),
        endTime: formatTime(endTime),
        tariff: tariff,
        quantities: Map<String, int>.from(quantities),
      );

      if (!mounted) return;

      message('Захиалга амжилттай бүртгэгдлээ.');
      Navigator.pop(context);
    } catch (error, stackTrace) {
      debugPrint('ORDER CREATE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      message('Захиалга бүртгэхэд алдаа: $error');
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ServiceTariff?>(
      stream: priceStream,
      builder: (context, snapshot) {
        final tariff = snapshot.hasError ? null : snapshot.data;

        final amount = total(tariff);

        return Scaffold(
          backgroundColor: background,

          appBar: AppBar(
            backgroundColor: background,
            elevation: 0,
            centerTitle: true,
            title: const Text(
              'Үйлчилгээ захиалах',
              style: TextStyle(
                color: navy,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    serviceHero(),
                    const SizedBox(height: 24),

                    sectionTitle(
                      'Захиалгын төрөл',
                      'Өөрт тохирох захиалгын төрлийг сонгоно уу',
                      Icons.bolt_rounded,
                    ),

                    const SizedBox(height: 12),

                    orderTypeSelector(),

                    if (isUrgent) ...[
                      const SizedBox(height: 20),
                      gpsLocationCard(),
                    ],

                    const SizedBox(height: 24),

                    sectionTitle(
                      'Хийлгэх ажлаа сонгох',
                      'Үйлчилгээ болон тоо хэмжээг тохируулна уу',
                      Icons.home_repair_service_outlined,
                    ),

                    const SizedBox(height: 14),

                    if (snapshot.hasError)
                      const Text('Тариф авахад алдаа гарлаа.')
                    else if (snapshot.connectionState ==
                        ConnectionState.waiting)
                      const Center(child: CircularProgressIndicator())
                    else if (tariff == null)
                      const Text('Тариф тохируулаагүй байна.')
                    else
                      ...tariff.items.map(tariffCard),

                    const SizedBox(height: 24),

                    if (!isUrgent) ...[
                      sectionTitle(
                        'Өдөр, цаг сонгох',
                        'Үйлчилгээ авах боломжтой хугацаа',
                        Icons.calendar_month_outlined,
                      ),

                      const SizedBox(height: 14),

                      scheduleCard(),
                    ],

                    const SizedBox(height: 14),

                    scheduleCard(),

                    const SizedBox(height: 24),

                    sectionTitle(
                      'Холбоо барих мэдээлэл',
                      'Үйлчилгээ авах хаяг болон утас',
                      Icons.location_on_outlined,
                    ),

                    const SizedBox(height: 14),

                    contactCard(),

                    const SizedBox(height: 24),

                    if (tariff != null) priceSummary(tariff),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),

          bottomNavigationBar: bottomBar(tariff, amount),
        );
      },
    );
  }

  Widget serviceHero() {
    return Container(
      height: 210,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: blue,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/services/${widget.service.id}.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Center(
              child: Icon(widget.service.icon, size: 80, color: Colors.white),
            ),
          ),

          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xEE102D4B)],
              ),
            ),
          ),

          Positioned(
            top: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                '✓ TUSGO SERVICE',
                style: TextStyle(
                  color: blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),

          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.service.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  widget.service.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget sectionTitle(String title, String subtitle, IconData icon) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFFE0F2FE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: blue),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  BoxDecoration cardDecoration({bool selected = false}) {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: selected ? blue : border,
        width: selected ? 1.5 : 1,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x080E5080),
          blurRadius: 15,
          offset: Offset(0, 5),
        ),
      ],
    );
  }

  Widget tariffCard(TariffItem item) {
    final quantity = quantities[item.id] ?? 0;
    final selected = quantity > 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(selected: selected),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: selected ? blue : const Color(0xFFEAF5FD),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  selected ? Icons.check_rounded : Icons.build_outlined,
                  color: selected ? Colors.white : blue,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      '${money(item.unitPrice)} ₮ / ${item.unit}',
                      style: const TextStyle(
                        color: blue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: Text(
                  selected
                      ? '${money(item.unitPrice * quantity)} ₮'
                      : 'Сонгоогүй',
                  style: TextStyle(
                    color: selected ? navy : muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              quantityButton(
                Icons.remove_rounded,
                quantity > 0
                    ? () => changeQuantity(item.id, quantity - 1)
                    : null,
              ),

              InkWell(
                onTap: isSubmitting ? null : () => enterQuantity(item),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 48),
                  padding: const EdgeInsets.all(8),
                  alignment: Alignment.center,
                  child: Text(
                    '$quantity',
                    style: const TextStyle(
                      color: navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),

              quantityButton(
                Icons.add_rounded,
                quantity < 10000
                    ? () => changeQuantity(item.id, quantity + 1)
                    : null,
                primary: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget quantityButton(
    IconData icon,
    VoidCallback? action, {
    bool primary = false,
  }) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Material(
        color: primary ? blue : const Color(0xFFEAF5FD),
        borderRadius: BorderRadius.circular(12),
        child: IconButton(
          onPressed: isSubmitting ? null : action,
          icon: Icon(icon, size: 20),
          color: primary ? Colors.white : blue,
        ),
      ),
    );
  }

  Future<void> enterQuantity(TariffItem item) async {
    final controller = TextEditingController(
      text: '${quantities[item.id] ?? 0}',
    );

    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Тоо хэмжээ (${item.unit})',
            helperText: '0–10000 хүртэл бүхэл тоо',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Буцах'),
          ),

          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());

              if (value != null && value >= 0 && value <= 10000) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('Хадгалах'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (!mounted || result == null) return;

    changeQuantity(item.id, result);
  }

  Widget scheduleCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        children: [
          selectionTile(
            'Үйлчилгээ авах өдөр',
            formatDate(selectedDate),
            Icons.calendar_today_outlined,
            selectDate,
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: selectionTile(
                  'Эхлэх цаг',
                  formatTime(startTime),
                  Icons.schedule,
                  () => selectTime(true),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: selectionTile(
                  'Дуусах цаг',
                  formatTime(endTime),
                  Icons.schedule,
                  () => selectTime(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget selectionTile(
    String label,
    String value,
    IconData icon,
    VoidCallback action,
  ) {
    return InkWell(
      onTap: isSubmitting ? null : action,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: blue, size: 17),

                const SizedBox(width: 6),

                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              value,
              style: const TextStyle(
                color: navy,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget contactCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: cardDecoration(),
      child: Column(
        children: [
          TextFormField(
            controller: addressController,
            enabled: !isSubmitting,
            decoration: fieldDecoration(
              'Үйлчилгээ авах хаяг',
              Icons.location_on_outlined,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Хаягаа оруулна уу.';
              }
              if (value.trim().length > 500) {
                return 'Хаяг хэт урт байна.';
              }
              return null;
            },
          ),

          const SizedBox(height: 16),

          TextFormField(
            controller: phoneController,
            enabled: !isSubmitting,
            keyboardType: TextInputType.phone,
            maxLength: 8,
            decoration: fieldDecoration(
              'Утасны дугаар',
              Icons.phone_outlined,
            ).copyWith(counterText: ''),
            validator: (value) {
              if (!RegExp(r'^\d{8}$').hasMatch(value?.trim() ?? '')) {
                return '8 оронтой утасны дугаар оруулна уу.';
              }
              return null;
            },
          ),

          const SizedBox(height: 16),

          TextFormField(
            controller: noteController,
            enabled: !isSubmitting,
            maxLines: 3,
            maxLength: 2000,
            decoration: fieldDecoration(
              'Нэмэлт тайлбар',
              Icons.edit_note_rounded,
            ).copyWith(counterText: ''),
          ),
        ],
      ),
    );
  }

  InputDecoration fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: blue),
      filled: true,
      fillColor: background,
      contentPadding: const EdgeInsets.all(17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
    );
  }

  Widget priceSummary(ServiceTariff tariff) {
    final amount = total(tariff);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Төлбөрийн задаргаа',
            style: TextStyle(
              color: navy,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 18),

          if (quantities.isEmpty)
            const Text(
              'Хийлгэх ажлаа сонгоно уу.',
              style: TextStyle(color: muted),
            ),

          for (final item in tariff.items)
            if ((quantities[item.id] ?? 0) > 0)
              priceRow(
                '${item.title} × ${quantities[item.id]}',
                item.unitPrice * quantities[item.id]!,
              ),

          if (quantities.isNotEmpty)
            priceRow('Дуудлагын төлбөр', tariff.callFee),

          const Divider(height: 28),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Нийт төлбөр',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),

              Text(
                '${money(amount)} ₮',
                style: const TextStyle(
                  color: blue,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          const Text(
            'Дуудлагын төлбөр нэг удаа нэмэгдэнэ.',
            style: TextStyle(color: muted, fontSize: 12),
          ),

          if (quantities.isNotEmpty && amount == 0)
            const Text(
              'Нийт үнийн дүн зөвшөөрөгдсөн хэмжээнээс хэтэрсэн.',
              style: TextStyle(color: Colors.red),
            ),
        ],
      ),
    );
  }

  Widget priceRow(String label, int amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: muted, fontSize: 13),
            ),
          ),

          const SizedBox(width: 10),

          Text(
            '${money(amount)} ₮',
            style: const TextStyle(color: navy, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget bottomBar(ServiceTariff? tariff, int amount) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Нийт төлбөр',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          '${money(amount)} ₮',
                          style: const TextStyle(
                            color: navy,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: blue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: tariff == null || amount <= 0 || isSubmitting
                            ? null
                            : () => submitOrder(tariff),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isUrgent ? 'Provider хайх →' : 'Захиалах →',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget orderTypeSelector() {
    return Row(
      children: [
        Expanded(
          child: orderTypeCard(
            urgent: true,
            title: 'Яаралтай захиалга',
            subtitle: 'Ойр байгаа Provider хайх',
            icon: Icons.bolt_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: orderTypeCard(
            urgent: false,
            title: 'Цаг товлох',
            subtitle: 'Өдөр, цаг сонгох',
            icon: Icons.calendar_month_rounded,
          ),
        ),
      ],
    );
  }

  Widget orderTypeCard({
    required bool urgent,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = isUrgent == urgent;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: isSubmitting
          ? null
          : () {
              setState(() {
                isUrgent = urgent;
              });
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? blue.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? blue : border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: selected ? blue : muted, size: 30),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: navy,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget gpsLocationCard() {
    final location = customerLocation;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on_rounded, color: blue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Үйлчилгээ авах байршил',
                  style: TextStyle(
                    color: navy,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Таны байршлыг ашиглан хамгийн ойр '
            'үйлчилгээ үзүүлэгчийг хайна.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: isLocating || isSubmitting
                  ? null
                  : getCustomerLocation,
              icon: isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: Text(
                isLocating
                    ? 'Байршил тодорхойлж байна...'
                    : location == null
                    ? 'Миний байршлыг авах'
                    : 'Байршил шинэчлэх',
              ),
            ),
          ),
          if (location != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Байршил амжилттай тодорхойлогдлоо',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Latitude: '
                    '${location.latitude.toStringAsFixed(6)}',
                  ),
                  Text(
                    'Longitude: '
                    '${location.longitude.toStringAsFixed(6)}',
                  ),
                  Text(
                    'Нарийвчлал: '
                    '${location.accuracy.toStringAsFixed(0)} м',
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
