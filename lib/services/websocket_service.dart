import 'dart:async';
import 'dart:convert';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../core/app_constants.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  WebSocketService._internal();

  StompClient? _client;
  final _callEventController =
      StreamController<Map<String, dynamic>>.broadcast();
  bool _isConnected = false;

  Stream<Map<String, dynamic>> get callEventStream =>
      _callEventController.stream;
  bool get isConnected => _isConnected;

  void connect() {
    if (_isConnected) return;

    _client = StompClient(
      config: StompConfig.sockJS(
        url: '${AppConstants.wsBaseUrl}/ws/call-events', // ← ngrok URL
        onConnect: _onConnect,
        onDisconnect: _onDisconnect,
        onWebSocketError: (dynamic error) {
          _isConnected = false;
          Future.delayed(const Duration(seconds: 5), connect);
        },
        onStompError: (StompFrame frame) {
          _isConnected = false;
        },
        reconnectDelay: const Duration(seconds: 5),
      ),
    );

    _client!.activate();
  }

  void _onConnect(StompFrame frame) {
    _isConnected = true;
    // Subscribe to call events topic
    _client!.subscribe(
      destination: '/topic/call-events',
      callback: (StompFrame event) {
        try {
          final body = event.body;
          if (body != null && body.isNotEmpty) {
            final data = jsonDecode(body) as Map<String, dynamic>;
            _callEventController.add(data);
          }
        } catch (_) {}
      },
    );
  }

  void _onDisconnect(StompFrame frame) {
    _isConnected = false;
  }

  void disconnect() {
    _client?.deactivate();
    _isConnected = false;
  }

  void dispose() {
    disconnect();
    _callEventController.close();
  }
}
