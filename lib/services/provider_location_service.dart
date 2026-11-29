import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/mock_provider.dart';
import 'location_service.dart';

class ProviderLocationService {
  ProviderLocationService._();

  static final instance = ProviderLocationService._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _provider = MockProvider.instance;

  Timer? _timer;

  String? _activeUid;

  bool _initialized = false;
  bool _updating = false;

  int _session = 0;

  void initialize() {
    if (_initialized) return;

    _initialized = true;

    _provider.addListener(_syncAvailability);

    _auth.authStateChanges().listen((_) {
      _syncAvailability();
    });

    _syncAvailability();
  }

  void _syncAvailability() {
    final uid = _auth.currentUser?.uid;

    final available = uid != null && _provider.isReady && _provider.isAvailable;

    if (!available) {
      stop();
      return;
    }

    if (_activeUid == uid && _timer != null) {
      return;
    }

    stop();

    _activeUid = uid;

    final session = _session;

    unawaited(_updateLocation(uid, session));

    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(_updateLocation(uid, session));
    });
  }

  Future<void> _updateLocation(String uid, int session) async {
    if (_updating || session != _session) return;

    _updating = true;

    try {
      final position = await LocationService.instance.getCurrentLocation();

      if (session != _session ||
          _auth.currentUser?.uid != uid ||
          !_provider.isReady ||
          !_provider.isAvailable) {
        return;
      }

      await _db.collection('provider_locations').doc(uid).set({
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final snapshot = await _db
          .collection('provider_locations')
          .doc(uid)
          .get(const GetOptions(source: Source.server));

      debugPrint('Firebase Project: ${_db.app.options.projectId}');
      debugPrint('GPS document path: ${snapshot.reference.path}');
      debugPrint('GPS document exists: ${snapshot.exists}');
      debugPrint('Provider GPS saved successfully');
    } catch (error) {
      debugPrint('Provider GPS error: $error');
    } finally {
      _updating = false;
    }
  }

  void stop() {
    _session++;

    _timer?.cancel();
    _timer = null;

    _activeUid = null;
  }
}
