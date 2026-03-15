import 'dart:async';
import 'package:dialer_ios_app/services/twilio_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import 'core/app_theme.dart';
import 'services/hive_service.dart';
import 'services/websocket_service.dart';
import 'services/call_service.dart';
import 'models/call_history_model.dart';
import 'providers/providers.dart';
import 'ui/home_screen.dart';
import 'features/auth/ui/login_screen.dart';
import 'ui/permission_screen.dart';
import 'features/notes/ui/notes_dialog.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveService.initialize();
  runApp(const ProviderScope(child: DialerApp()));
  Firebase.initializeApp();
}

class DialerApp extends ConsumerWidget {
  const DialerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'CRM Dialer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: const AppStartup(),
    );
  }
}

class AppStartup extends ConsumerStatefulWidget {
  const AppStartup({super.key});

  @override
  ConsumerState<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends ConsumerState<AppStartup>
    with WidgetsBindingObserver {
  bool _initialized = false;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wsSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkCallFallback();
    }
  }

  Future<void> _init() async {
    await ref.read(authProvider.notifier).checkAuth();

    final statuses = await Future.wait([
      Permission.contacts.status,
      Permission.microphone.status,
    ]);

    ref.read(permissionProvider.notifier).updatePermissions(
          contacts: statuses[0].isGranted,
          callLog: true,
          microphone: statuses[1].isGranted,
        );

    // Show UI immediately
    if (mounted) {
      setState(() => _initialized = true);
    }

    // Run these AFTER UI is shown
    Future.delayed(const Duration(milliseconds: 300), () {
      _connectWebSocket();
    });

    Future.delayed(const Duration(seconds: 3), () {
      final authState = ref.read(authProvider);
      if (authState.isLoggedIn && authState.mobileNumber != null) {
        TwilioVoiceService().initialize(authState.mobileNumber!);
      }
    });
  }

  void _connectWebSocket() {
    final ws = WebSocketService();
    ws.connect();

    _wsSub = ws.callEventStream.listen((event) {
      final status = event['status'] ?? event['type'] ?? '';

      ref.read(callStateProvider.notifier).onWebSocketEvent(event);

      if (status == 'completed' ||
          status == 'failed' ||
          status == 'busy' ||
          status == 'no-answer' ||
          status == 'call-completed') {
        _handleCallCompleted(event);
      }
    });

    ref.read(websocketProvider.notifier).state = true;
  }

  void _handleCallCompleted(Map<String, dynamic> event) {
    ref.read(callStateProvider.notifier).onCallCompleted(event);

    final record = _buildHistoryRecord(event);
    ref.read(callHistoryProvider.notifier).saveRecord(record);

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => NotesDialog(callEvent: event),
      );
    }
  }

  Future<void> _checkCallFallback() async {
    final callState = ref.read(callStateProvider);
    if (callState.lastDialedNumber == null) return;
    if (callState.showNotesDialog) return;

    final latestEvent = await CallService().getLatestCall();
    if (latestEvent != null && mounted) {
      _handleCallCompleted(latestEvent);
    }
  }

  CallHistoryModel _buildHistoryRecord(Map<String, dynamic> event) {
    final callState = ref.read(callStateProvider);
    return CallHistoryModel(
      id: event['callSid']?.toString() ?? _uuid.v4(),
      callSid: event['callSid']?.toString(),
      phoneNumber:
          event['phoneNumber']?.toString() ?? callState.lastDialedNumber ?? '',
      contactName: callState.lastDialedContactName,
      duration: (event['duration'] as num?)?.toInt() ?? 0,
      status: event['status']?.toString() ?? 'completed',
      timestamp: DateTime.now(),
      callStartTime: event['callStartTime']?.toString(),
      callEndTime: event['callEndTime']?.toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F1923),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF1A73E8)),
              SizedBox(height: 16),
              Text(
                'Loading CRM Dialer...',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    final authState = ref.watch(authProvider);
    final permState = ref.watch(permissionProvider);

    if (!authState.isLoggedIn) return const LoginScreen();
    if (!permState.allGranted) return const PermissionScreen();
    return const HomeScreen();
  }
}
