import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/contact_model.dart';
import '../models/call_history_model.dart';
import '../models/queued_call_model.dart';
import '../services/auth_service.dart';
import '../services/contact_service.dart';
import '../services/hive_service.dart';
import '../services/call_service.dart';

// ─── Auth Provider ─────────────────────────────────────────────────────────────

class AuthState {
  final bool isLoggedIn;
  final bool isLoading;
  final String? mobileNumber;
  final String? username;
  final String? error;

  const AuthState({
    this.isLoggedIn = false,
    this.isLoading = false,
    this.mobileNumber,
    this.username,
    this.error,
  });

  AuthState copyWith({
    bool? isLoggedIn,
    bool? isLoading,
    String? mobileNumber,
    String? username,
    String? error,
  }) {
    return AuthState(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isLoading: isLoading ?? this.isLoading,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      username: username ?? this.username,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService = AuthService();

  AuthNotifier() : super(const AuthState());

  Future<void> checkAuth() async {
    final loggedIn = await _authService.isLoggedIn();
    final mobile = await _authService.getMobileNumber();
    final username = await _authService.getUsername();
    state = state.copyWith(
      isLoggedIn: loggedIn,
      mobileNumber: mobile,
      username: username,
    );
  }

  Future<bool> login(String mobileNumber) async {
    state = state.copyWith(isLoading: true, error: null);
    final result = await _authService.login(mobileNumber);
    if (result.success) {
      state = state.copyWith(
        isLoggedIn: true,
        isLoading: false,
        mobileNumber: mobileNumber,
      );
      return true;
    }
    state = state.copyWith(isLoading: false, error: result.error);
    return false;
  }

  Future<bool> register(String mobileNumber, String username) async {
    state = state.copyWith(isLoading: true, error: null);
    final result = await _authService.register(mobileNumber, username);
    if (result.success) {
      state = state.copyWith(
        isLoggedIn: true,
        isLoading: false,
        mobileNumber: mobileNumber,
        username: username,
      );
      return true;
    }
    state = state.copyWith(isLoading: false, error: result.error);
    return false;
  }

  Future<void> logout() async {
    await _authService.logout();
    state = const AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(),
);

// ─── Permission Provider ───────────────────────────────────────────────────────

class PermissionState {
  final bool contactsGranted;
  final bool callLogGranted;
  final bool microphoneGranted;
  final bool checked;

  const PermissionState({
    this.contactsGranted = false,
    this.callLogGranted = false,
    this.microphoneGranted = false,
    this.checked = false,
  });

  PermissionState copyWith({
    bool? contactsGranted,
    bool? callLogGranted,
    bool? microphoneGranted,
    bool? checked,
  }) {
    return PermissionState(
      contactsGranted: contactsGranted ?? this.contactsGranted,
      callLogGranted: callLogGranted ?? this.callLogGranted,
      microphoneGranted: microphoneGranted ?? this.microphoneGranted,
      checked: checked ?? this.checked,
    );
  }

  bool get allGranted => contactsGranted && microphoneGranted;
}

class PermissionNotifier extends StateNotifier<PermissionState> {
  PermissionNotifier() : super(const PermissionState());

  void updatePermissions({
    required bool contacts,
    required bool callLog,
    required bool microphone,
  }) {
    state = state.copyWith(
      contactsGranted: contacts,
      callLogGranted: callLog,
      microphoneGranted: microphone,
      checked: true,
    );
  }
}

final permissionProvider =
    StateNotifierProvider<PermissionNotifier, PermissionState>(
  (ref) => PermissionNotifier(),
);

// ─── Contacts Provider ─────────────────────────────────────────────────────────

class ContactsState {
  final List<ContactModel> contacts;
  final List<ContactModel> filtered;
  final bool isLoading;
  final bool isSearching;
  final String? error;
  final String searchQuery;
  final int currentPage;
  final bool hasMore;

  const ContactsState({
    this.contacts = const [],
    this.filtered = const [],
    this.isLoading = false,
    this.isSearching = false,
    this.error,
    this.searchQuery = '',
    this.currentPage = 0,
    this.hasMore = true,
  });

  ContactsState copyWith({
    List<ContactModel>? contacts,
    List<ContactModel>? filtered,
    bool? isLoading,
    bool? isSearching,
    String? error,
    String? searchQuery,
    int? currentPage,
    bool? hasMore,
  }) {
    return ContactsState(
      contacts: contacts ?? this.contacts,
      filtered: filtered ?? this.filtered,
      isLoading: isLoading ?? this.isLoading,
      isSearching: isSearching ?? this.isSearching,
      error: error,
      searchQuery: searchQuery ?? this.searchQuery,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

class ContactsNotifier extends StateNotifier<ContactsState> {
  final ContactService _contactService = ContactService();
  Timer? _debounce;
  List<ContactModel>? _cachedAllContacts;

  ContactsNotifier() : super(const ContactsState());

  Future<void> loadContacts({bool refresh = false}) async {
    if (refresh) {
      _cachedAllContacts = null;
      state = state.copyWith(
        contacts: [],
        filtered: [],
        currentPage: 0,
        hasMore: true,
        isLoading: true,
        error: null,
      );
    } else {
      if (!state.hasMore || state.isLoading) return;
      state = state.copyWith(isLoading: true, error: null);
    }

    try {
      // 1. Get all contacts (from cache or device)
      if (_cachedAllContacts == null) {
        _cachedAllContacts = await _contactService.fetchDeviceContacts();
      }
      
      final allContacts = _cachedAllContacts!;
      final pageSize = 20;
      final start = state.currentPage * pageSize;
      final end = start + pageSize;
      
      // 2. Extract page items from the full list
      final pageItems = allContacts.length > start 
          ? allContacts.sublist(start, allContacts.length > end ? end : allContacts.length)
          : <ContactModel>[];

      final newContacts = refresh ? pageItems : [...state.contacts, ...pageItems];

      state = state.copyWith(
        contacts: newContacts,
        filtered: state.searchQuery.isEmpty ? newContacts : state.filtered,
        isLoading: false,
        currentPage: state.currentPage + 1,
        hasMore: allContacts.length > end,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void search(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (query.isEmpty) {
        state = state.copyWith(filtered: state.contacts, searchQuery: '', isSearching: false);
        return;
      }

      state = state.copyWith(isSearching: true, searchQuery: query);
      final q = query.toLowerCase();
      
      // 1. Ensure we have all contacts loaded in cache
      if (_cachedAllContacts == null) {
        _cachedAllContacts = await _contactService.fetchDeviceContacts();
      }
      
      final allContacts = _cachedAllContacts!;
      
      // 2. Filter the cached list in background
      final filtered = await compute(_filterContacts, {
        'contacts': allContacts,
        'query': q,
      });

      state = state.copyWith(filtered: filtered, isSearching: false);
    });
  }

  void clearSearch() {
    _debounce?.cancel();
    state = state.copyWith(filtered: state.contacts, searchQuery: '');
  }

  Future<bool> addContact({required String name, required String phone}) async {
    final success = await _contactService.addContactToDevice(
      name: name,
      phone: phone,
    );
    if (success) {
      await loadContacts(refresh: true);
    }
    return success;
  }
}

/// Top-level function for background contact filtration
List<ContactModel> _filterContacts(Map<String, dynamic> params) {
  final List<ContactModel> contacts = params['contacts'];
  final String query = params['query'];
  
  return contacts.where((c) {
    return c.displayName.toLowerCase().contains(query) ||
        c.phoneNumber.toLowerCase().contains(query);
  }).toList();
}

final contactsProvider =
    StateNotifierProvider<ContactsNotifier, ContactsState>(
  (ref) => ContactsNotifier(),
);

// ─── Call History Provider ─────────────────────────────────────────────────────

class CallHistoryState {
  final List<CallHistoryModel> records;
  final bool isLoading;
  final int currentPage;
  final bool hasMore;

  const CallHistoryState({
    this.records = const [],
    this.isLoading = false,
    this.currentPage = 0,
    this.hasMore = true,
  });

  CallHistoryState copyWith({
    List<CallHistoryModel>? records,
    bool? isLoading,
    int? currentPage,
    bool? hasMore,
  }) {
    return CallHistoryState(
      records: records ?? this.records,
      isLoading: isLoading ?? this.isLoading,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

class CallHistoryNotifier extends StateNotifier<CallHistoryState> {
  final HiveService _hive = HiveService();

  CallHistoryNotifier() : super(const CallHistoryState());

  Future<void> load({bool refresh = false}) async {
    if (refresh) {
      state = state.copyWith(
        records: [],
        currentPage: 0,
        hasMore: true,
        isLoading: true,
      );
    } else {
      if (!state.hasMore || state.isLoading) return;
      state = state.copyWith(isLoading: true);
    }

    final allRecords = await _hive.getAllCallHistoryAsync();
    final pageSize = 20;
    final start = state.currentPage * pageSize;
    final end = start + pageSize;

    final pageItems = allRecords.length > start
        ? allRecords.sublist(start, allRecords.length > end ? end : allRecords.length)
        : <CallHistoryModel>[];

    final newRecords = refresh ? pageItems : [...state.records, ...pageItems];

    state = state.copyWith(
      records: newRecords,
      isLoading: false,
      currentPage: state.currentPage + 1,
      hasMore: allRecords.length > end,
    );
  }

  Future<void> saveRecord(CallHistoryModel record) async {
    await _hive.saveCallHistory(record);
    load(refresh: true);
  }

  Future<void> updateNotes(String id, String notes) async {
    await _hive.updateCallNotes(id, notes);
    load(refresh: true);
  }

  Future<void> deleteRecord(String id) async {
    await _hive.deleteCallHistory(id);
    load(refresh: true);
  }
}

final callHistoryProvider =
    StateNotifierProvider<CallHistoryNotifier, CallHistoryState>(
  (ref) => CallHistoryNotifier(),
);

// ─── Call Status Enum ──────────────────────────────────────────────────────────

enum CallStatus { idle, ringing, connected, ended }

// ─── Call State Provider ───────────────────────────────────────────────────────

class CallStateModel {
  final bool isCalling;
  final CallStatus callStatus;
  final String? activeCallSid;
  final String? lastDialedNumber;
  final String? lastDialedContactName;
  final Map<String, dynamic>? lastCallEvent;
  final bool showNotesDialog;
  final String? error;

  const CallStateModel({
    this.isCalling = false,
    this.callStatus = CallStatus.idle,
    this.activeCallSid,
    this.lastDialedNumber,
    this.lastDialedContactName,
    this.lastCallEvent,
    this.showNotesDialog = false,
    this.error,
  });

  CallStateModel copyWith({
    bool? isCalling,
    CallStatus? callStatus,
    String? activeCallSid,
    String? lastDialedNumber,
    String? lastDialedContactName,
    Map<String, dynamic>? lastCallEvent,
    bool? showNotesDialog,
    String? error,
  }) {
    return CallStateModel(
      isCalling: isCalling ?? this.isCalling,
      callStatus: callStatus ?? this.callStatus,
      activeCallSid: activeCallSid ?? this.activeCallSid,
      lastDialedNumber: lastDialedNumber ?? this.lastDialedNumber,
      lastDialedContactName:
          lastDialedContactName ?? this.lastDialedContactName,
      lastCallEvent: lastCallEvent ?? this.lastCallEvent,
      showNotesDialog: showNotesDialog ?? this.showNotesDialog,
      error: error,
    );
  }
}

class CallStateNotifier extends StateNotifier<CallStateModel> {
  final CallService _callService = CallService();

  CallStateNotifier() : super(const CallStateModel());

  Future<bool> initiateCall({
    required String clientNumber,
    String? contactName,
  }) async {
    state = state.copyWith(
      isCalling: true,
      callStatus: CallStatus.ringing,
      lastDialedNumber: clientNumber,
      lastDialedContactName: contactName,
      error: null,
      showNotesDialog: false,
    );

    final result = await _callService.startCall(
      clientNumber: clientNumber,
    );

    if (result.success) {
      state = state.copyWith(
        activeCallSid: result.data?['callSid'],
      );
    } else {
      state = state.copyWith(
        isCalling: false,
        callStatus: CallStatus.idle,
        error: result.error,
      );
    }

    return result.success;
  }

  void onWebSocketEvent(Map<String, dynamic> event) {
    final status = event['status'];

    if (status == 'ringing') {
      state = state.copyWith(
        callStatus: CallStatus.ringing,
        isCalling: true,
      );
    } else if (status == 'in-progress') {
      state = state.copyWith(
        callStatus: CallStatus.connected,
        isCalling: true,
      );
    } else if (status == 'completed' ||
        status == 'failed' ||
        status == 'busy' ||
        status == 'no-answer') {
      state = state.copyWith(
        callStatus: CallStatus.ended,
        isCalling: false,
        lastCallEvent: event,
        showNotesDialog: true,
      );
    }
  }

  void onCallCompleted(Map<String, dynamic> event) {
    state = state.copyWith(
      callStatus: CallStatus.ended,
      lastCallEvent: event,
      showNotesDialog: true,
      isCalling: false,
    );
  }

  void dismissNotesDialog() {
    state = state.copyWith(
      showNotesDialog: false,
      callStatus: CallStatus.idle,
      activeCallSid: null,
    );
  }

  void resetCall() {
    state = const CallStateModel();
  }
}

final callStateProvider =
    StateNotifierProvider<CallStateNotifier, CallStateModel>(
  (ref) => CallStateNotifier(),
);

// ─── Notes Provider ────────────────────────────────────────────────────────────

class NotesState {
  final String notes;
  final bool saving;

  const NotesState({this.notes = '', this.saving = false});

  NotesState copyWith({String? notes, bool? saving}) {
    return NotesState(
      notes: notes ?? this.notes,
      saving: saving ?? this.saving,
    );
  }
}

class NotesNotifier extends StateNotifier<NotesState> {
  NotesNotifier() : super(const NotesState());

  void updateNotes(String text) {
    state = state.copyWith(notes: text);
  }

  void reset() {
    state = const NotesState();
  }
}

final notesProvider = StateNotifierProvider<NotesNotifier, NotesState>(
  (ref) => NotesNotifier(),
);

// ─── Queue Provider ────────────────────────────────────────────────────────────

final queueProvider = StateProvider<List<QueuedCallModel>>((ref) {
  return HiveService().getPendingCalls();
});

// ─── WebSocket Provider ────────────────────────────────────────────────────────

final websocketProvider = StateProvider<bool>((ref) => false);