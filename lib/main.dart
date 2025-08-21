import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:home_control/pages/login_page.dart';
import 'package:home_control/pages/button_nav.dart';
import 'package:home_control/pages/config_page.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Home Electronics Control',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const SplashScreen(),
      routes: {
        '/home': (context) => const BottomNav(),
        '/config': (context) => const ConfigPage(),
      },
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Future.delayed(const Duration(milliseconds: 800), () {
      if (Navigator.canPop(context)) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AuthOrHomePage()),
      );
    });
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Image.asset(
          'assets/splashscreen.png',
          width: size.width * 0.7,
          height: size.width * 0.7,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Text('Splash not found', style: TextStyle(color: Colors.red)),
        ),
      ),
    );
  }
}

class AuthOrHomePage extends StatelessWidget {
  const AuthOrHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasData) {
          return const BottomNav();
        } else {
          return const AuthPage();
        }
      },
    );
  }
}

// ...existing code...

// NOTE: If you see a native splash before this, remove or update it in android/app/src/main/res/drawable/launch_background.xml and ios/Runner/Assets.xcassets/LaunchImage.imageset, or remove flutter_native_splash config from pubspec.yaml and run flutter clean & flutter pub get.