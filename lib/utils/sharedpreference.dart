import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferenceUtil {
  // Key for login status
  static const String keyIsLoggedIn = 'isLoggedIn';

  // Login status save karne ke liye
  static Future<void> setLoginStatus(bool isLoggedIn) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyIsLoggedIn, isLoggedIn);
  }

  // Login status get karne ke liye
  static Future<bool> getLoginStatus() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyIsLoggedIn) ?? false;
  }

  // Logout par data clear karne ke liye
  static Future<void> clearPreferences() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
