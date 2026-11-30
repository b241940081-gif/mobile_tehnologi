import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class OrderTrackingService {
  OrderTrackingService._();

  static final instance = OrderTrackingService._();

  StreamSubscription<Position>? _subscription;

  String? _activeOrderId;

  String? get activeOrderId => _activeOrderId;

  Future<void> startTracking(String orderId) async {
    await stopTracking();

    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('GPS асаана уу.');
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Байршлын зөвшөөрөл шаардлагатай.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );

    await _saveLocation(orderId, position);

    _activeOrderId = orderId;

    _subscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen(
          (position) async {
            if (_activeOrderId != orderId) return;

            try {
              await _saveLocation(orderId, position);
            } catch (_) {
              if (_activeOrderId == orderId) {
                await stopTracking();
              }
            }
          },
          onError: (Object error) {
            stopTracking();
          },
        );
  }

  Future<void> _saveLocation(String orderId, Position position) async {
    await FirebaseFirestore.instance
        .collection('order_tracking')
        .doc(orderId)
        .set({
          'latitude': position.latitude,
          'longitude': position.longitude,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> stopTracking() async {
    _activeOrderId = null;
    await _subscription?.cancel();
    _subscription = null;
  }
}
