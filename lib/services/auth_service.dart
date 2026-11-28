import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Шинэ хэрэглэгч бүртгэх
  Future<UserModel> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    // Зөвхөн Customer, Provider бүртгүүлэх боломжтой.
    if (role != 'customer' && role != 'provider') {
      throw ArgumentError('Бүртгэлийн эрх буруу байна.');
    }

    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final firebaseUser = credential.user!;

    final user = UserModel(
      uid: firebaseUser.uid,
      name: name.trim(),
      email: firebaseUser.email!,
      phone: phone.trim(),
      role: role,
    );

    try {
      await _firestore.collection('users').doc(user.uid).set(user.toMap());
    } catch (_) {
      try {
        await firebaseUser.delete();
      } finally {
        await _auth.signOut();
      }
      rethrow;
    }

    return user;
  }

  // Хэрэглэгч нэвтрүүлэх
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      final user = await getUserData(credential.user!.uid);

      if (!user.isCustomer && !user.isProvider && !user.isAdmin) {
        throw StateError('Хэрэглэгчийн эрх буруу байна');
      }

      return user;
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  // Firestore-оос хэрэглэгчийн мэдээлэл авах
  Future<UserModel> getUserData(String uid) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    return UserModel.fromFirestore(doc);
  }

  // Одоогийн хэрэглэгчийн мэдээлэл авах
  Future<UserModel?> getCurrentUserData() async {
    final user = _auth.currentUser;

    if (user == null) {
      return null;
    }

    return getUserData(user.uid);
  }

  // Нэр болон утасны дугаар шинэчлэх
  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Хэрэглэгч нэвтрээгүй байна');
    }

    await _firestore.collection('users').doc(user.uid).update({
      'name': name.trim(),
      'phone': phone.trim(),
    });
  }

  // Нууц үг сэргээх
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Системээс гарах
  Future<void> logout() async {
    await _auth.signOut();
  }
}
