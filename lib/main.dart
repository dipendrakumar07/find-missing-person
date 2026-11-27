import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'services/app_settings_service.dart';
import 'services/saved_cases_service.dart';
import 'theme/app_theme.dart';
import 'widgets/privacy_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization notice: $e');
    try {
      await Firebase.initializeApp();
    } catch (_) {}
  }
  await AppSettingsService().load();
  SavedCasesService().load();
  runApp(const FindMissingPersonApp());
}

class FindMissingPersonApp extends StatelessWidget {
  const FindMissingPersonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettingsService(),
      builder: (context, _) {
        return MaterialApp(
          title: 'FindMissingPerson',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: AppSettingsService().darkMode ? ThemeMode.dark : ThemeMode.light,
          home: const PrivacyLockGate(child: HomeScreen()),
        );
      },
    );
  }
}
