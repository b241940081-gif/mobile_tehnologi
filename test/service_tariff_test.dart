import 'package:flutter_test/flutter_test.dart';

import 'package:tusgo_v2/models/service_tariff.dart';

void main() {
  final electric = defaultTariffs.firstWhere((t) => t.serviceId == 'electric');
  test('14 distinct service tariffs', () {
    expect(defaultTariffs.length, 14);
    expect(defaultTariffs.map((t) => t.serviceId).toSet().length, 14);
  });
  test('call fee charged once', () {
    expect(electric.calculateTotal({'electric_1': 2, 'electric_2': 1}), 45000);
  });
  test('empty selection costs zero', () {
    expect(electric.calculateTotal({}), 0);
  });
  test('negative quantity rejected', () {
    expect(
      () => electric.calculateTotal({'electric_1': -1}),
      throwsArgumentError,
    );
  });
  test('unknown item rejected', () {
    expect(() => electric.calculateTotal({'unknown': 1}), throwsStateError);
  });
}
