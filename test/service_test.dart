import 'package:flutter_test/flutter_test.dart';
import 'package:tusgo_v2/models/service_item.dart';

// Pure catalog tests: no Firebase app or network is required.
// Admin activation and provider selection are integration behaviors and
// must be verified against the Firebase Emulator, not by editing local state.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TusGo Service Catalog Tests', () {
    test('The catalog contains exactly 14 services', () {
      expect(services, hasLength(14));
    });

    test('Service IDs are unique and non-empty', () {
      final ids = services.map((service) => service.id).toList();

      expect(ids.every((id) => id.trim().isNotEmpty), isTrue);
      expect(ids.toSet().length, ids.length);
    });

    test('Every service has display information', () {
      for (final service in services) {
        expect(service.title.trim(), isNotEmpty, reason: service.id);
        expect(service.description.trim(), isNotEmpty, reason: service.id);
      }
    });

    test('All expected service IDs exist', () {
      const expectedIds = <String>{
        'water',
        'fuel',
        'waste',
        'electric',
        'packing',
        'grass',
        'cleaning',
        'babysitting',
        'plumbing',
        'furniture',
        'moving',
        'window_cleaning',
        'yard_cleaning',
        'snow_removal',
      };

      expect(services.map((service) => service.id).toSet(), expectedIds);
    });

    test('Water delivery is available in the service catalog', () {
      final water = services.singleWhere((service) => service.id == 'water');

      expect(water.title, 'Ус хүргэлт');
    });
  });
}
