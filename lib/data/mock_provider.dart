import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/auth_service.dart';
import 'mock_services.dart';

class MockProvider extends ChangeNotifier {
  MockProvider._();

  static final instance = MockProvider._();

  final _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _auth;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profile;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _user;

  int _version = 0;
  String? _uid;
  String? get currentProviderUid => _uid;

  String name = '';
  String phone = '';
  String description = '';

  final Set<String> selectedServiceIds = {};

  bool isReady = false;
  bool isAvailable = false;
  bool isLoading = false;

  String? error;

  bool provides(String id) => isReady && selectedServiceIds.contains(id);

  Future<void> loadProvider() async {
    _auth ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      _connect(user);
    });
  }

  Future<void> retry() => _connect(FirebaseAuth.instance.currentUser);

  Future<void> _connect(User? user) async {
    final version = ++_version;

    final oldProfile = _profile;
    final oldUser = _user;

    _profile = null;
    _user = null;
    _uid = null;

    name = '';
    phone = '';
    description = '';

    selectedServiceIds.clear();

    isReady = false;
    isAvailable = false;
    isLoading = user != null;

    error = null;

    notifyListeners();

    try {
      await oldProfile?.cancel();
      await oldUser?.cancel();

      if (version != _version || user == null) return;

      final data = await AuthService.instance.getUserData(user.uid);

      if (version != _version) return;

      if (!data.isProvider) {
        isLoading = false;
        notifyListeners();
        return;
      }

      final ref = _db.collection('providers').doc(user.uid);

      await _db.runTransaction<void>((tx) async {
        final doc = await tx.get(ref);

        if (!doc.exists) {
          tx.set(ref, {
            'uid': user.uid,
            'description': '',
            'serviceIds': <String>[],
            'isAvailable': true,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      if (version != _version) return;

      _uid = user.uid;

      name = data.name;
      phone = data.phone;

      // Хэрэглэгчийн мэдээллийг бодит хугацаанд унших
      _user = _db.collection('users').doc(user.uid).snapshots().listen((doc) {
        if (version != _version) return;

        final d = doc.data();

        if (d == null) return;

        name = d['name'] as String;
        phone = d['phone'] as String;

        notifyListeners();
      }, onError: (Object e) => _fail(version, e));

      // Provider мэдээллийг бодит хугацаанд унших
      _profile = ref.snapshots().listen((doc) {
        if (version != _version) return;

        final d = doc.data();

        if (d == null) {
          _fail(version, StateError('Provider олдсонгүй'));
          return;
        }

        description = d['description'] as String;

        isAvailable = d['isAvailable'] == true;

        selectedServiceIds
          ..clear()
          ..addAll((d['serviceIds'] as List).cast<String>());

        isReady = true;
        isLoading = false;
        error = null;

        notifyListeners();
      }, onError: (Object e) => _fail(version, e));
    } catch (e) {
      _fail(version, e);
    }
  }

  void _fail(int version, Object e) {
    if (version != _version) return;

    isReady = false;
    isAvailable = false;
    isLoading = false;

    error = e.toString();

    debugPrint('Provider error: $e');

    notifyListeners();
  }

  String _requireUid() {
    final uid = _uid;

    if (!isReady ||
        uid == null ||
        FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Provider мэдээлэл бэлэн биш байна.');
    }

    return uid;
  }

  // Үйлчилгээ сонгох, сонголтыг цуцлах
  Future<void> toggleService(String serviceId) async {
    final uid = _requireUid();

    final ref = _db.collection('providers').doc(uid);

    await _db.runTransaction<void>((tx) async {
      final doc = await tx.get(ref);

      final ids = (doc.data()!['serviceIds'] as List).cast<String>().toSet();

      if (!ids.remove(serviceId)) {
        if (!MockServices.instance.isActive(serviceId)) {
          throw StateError('Үйлчилгээ идэвхгүй байна.');
        }

        ids.add(serviceId);
      }

      tx.update(ref, {
        'serviceIds': ids.toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Provider ажиллах боломжтой эсэхийг өөрчлөх
  Future<void> setAvailability(bool available) async {
    final uid = _requireUid();

    await _db.collection('providers').doc(uid).update({
      'isAvailable': available,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Хувийн мэдээлэл шинэчлэх
  Future<void> updateProfile({
    required String newName,
    required String newPhone,
    required String newDescription,
  }) async {
    final uid = _requireUid();

    final batch = _db.batch();

    batch.update(_db.collection('users').doc(uid), {
      'name': newName,
      'phone': newPhone,
    });

    batch.update(_db.collection('providers').doc(uid), {
      'description': newDescription,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }
}
