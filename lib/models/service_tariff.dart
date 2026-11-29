class TariffItem {
  final String id, title, unit;
  final int unitPrice;
  const TariffItem(this.id, this.title, this.unitPrice, this.unit);
}

class ServiceTariff {
  final String serviceId;
  final int callFee;
  final List<TariffItem> items;
  const ServiceTariff(this.serviceId, this.callFee, this.items);

  int calculateTotal(Map<String, int> quantities) {
    var subtotal = 0;
    for (final entry in quantities.entries) {
      if (entry.value < 0 || entry.value > 10000) {
        throw ArgumentError('Invalid quantity');
      }
      final item = items.firstWhere((item) => item.id == entry.key);
      subtotal += item.unitPrice * entry.value;
    }
    if (subtotal == 0) return 0;
    final total = subtotal + callFee;
    if (total > 100000000) throw ArgumentError('Total exceeds limit');
    return total;
  }
}

const defaultTariffs = <ServiceTariff>[
  ServiceTariff('water', 5000, [
    TariffItem('water_1', 'Ундны ус', 100, 'литр'),
    TariffItem('water_2', 'Ахуйн ус', 80, 'литр'),
  ]),
  ServiceTariff('fuel', 5000, [
    TariffItem('fuel_1', 'Түлээ', 15000, 'шуудай'),
    TariffItem('fuel_2', 'Нүүрс', 15000, 'шуудай'),
  ]),
  ServiceTariff('waste', 10000, [
    TariffItem('waste_1', 'Жижиг ачаа', 15000, 'удаа'),
    TariffItem('waste_2', 'Дунд ачаа', 30000, 'удаа'),
    TariffItem('waste_3', 'Том ачаа', 60000, 'удаа'),
  ]),
  ServiceTariff('electric', 10000, [
    TariffItem('electric_1', 'Розетка, унтраалга солих', 10000, 'ш'),
    TariffItem('electric_2', 'Гэрэл суурилуулах', 15000, 'ш'),
    TariffItem('electric_3', 'Гэмтэл оношлох', 20000, 'удаа'),
    TariffItem('electric_4', 'Утас татах', 5000, 'м'),
    TariffItem('electric_5', 'Самбар угсрах', 100000, 'ш'),
  ]),
  ServiceTariff('packing', 5000, [
    TariffItem('packing_1', 'Түлээ савлах', 3000, 'шуудай'),
    TariffItem('packing_2', 'Нүүрс савлах', 3000, 'шуудай'),
  ]),
  ServiceTariff('grass', 5000, [
    TariffItem('grass_1', 'Энгийн өвс хадах', 1000, 'м²'),
    TariffItem('grass_2', 'Өтгөн өвс хадах', 1500, 'м²'),
  ]),
  ServiceTariff('cleaning', 5000, [
    TariffItem('cleaning_1', 'Ерөнхий цэвэрлэгээ', 20000, 'өрөө'),
    TariffItem('cleaning_2', 'Их цэвэрлэгээ', 35000, 'өрөө'),
    TariffItem('cleaning_3', 'Гал тогоо цэвэрлэх', 30000, 'удаа'),
  ]),
  ServiceTariff('babysitting', 0, [
    TariffItem('babysitting_1', 'Өдрийн хүүхэд харах', 15000, 'цаг'),
    TariffItem('babysitting_2', 'Оройн хүүхэд харах', 20000, 'цаг'),
  ]),
  ServiceTariff('plumbing', 10000, [
    TariffItem('plumbing_1', 'Цорго солих', 15000, 'ш'),
    TariffItem('plumbing_2', 'Угаалтуур суурилуулах', 35000, 'ш'),
    TariffItem('plumbing_3', 'Суултуур суурилуулах', 50000, 'ш'),
    TariffItem('plumbing_4', 'Бөглөрөл гаргах', 25000, 'удаа'),
    TariffItem('plumbing_5', 'Хоолой засварлах', 30000, 'удаа'),
  ]),
  ServiceTariff('furniture', 10000, [
    TariffItem('furniture_1', 'Жижиг тавилга засварлах', 15000, 'ш'),
    TariffItem('furniture_2', 'Ширээ, сандал угсрах', 20000, 'ш'),
    TariffItem('furniture_3', 'Ор угсрах', 35000, 'ш'),
    TariffItem('furniture_4', 'Шкаф угсрах', 70000, 'ш'),
    TariffItem('furniture_5', 'Гал тогооны тавилга угсрах', 150000, 'удаа'),
  ]),
  ServiceTariff('moving', 15000, [
    TariffItem('moving_1', 'Жижиг ачаа', 20000, 'удаа'),
    TariffItem('moving_2', 'Нэг өрөө байр', 100000, 'удаа'),
    TariffItem('moving_3', 'Хоёр өрөө байр', 150000, 'удаа'),
    TariffItem('moving_4', 'Гурван өрөө байр', 200000, 'удаа'),
  ]),
  ServiceTariff('window_cleaning', 5000, [
    TariffItem('window_cleaning_1', 'Энгийн цонх', 5000, 'м²'),
    TariffItem('window_cleaning_2', 'Их бохирдолтой цонх', 7500, 'м²'),
  ]),
  ServiceTariff('yard_cleaning', 5000, [
    TariffItem('yard_cleaning_1', 'Энгийн цэвэрлэгээ', 1000, 'м²'),
    TariffItem('yard_cleaning_2', 'Их цэвэрлэгээ', 2000, 'м²'),
  ]),
  ServiceTariff('snow_removal', 5000, [
    TariffItem('snow_removal_1', 'Шинэ цас', 1000, 'м²'),
    TariffItem('snow_removal_2', 'Дагтаршсан цас', 2000, 'м²'),
  ]),
];
