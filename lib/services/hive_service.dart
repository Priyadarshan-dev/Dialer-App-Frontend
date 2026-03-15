import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/call_history_model.dart';
import '../models/queued_call_model.dart';
import '../core/app_constants.dart';

class HiveService {
  static final HiveService _instance = HiveService._internal();
  factory HiveService() => _instance;
  HiveService._internal();

  static Future<void> initialize() async {
    await Hive.initFlutter();

    // Register adapters (manual — no code generation)
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(CallHistoryModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(QueuedCallModelAdapter());
    }

    // Open boxes
    await Hive.openBox<CallHistoryModel>(AppConstants.callHistoryBox);
    await Hive.openBox<QueuedCallModel>(AppConstants.queuedCallsBox);
  }

  Box<CallHistoryModel> get callHistoryBox =>
      Hive.box<CallHistoryModel>(AppConstants.callHistoryBox);

  Box<QueuedCallModel> get queuedCallsBox =>
      Hive.box<QueuedCallModel>(AppConstants.queuedCallsBox);

  // ── Call History ─────────────────────────────────────────────────────────────

  Future<void> saveCallHistory(CallHistoryModel record) async {
    await callHistoryBox.put(record.id, record);
  }

  Future<void> updateCallNotes(String id, String notes) async {
    final record = callHistoryBox.get(id);
    if (record != null) {
      record.notes = notes;
      await callHistoryBox.put(id, record);
    }
  }

  List<CallHistoryModel> getAllCallHistory() {
    final records = callHistoryBox.values.toList();
    records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return records;
  }

  Future<List<CallHistoryModel>> getAllCallHistoryAsync() async {
    final records = callHistoryBox.values.toList();
    return await compute(_sortHistoryRecords, records);
  }

  Future<void> deleteCallHistory(String id) async {
    await callHistoryBox.delete(id);
  }

  // ── Queued Calls ──────────────────────────────────────────────────────────────

  Future<void> enqueueCall(QueuedCallModel call) async {
    await queuedCallsBox.put(call.id, call);
  }

  Future<void> removeQueuedCall(String id) async {
    await queuedCallsBox.delete(id);
  }

  List<QueuedCallModel> getPendingCalls() {
    return queuedCallsBox.values
        .where((c) => c.status == 'pending' || c.status == 'retrying')
        .toList();
  }

  Future<void> incrementRetry(String id) async {
    final call = queuedCallsBox.get(id);
    if (call != null) {
      final updated = call.copyWith(
        retryCount: call.retryCount + 1,
        status: 'retrying',
      );
      await queuedCallsBox.put(id, updated);
    }
  }

  Future<void> markQueuedCallFailed(String id) async {
    final call = queuedCallsBox.get(id);
    if (call != null) {
      final updated = call.copyWith(status: 'failed');
      await queuedCallsBox.put(id, updated);
    }
  }
}

/// Top-level function for background sorting
List<CallHistoryModel> _sortHistoryRecords(List<CallHistoryModel> records) {
  final sorted = List<CallHistoryModel>.from(records);
  sorted.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return sorted;
}
