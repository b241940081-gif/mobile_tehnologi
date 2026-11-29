import 'location_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

class MatchingCandidate {
  final String providerId;
  final List<String> serviceIds;
  final bool isAvailable;
  final bool isBusy;
  final double latitude;
  final double longitude;
  final DateTime updatedAt;

  const MatchingCandidate({
    required this.providerId,
    required this.serviceIds,
    required this.isAvailable,
    required this.isBusy,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
  });
}

class MatchingResult {
  final String providerId;
  final double distanceKm;

  const MatchingResult({required this.providerId, required this.distanceKm});
}

class SmartMatchingService {
  SmartMatchingService._();

  static final instance = SmartMatchingService._();

  static const offerDuration = Duration(seconds: 30);

  static const locationMaxAge = Duration(seconds: 60);

  static const searchRadii = [3.0, 5.0, 10.0];
  Future<List<MatchingCandidate>> loadCandidates({
    required String serviceId,
    required Set<String> busyProviderIds,
  }) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('provider_matching')
        .where('serviceIds', arrayContains: serviceId)
        .get(const GetOptions(source: Source.server));

    final candidates = <MatchingCandidate>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();

      final latitudeCell = data['latitudeCell'];
      final longitudeCell = data['longitudeCell'];
      final updatedAt = data['updatedAt'];

      if (latitudeCell is! int ||
          longitudeCell is! int ||
          updatedAt is! Timestamp) {
        continue;
      }

      candidates.add(
        MatchingCandidate(
          providerId: doc.id,
          serviceIds: List<String>.from(data['serviceIds'] as List),
          isAvailable: data['isAvailable'] == true,
          isBusy: busyProviderIds.contains(doc.id),
          latitude: latitudeCell / 100.0,
          longitude: longitudeCell / 100.0,
          updatedAt: updatedAt.toDate(),
        ),
      );
    }

    return candidates;
  }

  List<MatchingResult> findProviders({
    required String serviceId,
    required double customerLatitude,
    required double customerLongitude,
    required List<MatchingCandidate> candidates,
    Set<String> excludedProviderIds = const {},
  }) {
    final now = DateTime.now();
    final results = <MatchingResult>[];

    for (final provider in candidates) {
      if (!provider.isAvailable) continue;

      if (provider.isBusy) continue;

      if (!provider.serviceIds.contains(serviceId)) {
        continue;
      }

      if (excludedProviderIds.contains(provider.providerId)) {
        continue;
      }

      final age = now.difference(provider.updatedAt);

      if (age.isNegative || age > locationMaxAge) {
        continue;
      }

      final distance = LocationService.instance.distanceInKm(
        startLatitude: customerLatitude,
        startLongitude: customerLongitude,
        endLatitude: provider.latitude,
        endLongitude: provider.longitude,
      );

      if (!distance.isFinite || distance > searchRadii.last) {
        continue;
      }

      results.add(
        MatchingResult(providerId: provider.providerId, distanceKm: distance),
      );
    }

    results.sort((a, b) {
      final comparison = a.distanceKm.compareTo(b.distanceKm);

      if (comparison != 0) return comparison;

      return a.providerId.compareTo(b.providerId);
    });

    return results;
  }
}
