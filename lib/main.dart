// lib/main.dart

import 'dart:ui';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:split_bill_app/screens/billing_detail_screen.dart';
import 'package:split_bill_app/screens/friend_screen.dart';
import 'package:split_bill_app/screens/history_screen.dart';
import 'package:split_bill_app/screens/home_screen.dart';
import 'package:split_bill_app/screens/inbox_screen.dart';
import 'package:split_bill_app/screens/request_screen.dart';
import 'firebase_options.dart';
import 'screens/ocr_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/create_billing_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FlutterError.onError = (details) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true; // Prevents the default error handling
  };
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xff9ea8db),
        textSelectionTheme: const TextSelectionThemeData(
          selectionHandleColor: Color(0xff9ea8db),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xff9ea8db),
            foregroundColor: Colors.white,
          ),
        ),
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/friend': (context) => const FriendScreen(),
        '/ocr': (_) => const OCRScreen(),
        '/inbox': (context) => const InboxScreen(),
        '/form-billing': (context) => const CreateBillingScreen(),
        '/request': (context) => const RequestScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/billing-detail') {
          final args = settings.arguments as List<String>;
          final billingId = args[0];
          final uid = args[1];
          return MaterialPageRoute(
            builder:
                (context) =>
                    BillingDetailScreen(billingId: billingId, uid: uid),
          );
        } else if (settings.name == '/history') {
          final userId = settings.arguments as String;
          return MaterialPageRoute(
            builder: (context) => HistoryPage(userId: userId),
          );
        }
        return null;
      },
    );
  }
}
