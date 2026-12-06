import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Settings extends ChangeNotifier {
  Settings(this.preferences);
  final SharedPreferences preferences;
  ThemeMode get theme => ThemeMode.values.firstWhere(
    (mode) => mode.name == preferences.getString('theme'),
    orElse: () => ThemeMode.system,
  );
  Future<void> setTheme(ThemeMode mode) async {
    await preferences.setString('theme', mode.name);
    notifyListeners();
  }
}
