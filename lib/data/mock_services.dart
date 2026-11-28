import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_item.dart';
import '../services/service_repository.dart';

class MockServices extends ChangeNotifier {
  MockServices._();

  static final MockServices instance = MockServices._();

  final ServiceRepository _repository = ServiceRepository.instance;

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _servicesSubscription;

  final Map<String, bool> _serviceStates = {};

  bool _isLoading = false;
  bool _isReady = false;
  String? _error;
  int _sessionVersion = 0;

  bool get isLoading => _isLoading;
  bool get isReady => _isReady;
  String? get error => _error;

  // Firebase Authentication төлөвийг хянах
  void initialize() {
    debugPrint('SERVICE: Initialize started');

    if (_authSubscription != null) return;

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        debugPrint('SERVICE: Auth state changed');
        debugPrint('SERVICE: User UID = ${user?.uid}');

        _handleAuthChange(user);
      },
      onError: (Object error) {
        debugPrint('SERVICE: Auth error = $error');
      },
    );
  }

  // Нэвтрэх болон гарах үед ажиллана
  Future<void> _handleAuthChange(User? user) async {
    final version = ++_sessionVersion;

    final previousSubscription = _servicesSubscription;
    _servicesSubscription = null;

    _serviceStates.clear();
    _isReady = false;
    _isLoading = user != null;
    _error = null;

    notifyListeners();

    await previousSubscription?.cancel();

    if (version != _sessionVersion) return;

    // Хэрэглэгч гарахад listener зогсоно
    if (user == null) return;

    debugPrint('SERVICE: Firestore listener started');
    // Firestore Realtime listener

    _servicesSubscription = _repository.watchServices().listen(
      (snapshot) {
        if (version != _sessionVersion) return;

        _serviceStates.clear();

        for (final doc in snapshot.docs) {
          final data = doc.data();

          _serviceStates[doc.id] = data['isActive'] == true;
        }

        _isLoading = false;
        _isReady = true;
        _error = null;

        notifyListeners();

        debugPrint(
          'Firestore services loaded: '
          '${snapshot.docs.length}',
        );
      },
      onError: (Object error) {
        if (version != _sessionVersion) return;

        _serviceStates.clear();
        _isLoading = false;
        _isReady = false;
        _error = error.toString();

        debugPrint('Firestore services error: $error');

        notifyListeners();
      },
    );
  }

  // Дахин мэдээлэл ачаалах
  Future<void> loadServices() async {
    initialize();

    await _handleAuthChange(FirebaseAuth.instance.currentUser);
  }

  // Үйлчилгээ идэвхтэй эсэх
  bool isActive(String serviceId) {
    if (!_isReady) return false;

    return _serviceStates[serviceId] == true;
  }

  // Идэвхтэй үйлчилгээний жагсаалт
  List<ServiceItem> get activeServices {
    return services.where((service) {
      return isActive(service.id);
    }).toList();
  }

  // Идэвхтэй үйлчилгээний тоо
  int get activeCount => activeServices.length;

  // Admin үйлчилгээний төлөв өөрчлөх
  Future<void> setActive(String serviceId, bool active) async {
    if (!_isReady) {
      throw StateError('Үйлчилгээний мэдээлэл ачаалагдаагүй байна.');
    }

    if (!_serviceStates.containsKey(serviceId)) {
      throw StateError('Үйлчилгээ олдсонгүй.');
    }

    await _repository.setActive(serviceId, active);
  }

  @override
  void dispose() {
    _sessionVersion++;
    _authSubscription?.cancel();
    _servicesSubscription?.cancel();

    super.dispose();
  }
}
