import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'edit_profile_screen.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  final _pinController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _setPinDialog() async {
    _pinController.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set privacy PIN'),
        content: TextField(
          controller: _pinController,
          maxLength: 4,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            hintText: '4-digit PIN',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final saved = await AppSettingsService().setPin(_pinController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved ? 'Privacy PIN enabled.' : 'PIN must be exactly 4 digits.'),
          backgroundColor: saved ? AppTheme.success : AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Privacy & Security',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListenableBuilder(
        listenable: AppSettingsService(),
        builder: (context, _) {
          final settings = AppSettingsService();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _hero(),
              const SizedBox(height: 16),
              _card(
                title: 'How we protect families',
                children: const [
                  _Bullet('Phone numbers are hidden from the public. Only the reporter and admins can see the full number.'),
                  _Bullet('Total registered report counts are visible only to administrators.'),
                  _Bullet('Biometric facial matching runs securely with encrypted local processing.'),
                  _Bullet('Confidential tips go to admins only and do not appear on the public feed.'),
                  _Bullet('Email stays private unless you choose to show it on your profile.'),
                  _Bullet('Shared alerts use emergency number 112 instead of personal contacts.'),
                ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'Your controls',
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.dark_mode_rounded, color: Color(0xFF1D4ED8)),
                    title: const Text('Dark theme', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Easier on the eyes at night'),
                    value: settings.darkMode,
                    onChanged: (v) => settings.setDarkMode(v),
                  ),
                  const Divider(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.near_me_rounded, color: Color(0xFF059669)),
                    title: const Text('Prefer nearby cases', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Highlight cases matching your profile city'),
                    value: settings.preferNearby,
                    onChanged: (v) => settings.setPreferNearby(v),
                  ),
                  const Divider(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.pin_rounded, color: Color(0xFF7C3AED)),
                    title: const Text('App privacy PIN', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(settings.pinEnabled
                        ? 'PIN lock is on. The app asks for it when opened.'
                        : 'Lock the app with a 4-digit PIN'),
                    value: settings.pinEnabled,
                    onChanged: (v) async {
                      if (v) {
                        await _setPinDialog();
                      } else {
                        await settings.clearPin();
                      }
                    },
                  ),
                  if (settings.pinEnabled)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_clock_rounded, color: Color(0xFF0F172A)),
                      title: const Text('Lock now', style: TextStyle(fontWeight: FontWeight.w600)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        settings.lockNow();
                        Navigator.pop(context);
                      },
                    ),
                  const Divider(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.manage_accounts_rounded, color: Color(0xFF1D4ED8)),
                    title: const Text('Profile visibility', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Hide email, phone and city from other users'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                      );
                    },
                  ),
                  const Divider(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.verified_user_rounded, color: Color(0xFF059669)),
                    title: const Text('Signed-in protection', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      AuthService().isLoggedIn
                          ? 'You are signed in. Reports you post stay linked only to your account.'
                          : 'Sign in to keep your reports private to your account.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'Data we use',
                children: const [
                  _Bullet('Case details you submit (name, photo, last seen location) so the community can help search.'),
                  _Bullet('Your account email for login, OTP and password reset.'),
                  _Bullet('Face matching compares photos you choose with encrypted biometric vectors.'),
                  _Bullet('We do not publish a public dashboard of how many reports were registered.'),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.privacy_tip_rounded, color: Colors.white, size: 28),
          SizedBox(height: 10),
          Text(
            'Family-first privacy',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Sensitive contacts and platform statistics stay locked. Helpers see what they need to search — not private numbers or admin totals.',
            style: TextStyle(color: Color(0xFFDBEAFE), height: 1.4, fontSize: 13.5),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF1D4ED8)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
