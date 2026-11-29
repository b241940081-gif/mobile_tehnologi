import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/mock_provider.dart';
import 'location_service.dart';

class ProviderLocationService extends ChangeNotifier
    with WidgetsBindingObserver {
  ProviderLocationService._();

  static final instance = ProviderLocationService._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _provider = MockProvider.instance;

  Timer? _timer;

  String? _activeUid;
  String? _matchingConsentUid;

  bool _initialized = false;
  bool _updating = false;
  bool _changing = false;
  bool _foreground = true;

  int _session = 0;

  bool get matchingEnabled =>
      _matchingConsentUid != null &&
      _matchingConsentUid == _auth.currentUser?.uid;

  bool get isChanging => _changing;

  String? error;

  void initialize() {
    if (_initialized) return;

    _initialized = true;

    WidgetsBinding.instance.addObserver(this);

    final state = WidgetsBinding.instance.lifecycleState;

    _foreground = state == null || state == AppLifecycleState.resumed;

    _provider.addListener(_syncAvailability);

    _auth.authStateChanges().listen((user) {
      if (_matchingConsentUid != user?.uid) {
        _matchingConsentUid = null;
      }

      _syncAvailability();
      notifyListeners();
    });

    _syncAvailability();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncAvailability();
  }

  Future<void> setMatchingEnabled(bool enabled) async {
    if (_changing) return;

    final uid = _auth.currentUser?.uid;

    if (uid == null ||
        _provider.currentProviderUid != uid ||
        !_provider.isReady) {
      throw StateError('Provider мэдээлэл бэлэн биш байна.');
    }

    _changing = true;
    error = null;
    notifyListeners();

    try {
      if (enabled) {
        if (!_provider.isAvailable) {
          throw StateError('Эхлээд ажиллах боломжтой төлөвөө идэвхжүүлнэ үү.');
        }

        if (_provider.selectedServiceIds.isEmpty) {
          throw StateError('Эхлээд үйлчилгээ сонгоно уу.');
        }

        await LocationService.instance.checkPermission();

        if (_auth.currentUser?.uid != uid ||
            _provider.currentProviderUid != uid ||
            !_provider.isReady ||
            !_provider.isAvailable) {
          throw StateError('Provider төлөв өөрчлөгдсөн байна.');
        }

        _matchingConsentUid = uid;
        _syncAvailability();
      } else {
        _matchingConsentUid = null;

        stop();

        while (_updating) {
          await Future.delayed(const Duration(milliseconds: 100));
        }

        if (_auth.currentUser?.uid == uid) {
          await _db.collection('provider_matching').doc(uid).delete();
        }
      }
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      _changing = false;
      notifyListeners();
    }
  }

  bool _canTrack(String uid) {
    return _foreground &&
        _auth.currentUser?.uid == uid &&
        _matchingConsentUid == uid &&
        _provider.currentProviderUid == uid &&
        _provider.isReady &&
        _provider.isAvailable &&
        _provider.selectedServiceIds.isNotEmpty;
  }

  void _syncAvailability() {
    final uid = _auth.currentUser?.uid;

    if (uid == null || !_canTrack(uid)) {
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

    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(_updateLocation(uid, session));
    });
  }

  Future<void> _updateLocation(String uid, int session) async {
    if (_updating || session != _session || !_canTrack(uid)) {
      return;
    }

    _updating = true;

    try {
      final position = await LocationService.instance.getCurrentLocation();

      if (session != _session || !_canTrack(uid)) {
        return;
      }

      final batch = _db.batch();

      // Нарийн GPS байршил.
      batch.set(_db.collection('provider_locations').doc(uid), {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Smart Matching-д зориулсан ойролцоо байршил.
      batch.set(_db.collection('provider_matching').doc(uid), {
        'latitudeCell': (position.latitude * 100).round(),
        'longitudeCell': (position.longitude * 100).round(),
        'serviceIds': _provider.selectedServiceIds.toList(),
        'isAvailable': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      error = null;

      debugPrint('Provider GPS saved successfully');
      debugPrint('Provider matching saved successfully');

      notifyListeners();
    } catch (e) {
      error = e.toString();

      debugPrint('Provider matching error: $e');

      notifyListeners();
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
