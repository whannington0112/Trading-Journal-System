import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  SharedPreferences? _prefs;
  ThemeMode _themeMode = ThemeMode.system;
  bool? _sidebarExtended; // null = follow the screen width

  ThemeMode get themeMode => _themeMode;
  bool? get sidebarExtended => _sidebarExtended;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      final t = prefs.getString('theme_mode');
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == t,
        orElse: () => ThemeMode.system,
      );
      _sidebarExtended = prefs.getBool('sidebar_extended');
      notifyListeners();
    } catch (_) {
      // Storage unavailable: keep defaults.
    }
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _prefs?.setString('theme_mode', mode.name);
    notifyListeners();
  }

  void setSidebarExtended(bool value) {
    _sidebarExtended = value;
    _prefs?.setBool('sidebar_extended', value);
    notifyListeners();
  }
}