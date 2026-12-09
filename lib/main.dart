import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'demo.dart';
import 'mobility.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured = await initializeMobility();
  runApp(MobilityApp(configured: configured));
}

Future<bool> initializeMobility() async {
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const key = String.fromEnvironment('FIREBASE_API_KEY');
  const app = String.fromEnvironment('FIREBASE_APP_ID');
  const sender = String.fromEnvironment('FIREBASE_SENDER_ID');
  if ([project, key, app, sender].any((value) => value.isEmpty)) {
    return false;
  }
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: key,
      appId: app,
      messagingSenderId: sender,
      projectId: project,
      iosBundleId: 'br.com.brasilmobilidade.brasilMobilidade',
    ),
  );
  return true;
}

class MobilityApp extends StatelessWidget {
  const MobilityApp({super.key, required this.configured});

  final bool configured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Brasil Mobilidade',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff19ce70),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff101713),
      ),
      home: configured
          ? StreamBuilder<User?>(
              stream: FirebaseAuth.instance.idTokenChanges(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const StatusScreen('Falha ao verificar a sessão.');
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const StatusScreen('Verificando sessão…');
                }
                final user = snapshot.data;
                return user == null
                    ? const AccountScreen()
                    : SessionScreen(key: ValueKey(user.uid), user: user);
              },
            )
          : const Scaffold(
              body: SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Firebase ainda não configurado neste aplicativo.'),
                      DemoButton(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
