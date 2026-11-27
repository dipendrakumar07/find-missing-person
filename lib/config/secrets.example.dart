/// Template for application secrets and configuration.
///
/// Copy this file to `lib/config/secrets.dart` and fill values locally.
/// `secrets.dart` is gitignored and must never be shown in the UI.
///
/// Prefer injecting Face++ / Gmail values at build time:
/// flutter run --dart-define=FACEPLUS_API_KEY=... --dart-define=FACEPLUS_API_SECRET=...
class AppSecrets {
  static const String gmailSenderEmail = String.fromEnvironment(
    'GMAIL_SENDER_EMAIL',
    defaultValue: 'your_sender_email@gmail.com',
  );

  static const String gmailAppPassword = String.fromEnvironment(
    'GMAIL_APP_PASSWORD',
    defaultValue: 'your_16_char_google_app_password',
  );

  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSy_YOUR_FIREBASE_API_KEY_HERE',
  );

  static const String facePlusApiKey = String.fromEnvironment(
    'FACEPLUS_API_KEY',
    defaultValue: '',
  );

  static const String facePlusApiSecret = String.fromEnvironment(
    'FACEPLUS_API_SECRET',
    defaultValue: '',
  );

  static const String appsScriptWebhookUrl = String.fromEnvironment(
    'APPS_SCRIPT_WEBHOOK_URL',
    defaultValue: '',
  );
}
