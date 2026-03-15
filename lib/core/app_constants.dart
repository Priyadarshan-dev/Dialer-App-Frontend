class AppConstants {
  // Backend base URL - local IP for API calls
  static const String baseUrl = 'http://172.20.79.184:8080';

  // WebSocket via ngrok — must use ngrok for webhook events to reach Flutter
  static const String wsBaseUrl = 'https://nonblamably-intergular-risa.ngrok-free.dev';

  // Storage keys
  static const String accessTokenKey = 'access_token';
  static const String refreshTokenKey = 'refresh_token';
  static const String userIdKey = 'user_id';
  static const String mobileNumberKey = 'mobile_number';
  static const String usernameKey = 'username';

  // Hive box names
  static const String callHistoryBox = 'call_history_box';
  static const String queuedCallsBox = 'queued_calls_box';
  static const String contactsBox = 'contacts_box';

  // Offline queue
  static const int maxRetryAttempts = 5;
  static const int retryIntervalSeconds = 30;
}