class ServicePrice {
  final String serviceId;
  final String pricingType;
  final int unitPrice;
  final String unit;

  const ServicePrice({
    required this.serviceId,
    required this.pricingType,
    required this.unitPrice,
    required this.unit,
  });

  bool get isFixed => pricingType == 'fixed';
  bool get isQuantity => pricingType == 'quantity';
  bool get isQuote => pricingType == 'quote';

  factory ServicePrice.fromMap(String id, Map<String, dynamic> data) {
    return ServicePrice(
      serviceId: id,
      pricingType: data['pricingType'] as String,
      unitPrice: data['unitPrice'] as int,
      unit: data['unit'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {'pricingType': pricingType, 'unitPrice': unitPrice, 'unit': unit};
  }

  int? calculateTotal(int quantity) {
    if (isQuote) return null;
    if (quantity <= 0) {
      throw ArgumentError('Тоо хэмжээ буруу байна.');
    }
    return isFixed ? unitPrice : unitPrice * quantity;
  }
}

const defaultServicePrices = [
  ServicePrice(
    serviceId: 'water',
    pricingType: 'quantity',
    unitPrice: 100,
    unit: 'литр',
  ),
  ServicePrice(
    serviceId: 'fuel',
    pricingType: 'quantity',
    unitPrice: 15000,
    unit: 'шуудай',
  ),
  ServicePrice(
    serviceId: 'waste',
    pricingType: 'fixed',
    unitPrice: 3000,
    unit: 'удаа',
  ),
  ServicePrice(
    serviceId: 'electric',
    pricingType: 'quote',
    unitPrice: 0,
    unit: 'ажил',
  ),
  ServicePrice(
    serviceId: 'packing',
    pricingType: 'quantity',
    unitPrice: 3000,
    unit: 'шуудай',
  ),
  ServicePrice(
    serviceId: 'grass',
    pricingType: 'quantity',
    unitPrice: 1000,
    unit: 'м²',
  ),
  ServicePrice(
    serviceId: 'cleaning',
    pricingType: 'quantity',
    unitPrice: 20000,
    unit: 'цаг',
  ),
  ServicePrice(
    serviceId: 'babysitting',
    pricingType: 'quantity',
    unitPrice: 15000,
    unit: 'цаг',
  ),
  ServicePrice(
    serviceId: 'plumbing',
    pricingType: 'quote',
    unitPrice: 0,
    unit: 'ажил',
  ),
  ServicePrice(
    serviceId: 'furniture',
    pricingType: 'quote',
    unitPrice: 0,
    unit: 'ажил',
  ),
  ServicePrice(
    serviceId: 'moving',
    pricingType: 'quote',
    unitPrice: 0,
    unit: 'ажил',
  ),
  ServicePrice(
    serviceId: 'window_cleaning',
    pricingType: 'quantity',
    unitPrice: 5000,
    unit: 'м²',
  ),
  ServicePrice(
    serviceId: 'yard_cleaning',
    pricingType: 'quantity',
    unitPrice: 1000,
    unit: 'м²',
  ),
  ServicePrice(
    serviceId: 'snow_removal',
    pricingType: 'quantity',
    unitPrice: 1000,
    unit: 'м²',
  ),
];
