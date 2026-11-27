import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';

/// Private watchlist of missing-person reports for the signed-in user.
class SavedCasesService extends ChangeNotifier {
  static final SavedCasesService _instance = SavedCasesService._internal();
  factory SavedCasesService() => _instance;
  SavedCasesService._internal() {
    load();
  }

  static const _prefix = 'saved_cases_';
  final Set<String> _ids = {};
  bool _loaded = false;

  Set<String> get ids => Set.unmodifiable(_ids);

  String get _key {
    final uid = AuthService().userId;
    return '$_prefix${uid.isEmpty ? 'guest' : uid}';
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _ids
        ..clear()
        ..addAll(prefs.getStringList(_key) ?? const []);
      _loaded = true;
      notifyListeners();
    } catch (_) {
      _loaded = true;
    }
  }

  bool isSaved(String reportId) => _ids.contains(reportId);

  Future<void> toggle(String reportId) async {
    if (_ids.contains(reportId)) {
      _ids.remove(reportId);
    } else {
      _ids.add(reportId);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _ids.toList());
    } catch (e) {
      debugPrint('Saved cases persist notice: $e');
    }
  }
}
