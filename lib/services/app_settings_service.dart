import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Theme, privacy lock, and local safety preferences.
class AppSettingsService extends ChangeNotifier {
  static final AppSettingsService _instance = AppSettingsService._internal();
  factory AppSettingsService() => _instance;
  AppSettingsService._internal();

  static const _themeKey = 'app_dark_theme';
  static const _pinHashKey = 'privacy_pin_hash';
  static const _pinEnabledKey = 'privacy_pin_enabled';
  static const _nearbyKey = 'prefer_nearby_cases';

  bool _darkMode = false;
  bool _pinEnabled = false;
  String _pinHash = '';
  bool _preferNearby = false;
  bool _unlockedThisSession = false;
  bool _loaded = false;

  bool get darkMode => _darkMode;
  bool get pinEnabled => _pinEnabled;
  bool get preferNearby => _preferNearby;
  bool get isLoaded => _loaded;
  bool get needsUnlock => _pinEnabled && _pinHash.isNotEmpty && !_unlockedThisSession;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _darkMode = prefs.getBool(_themeKey) ?? false;
      _pinEnabled = prefs.getBool(_pinEnabledKey) ?? false;
      _pinHash = prefs.getString(_pinHashKey) ?? '';
      _preferNearby = prefs.getBool(_nearbyKey) ?? false;
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _darkMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeKey, value);
  }

  Future<void> setPreferNearby(bool value) async {
    _preferNearby = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_nearbyKey, value);
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode('fmp-pin:$pin')).toString();

  Future<bool> setPin(String pin) async {
    final cleaned = pin.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.length != 4) return false;
    _pinHash = _hashPin(cleaned);
    _pinEnabled = true;
    _unlockedThisSession = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinHashKey, _pinHash);
    await prefs.setBool(_pinEnabledKey, true);
    return true;
  }

  Future<void> clearPin() async {
    _pinHash = '';
    _pinEnabled = false;
    _unlockedThisSession = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinHashKey);
    await prefs.setBool(_pinEnabledKey, false);
  }

  bool unlock(String pin) {
    if (_pinHash.isEmpty) {
      _unlockedThisSession = true;
      notifyListeners();
      return true;
    }
    final ok = _hashPin(pin) == _pinHash;
    if (ok) {
      _unlockedThisSession = true;
      notifyListeners();
    }
    return ok;
  }

  void lockNow() {
    if (_pinEnabled && _pinHash.isNotEmpty) {
      _unlockedThisSession = false;
      notifyListeners();
    }
  }
}
