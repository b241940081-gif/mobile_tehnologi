import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../models/user_model.dart';

import '../welcome/welcome_screen.dart';
import '../customer/home_screen.dart';
import '../provider/provider_dashboard.dart';
import '../admin/admin_dashboard.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Нэвтрэлтийн төлөв шалгахад алдаа гарлаа.'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final firebaseUser = snapshot.data;

        if (firebaseUser == null) {
          return const WelcomeScreen();
        }

        return _RoleGate(
          key: ValueKey(firebaseUser.uid),
          uid: firebaseUser.uid,
        );
      },
    );
  }
}

class _RoleGate extends StatefulWidget {
  final String uid;

  const _RoleGate({super.key, required this.uid});

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  late Future<UserModel> _userFuture;

  @override
  void initState() {
    super.initState();
    _userFuture = AuthService.instance.getUserData(widget.uid);
  }

  void _retry() {
    setState(() {
      _userFuture = AuthService.instance.getUserData(widget.uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return _buildError('Хэрэглэгчийн мэдээлэл авах боломжгүй байна.');
        }

        final user = snapshot.data!;

        switch (user.role) {
          case 'customer':
            return const HomeScreen();

          case 'provider':
            return const ProviderDashboard();

          case 'admin':
            return const AdminDashboard();

          default:
            return _buildError('Хэрэглэгчийн эрх буруу байна.');
        }
      },
    );
  }

  Widget _buildError(String message) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _retry,
                child: const Text('Дахин оролдох'),
              ),
              TextButton(
                onPressed: () async {
                  await AuthService.instance.logout();
                },
                child: const Text('Гарах'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
