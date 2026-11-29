import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'core/theme/app_theme.dart';

import 'data/mock_orders.dart';
import 'data/mock_notifications.dart';
import 'data/mock_provider.dart';
import 'data/mock_services.dart';

import 'screens/auth/auth_gate.dart';
import 'services/provider_location_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase initialization
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  debugPrint('Firebase initialized successfully!');

  // Захиалгуудыг сэргээх
  await MockOrders.instance.loadOrders();

  // Мэдэгдлүүдийг сэргээх
  await MockNotifications.instance.loadNotifications();

  // Provider-ийн мэдээллийг сэргээх
  await MockProvider.instance.loadProvider();
  ProviderLocationService.instance.initialize();

  // Firestore үйлчилгээний Realtime listener
  MockServices.instance.initialize();

  // Аппыг ажиллуулах
  runApp(const TusGoApp());
}

class TusGoApp extends StatelessWidget {
  const TusGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TusGo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}
