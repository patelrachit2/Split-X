import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'api_service.g.dart';

@RestApi(baseUrl: ApiService.baseUrl)
abstract class ApiService {
  // ============================================================
  // BASE URL
  // ============================================================

  static const String baseUrl =
      'https://script.google.com/macros/s/AKfycbxo7PjPQC2WUcMEbEJS8Dqhtr9ViHuc-P7lQBLMCv0fErWYeNEz3Vy-zWhumaDQsLuVhA/exec';

  // ============================================================
  // RETROFIT CONSTRUCTOR
  // ============================================================

  factory ApiService(Dio dio, {String? baseUrl}) = _ApiService;

  // ============================================================
  // CREATE API SERVICE WITH DIO + INTERCEPTOR
  // ============================================================

  static ApiService create() {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),

        followRedirects: false,

        // IMPORTANT:
        // Allow 3xx so the interceptor can handle
        // Google Apps Script's 302 redirect.
        validateStatus: (status) {
          return status != null && status >= 200 && status < 400;
        },

        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // ==========================================================
    // DIO INTERCEPTOR
    // ==========================================================

    dio.interceptors.add(
      InterceptorsWrapper(
        // --------------------------------------------------------
        // REQUEST
        // --------------------------------------------------------
        onRequest: (options, handler) {
          print('================ SPLITX API REQUEST ================');

          print('➡️ Method : ${options.method}');
          print('➡️ URL    : ${options.uri}');

          if (options.data is Map) {
            final data = Map<String, dynamic>.from(options.data);

            final safeData = Map<String, dynamic>.from(data);

            // Hide password from logs.
            if (safeData.containsKey('password')) {
              safeData['password'] = '********';
            }

            // Hide OTP from logs.
            if (safeData.containsKey('code')) {
              safeData['code'] = '******';
            }

            print('➡️ Data   : $safeData');
          } else {
            print('➡️ Data   : ${options.data}');
          }

          handler.next(options);
        },

        // --------------------------------------------------------
        // RESPONSE
        // --------------------------------------------------------
        onResponse: (response, handler) async {
          final status = response.statusCode;

          // ======================================================
          // GOOGLE APPS SCRIPT 302 REDIRECT
          // ======================================================

          if (status != null && status >= 300 && status < 400) {
            final location = response.headers.value('location');

            print('🔀 Google Apps Script redirect: $location');

            if (location == null || location.trim().isEmpty) {
              handler.reject(
                DioException(
                  requestOptions: response.requestOptions,
                  response: response,
                  type: DioExceptionType.badResponse,
                  message:
                  'Google Apps Script returned ${status} without a redirect URL.',
                ),
              );

              return;
            }

            try {
              // =================================================
              // FOLLOW THE ONE-TIME GOOGLE REDIRECT URL
              // =================================================

              final redirectedResponse = await dio.get(
                location,
                options: Options(
                  followRedirects: true,

                  validateStatus: (status) {
                    return status != null && status >= 200 && status < 400;
                  },
                ),
              );

              print('================ REDIRECT RESPONSE ================');

              print('✅ Status : ${redirectedResponse.statusCode}');

              print('✅ Data   : ${redirectedResponse.data}');

              // Return the final 200 response to Retrofit.
              handler.resolve(redirectedResponse);

              return;
            } catch (e) {
              print('❌ Redirect request failed: $e');

              handler.reject(
                DioException(
                  requestOptions: response.requestOptions,
                  response: response,
                  type: DioExceptionType.connectionError,
                  error: e,
                  message: 'Unable to follow Google Apps Script redirect.',
                ),
              );

              return;
            }
          }

          // ======================================================
          // NORMAL RESPONSE
          // ======================================================

          print('================ SPLITX API RESPONSE ===============');

          print('✅ Status : ${response.statusCode}');

          print('✅ Data   : ${response.data}');

          handler.next(response);
        },

        // --------------------------------------------------------
        // ERROR
        // --------------------------------------------------------
        onError: (DioException error, handler) {
          print('================ SPLITX API ERROR ==================');

          print('❌ Type    : ${error.type}');

          print('❌ Message : ${error.message}');

          print('❌ Status  : ${error.response?.statusCode}');

          print('❌ Data    : ${error.response?.data}');

          print('❌ URL     : ${error.requestOptions.uri}');

          print('🔀 Location: ${error.response?.headers.value('location')}');

          print('📋 Headers: ${error.response?.headers}');

          handler.next(error);
        },
      ),
    );

    return ApiService(dio);
  }
  // ============================================================
  // ONLY RETROFIT HTTP METHOD
  // ============================================================

  @POST('')
  Future<dynamic> post(@Body() Map<String, dynamic> data);
}

// ==================================================================
// API HELPERS
// ==================================================================

extension ApiServiceExtensions on ApiService {
  // ============================================================
  // COMMON CALL
  // ============================================================

  Future<Map<String, dynamic>> call(
      String action, [
        Map<String, dynamic>? data,
      ]) async {
    final payload = <String, dynamic>{'action': action};

    if (data != null) {
      payload.addAll(data);
    }

    final response = await post(payload);

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    throw Exception('Invalid response from server.');
  }

  // ============================================================
  // HEALTH
  // ============================================================

  Future<Map<String, dynamic>> health() {
    return call('health');
  }

  // ============================================================
  // SIGNUP REQUEST
  // ============================================================

  Future<Map<String, dynamic>> signupRequest({required String email}) {
    return call('signup.request', {'email': email});
  }

  // ============================================================
  // SIGNUP
  // ============================================================

  Future<Map<String, dynamic>> signup({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String code,
  }) {
    return call('signup', {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      'code': code,
    });
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) {
    return call('login', {'email': email, 'password': password});
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<Map<String, dynamic>> logout({
    required String userId,
    required String token,
  }) {
    return call('logout', {'userId': userId, 'token': token});
  }

  // ============================================================
  // FORGOT PASSWORD
  // ============================================================

  Future<Map<String, dynamic>> forgotPassword({required String email}) {
    return call('forgotPassword', {'email': email});
  }

  // ============================================================
  // VERIFY OTP
  // ============================================================

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String code,
  }) {
    return call('verifyOtp', {'email': email, 'code': code});
  }

  // ============================================================
  // RESET PASSWORD
  // ============================================================

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String password,
  }) {
    return call('resetPassword', {
      'email': email,
      'code': code,
      'password': password,
    });
  }

  // ============================================================
  // PROFILE
  // ============================================================

  Future<Map<String, dynamic>> getProfile({required String userId}) {
    return call('profile.get', {'userId': userId});
  }

  Future<Map<String, dynamic>> updateProfile({
    required String userId,
    required Map<String, dynamic> data,
  }) {
    return call('profile.update', {'userId': userId, ...data});
  }

  // ============================================================
  // GROUPS
  // ============================================================

  Future<Map<String, dynamic>> getGroups({required String userId}) {
    return call('groups.list', {'userId': userId});
  }

  Future<Map<String, dynamic>> getGroup({
    required String userId,
    required String groupId,
  }) {
    return call('groups.get', {'userId': userId, 'groupId': groupId});
  }

  Future<Map<String, dynamic>> createGroup({
    required String userId,
    required Map<String, dynamic> data,
  }) {
    return call('groups.create', {'userId': userId, ...data});
  }

  Future<Map<String, dynamic>> updateGroup({
    required String userId,
    required String groupId,
    required Map<String, dynamic> data,
  }) {
    return call('groups.update', {
      'userId': userId,
      'groupId': groupId,
      ...data,
    });
  }

  Future<Map<String, dynamic>> joinGroup({
    required String userId,
    required String inviteCode,
  }) {
    return call('groups.join', {'userId': userId, 'inviteCode': inviteCode});
  }

  Future<Map<String, dynamic>> leaveGroup({
    required String userId,
    required String groupId,
  }) {
    return call('groups.leave', {'userId': userId, 'groupId': groupId});
  }

  // ============================================================
  // MEMBERS
  // ============================================================

  Future<Map<String, dynamic>> getMembers({
    required String userId,
    required String groupId,
  }) {
    return call('members.list', {'userId': userId, 'groupId': groupId});
  }

  Future<Map<String, dynamic>> inviteMember({
    required String userId,
    required String groupId,
    required String email,
  }) {
    return call('members.invite', {
      'userId': userId,
      'groupId': groupId,
      'email': email,
    });
  }

  // ============================================================
  // EXPENSES
  // ============================================================

  Future<Map<String, dynamic>> getExpenses({
    required String userId,
    required String groupId,
  }) {
    return call('expenses.list', {'userId': userId, 'groupId': groupId});
  }

  Future<Map<String, dynamic>> createExpense({
    required String userId,
    required Map<String, dynamic> data,
  }) {
    return call('expenses.create', {'userId': userId, ...data});
  }

  Future<Map<String, dynamic>> updateExpense({
    required String userId,
    required String expenseId,
    required Map<String, dynamic> data,
  }) {
    return call('expenses.update', {
      'userId': userId,
      'expenseId': expenseId,
      ...data,
    });
  }

  Future<Map<String, dynamic>> deleteExpense({
    required String userId,
    required String expenseId,
  }) {
    return call('expenses.delete', {'userId': userId, 'expenseId': expenseId});
  }

  // ============================================================
  // SETTLEMENTS
  // ============================================================

  Future<Map<String, dynamic>> getSettlements({
    required String userId,
    required String groupId,
  }) {
    return call('settlements.list', {'userId': userId, 'groupId': groupId});
  }

  Future<Map<String, dynamic>> createSettlement({
    required String userId,
    required Map<String, dynamic> data,
  }) {
    return call('settlements.create', {'userId': userId, ...data});
  }

  // ============================================================
  // NOTES
  // ============================================================

  Future<Map<String, dynamic>> getNotes({
    required String userId,
    required String groupId,
  }) {
    return call('notes.list', {'userId': userId, 'groupId': groupId});
  }

  Future<Map<String, dynamic>> createNote({
    required String userId,
    required Map<String, dynamic> data,
  }) {
    return call('notes.create', {'userId': userId, ...data});
  }

  // ============================================================
  // ACTIVITY
  // ============================================================

  Future<Map<String, dynamic>> getActivity({required String userId}) {
    return call('activity.list', {'userId': userId});
  }

  // ============================================================
  // ANALYTICS
  // ============================================================

  Future<Map<String, dynamic>> getAnalytics({
    required String userId,
    String? period,
  }) {
    return call('analytics.get', {
      'userId': userId,
      if (period != null) 'period': period,
    });
  }

  // ============================================================
  // NOTIFICATIONS
  // ============================================================

  Future<Map<String, dynamic>> getNotifications({required String userId}) {
    return call('notifications.list', {'userId': userId});
  }

  Future<Map<String, dynamic>> readNotification({
    required String userId,
    required String id,
  }) {
    return call('notifications.read', {'userId': userId, 'id': id});
  }

  // ============================================================
  // PREFERENCES
  // ============================================================

  Future<Map<String, dynamic>> getPreferences({required String userId}) {
    return call('preferences.get', {'userId': userId});
  }

  Future<Map<String, dynamic>> setPreference({
    required String userId,
    required String key,
    required bool enabled,
  }) {
    return call('preferences.set', {
      'userId': userId,
      'key': key,
      'enabled': enabled,
    });
  }

  // ============================================================
  // RATING
  // ============================================================

  Future<Map<String, dynamic>> getRating({required String userId}) {
    return call('rating.get', {'userId': userId});
  }

  Future<Map<String, dynamic>> submitRating({
    required String userId,
    required int rating,
    String? review,
  }) {
    return call('rating.submit', {
      'userId': userId,
      'stars': rating,
      'feedback': review ?? '',
    });
  }
}
