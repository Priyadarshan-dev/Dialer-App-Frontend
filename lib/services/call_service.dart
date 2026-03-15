import 'dart:convert';
import 'dart:async';
import 'package:uuid/uuid.dart';
import 'api_service.dart';
import 'hive_service.dart';
import '../models/queued_call_model.dart';
import '../core/app_constants.dart';

class CallServiceResult {
  final bool success;
  final String? error;
  final Map<String, dynamic>? data;

  CallServiceResult({required this.success, this.error, this.data});
}

class CallService {
  static final CallService _instance = CallService._internal();
  factory CallService() => _instance;
  CallService._internal();

  final _api = ApiService();
  final _hive = HiveService();
  final _uuid = const Uuid();

  Timer? _retryTimer;

  Future<CallServiceResult> startCall({
    required String clientNumber,
  }) async {
    try {
      final response = await _api.post('/call/start', {
        'clientNumber': clientNumber,
      });

      if (response.statusCode == 200) {
        return CallServiceResult(
          success: true,
          data: jsonDecode(response.body) as Map<String, dynamic>,
        );
      }

      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');

      final err = jsonDecode(response.body)['error'] ?? 'Call failed';
      return CallServiceResult(success: false, error: err.toString());
    } catch (e) {
      await _enqueueOfflineCall(clientNumber: clientNumber);
      return CallServiceResult(
        success: false,
        error: 'No network. Call queued for retry.',
      );
    }
  }

  Future<Map<String, dynamic>?> getLatestCall() async {
    try {
      final response = await _api.get('/call/latest');
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _enqueueOfflineCall({
    required String clientNumber,
  }) async {
    final queued = QueuedCallModel(
      id: _uuid.v4(),
      clientNumber: clientNumber,
      createdAt: DateTime.now(),
    );
    await _hive.enqueueCall(queued);
  }

  void startRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(
      Duration(seconds: AppConstants.retryIntervalSeconds),
      (_) => _processQueue(),
    );
  }

  void stopRetryTimer() {
    _retryTimer?.cancel();
  }

  Future<void> _processQueue() async {
    final pending = _hive.getPendingCalls();
    for (final call in pending) {
      if (call.retryCount >= AppConstants.maxRetryAttempts) {
        await _hive.markQueuedCallFailed(call.id);
        continue;
      }

      try {
        final response = await _api.post('/call/start', {
          'clientNumber': call.clientNumber,
        });

        if (response.statusCode == 200) {
          await _hive.removeQueuedCall(call.id);
        } else {
          await _hive.incrementRetry(call.id);
        }
      } catch (_) {
        await _hive.incrementRetry(call.id);
      }
    }
  }
}