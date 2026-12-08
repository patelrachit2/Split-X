import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_service.dart';

class SplitXRepository {
  // ============================================================
  // SINGLETON
  // ============================================================

  static final SplitXRepository instance = SplitXRepository._internal();

  factory SplitXRepository() {
    return instance;
  }

  SplitXRepository._internal();

  // ============================================================
  // RETROFIT API SERVICE
  // ============================================================

  late final ApiService _api = ApiService.create();

  // ============================================================
  // SHARED PREFERENCES KEYS
  // ============================================================

  static const String _keyIsLoggedIn = 'isLoggedIn';
  static const String _keySessionToken = 'sessionToken';
  static const String _keyUserId = 'userId';
  static const String _keyEmail = 'userEmail';
  static const String _keyName = 'userName';
  static const String _keyPhone = 'userPhone';

  // ============================================================
  // CURRENT USER ID
  // ============================================================

  Future<String?> get userId async {
    final prefs = await SharedPreferences.getInstance();

    return prefs.getString(_keyUserId);
  }

  // ============================================================
  // REQUIRE USER ID
  // ============================================================

  Future<String> _requireUserId() async {
    final prefs = await SharedPreferences.getInstance();

    final id = prefs.getString(_keyUserId);

    if (id == null || id.trim().isEmpty) {
      throw Exception('Please login again.');
    }

    return id;
  }

  // ============================================================
  // LOGIN STATUS
  // ============================================================

  Future<bool> get isLoggedIn async {
    final prefs = await SharedPreferences.getInstance();

    final loggedIn = prefs.getBool(_keyIsLoggedIn) ?? false;

    final id = prefs.getString(_keyUserId);

    return loggedIn && id != null && id.isNotEmpty;
  }

  // ============================================================
  // SAVE LOGIN SESSION
  // ============================================================

  Future<void> _saveLoginData(Map<String, dynamic> response) async {
    final prefs = await SharedPreferences.getInstance();
    final data = response['data'];
    final sessionToken =
        _stringValue(response['token']) ??
            (data is Map ? _stringValue(data['token']) : null);

    if (sessionToken == null) {
      throw Exception('Login response did not include a session token.');
    }

    String? foundUserId;
    String? foundEmail;
    String? foundName;
    String? foundPhone;

    // ----------------------------------------------------------
    // DIRECT RESPONSE
    // ----------------------------------------------------------

    foundUserId = _stringValue(response['userId']);

    foundEmail = _stringValue(response['email']);

    foundName = _stringValue(response['name']);

    foundPhone = _stringValue(response['phone']);

    // ----------------------------------------------------------
    // DATA OBJECT
    // ----------------------------------------------------------

    if (data is Map) {
      foundUserId ??= _stringValue(data['userId']);

      foundEmail ??= _stringValue(data['email']);

      foundName ??= _stringValue(data['name']);

      foundPhone ??= _stringValue(data['phone']);
    }

    // ----------------------------------------------------------
    // USER OBJECT
    // ----------------------------------------------------------

    final user = response['user'];

    if (user is Map) {
      foundUserId ??= _stringValue(user['userId']);

      foundUserId ??= _stringValue(user['id']);

      foundEmail ??= _stringValue(user['email']);

      foundName ??= _stringValue(user['name']);

      foundPhone ??= _stringValue(user['phone']);
    }

    // ----------------------------------------------------------
    // USER ID REQUIRED
    // ----------------------------------------------------------

    if (foundUserId == null || foundUserId!.isEmpty) {
      throw Exception(
        response['message']?.toString() ??
            'Login successful, but user ID was not returned by server.',
      );
    }

    // ----------------------------------------------------------
    // SAVE LOGIN DATA
    // ----------------------------------------------------------

    await prefs.setBool(_keyIsLoggedIn, true);

    await prefs.setString(_keySessionToken, sessionToken);

    await prefs.setString(_keyUserId, foundUserId!);

    if (foundEmail != null && foundEmail!.isNotEmpty) {
      await prefs.setString(_keyEmail, foundEmail!);
    }

    if (foundName != null && foundName!.isNotEmpty) {
      await prefs.setString(_keyName, foundName!);
    }

    if (foundPhone != null && foundPhone!.isNotEmpty) {
      await prefs.setString(_keyPhone, foundPhone!);
    }
  }

  // ============================================================
  // STRING HELPER
  // ============================================================

  String? _stringValue(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();

    if (text.isEmpty || text == 'null') {
      return null;
    }

    return text;
  }

  // ============================================================
  // COMMON CALL
  //
  // Existing screens can continue using:
  //
  // SplitXRepository.instance.call('groups.list');
  //
  // ============================================================

  Future<Map<String, dynamic>> call(
      String action, [
        Map<String, dynamic>? data,
      ]) async {
    final payload = <String, dynamic>{};

    // ----------------------------------------------------------
    // ADD EXTRA DATA
    // ----------------------------------------------------------

    if (data != null) {
      payload.addAll(data);
    }

    // ----------------------------------------------------------
    // PUBLIC ACTIONS
    // ----------------------------------------------------------

    const publicActions = {
      'health',
      'signup',
      'signup.request',
      'login',
      'forgotPassword',
      'verifyOtp',
      'resetPassword',
    };

    // ----------------------------------------------------------
    // PROTECTED ACTIONS
    // ----------------------------------------------------------

    if (!publicActions.contains(action)) {
      final id = await _requireUserId();
      final prefs = await SharedPreferences.getInstance();
      final sessionToken = prefs.getString(_keySessionToken)?.trim();

      if (sessionToken == null || sessionToken.isEmpty) {
        throw Exception('Session expired. Please sign in again.');
      }

      payload['token'] = sessionToken;

      // Keep manually supplied userId if a screen provides one.
      payload.putIfAbsent('userId', () => id);
    }

    // ----------------------------------------------------------
    // API CALL
    // ----------------------------------------------------------

    final response = await _api.call(action, payload);

    // ----------------------------------------------------------
    // BACKEND ERROR
    // ----------------------------------------------------------

    if (response['success'] == false) {
      final message =
          response['error']?.toString() ??
              response['message']?.toString() ??
              'Something went wrong.';

      if (message.toLowerCase().contains('session expired')) {
        await clearLocalSession();
      }

      throw Exception(message);
    }

    return response;
  }

  // ============================================================
  // JOIN GROUP
  // ============================================================
  //
  // The invitation is addressed to an email address.  Send that
  // address with the saved user ID so the server can create the
  // member row for the account that received the invitation.
  // Older deployments safely ignore the additional email field.
  Future<Map<String, dynamic>> joinGroup(String inviteCode) async {
    final code = inviteCode.replaceAll(RegExp(r'\s+'), '').toUpperCase();

    if (code.isEmpty) {
      throw Exception('Enter the invite code.');
    }

    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_keyEmail)?.trim();

    return call('groups.join', {
      'inviteCode': code,
      if (email != null && email.isNotEmpty) 'email': email,
    });
  }

  // ============================================================
  // SIGN IN
  // ============================================================

  Future<Map<String, dynamic>> signIn(String email, String password) async {
    final response = await _api.login(email: email, password: password);

    if (response['success'] != true) {
      final message =
          response['error']?.toString() ??
              response['message']?.toString() ??
              'Invalid email or password.';

      throw Exception(message);
    }

    // IMPORTANT:
    // Login ke time userId local storage mein save hoga.
    await _saveLoginData(response);

    return response;
  }

  // ============================================================
  // SIGN UP
  // ============================================================

  Future<Map<String, dynamic>> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String code,
  }) async {
    final response = await _api.signup(
      name: name,
      email: email,
      phone: phone,
      password: password,
      code: code,
    );

    if (response['success'] != true) {
      final message =
          response['error']?.toString() ??
              response['message']?.toString() ??
              'Signup failed.';

      throw Exception(message);
    }

    // IMPORTANT:
    // Signup ke baad local login session SAVE nahi karna.
    //
    // Backend Google Sheet ke Users sheet mein
    // userId already create/save karta hai.
    //
    // User signup ke baad Login karega.
    // Login ke response se SAME userId
    // SharedPreferences mein save hoga.

    return response;
  }

  // ============================================================
  // SIGN OUT
  // ============================================================

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();

    final id = prefs.getString(_keyUserId);
    final token = prefs.getString(_keySessionToken);

    // ----------------------------------------------------------
    // BACKEND LOGOUT
    // ----------------------------------------------------------

    if (id != null && id.isNotEmpty && token != null && token.isNotEmpty) {
      try {
        await _api.logout(userId: id, token: token);
      } catch (_) {
        // Local session will still be cleared.
      }
    }

    // ----------------------------------------------------------
    // CLEAR LOCAL SESSION
    // ----------------------------------------------------------

    await prefs.remove(_keyIsLoggedIn);

    await prefs.remove(_keySessionToken);

    await prefs.remove(_keyUserId);

    await prefs.remove(_keyEmail);

    await prefs.remove(_keyName);

    await prefs.remove(_keyPhone);
  }

  // ============================================================
  // RESTORE SESSION
  // ============================================================

  Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();

    final loggedIn = prefs.getBool(_keyIsLoggedIn) ?? false;

    final id = prefs.getString(_keyUserId);
    final token = prefs.getString(_keySessionToken);

    if (!loggedIn ||
        id == null ||
        id.trim().isEmpty ||
        token == null ||
        token.trim().isEmpty) {
      return false;
    }

    return true;
  }

  // ============================================================
  // GET SAVED USER
  // ============================================================

  Future<Map<String, String?>> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();

    return {
      'userId': prefs.getString(_keyUserId),
      'email': prefs.getString(_keyEmail),
      'name': prefs.getString(_keyName),
      'phone': prefs.getString(_keyPhone),
    };
  }

  // ============================================================
  // CLEAR LOCAL SESSION
  // ============================================================

  Future<void> clearLocalSession() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_keyIsLoggedIn);

    await prefs.remove(_keySessionToken);

    await prefs.remove(_keyUserId);

    await prefs.remove(_keyEmail);

    await prefs.remove(_keyName);

    await prefs.remove(_keyPhone);
  }
}

