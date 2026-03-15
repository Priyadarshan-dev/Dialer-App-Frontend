import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:twilio_voice/twilio_voice.dart';
import '../core/app_constants.dart';

class TwilioVoiceService {
  static final TwilioVoiceService _instance = TwilioVoiceService._internal();
  factory TwilioVoiceService() => _instance;
  TwilioVoiceService._internal();

  final _tv = TwilioVoice.instance;
  bool _isInitialized = false;
  bool _isMuted = false;
  bool _isSpeaker = false;
  String? _identity;

  void setIdentity(String identity) {
    _identity = identity;
  }

  Future<void> initialize(String identity) async {
    _identity = identity;
    if (_isInitialized) return;
    try {
      final token = await _fetchToken(identity);
      if (token == null) return;

      final fcmToken = await FirebaseMessaging.instance.getToken();
      debugPrint('FCM Token: $fcmToken');

      await _tv.setTokens(
        accessToken: token,
        deviceToken: fcmToken ?? '',
      );

      // Request phone numbers permission first
      await _tv.requestReadPhoneNumbersPermission();
      debugPrint('Phone numbers permission requested');

      // Then register phone account
      await _tv.registerPhoneAccount();
      debugPrint('Phone account registered');

      // Request call phone permission
      await _tv.requestCallPhonePermission();
      debugPrint('Call phone permission requested');

      _isInitialized = true;
      debugPrint('TwilioVoiceService initialized for: $identity');
    } catch (e) {
      debugPrint('TwilioVoiceService init error: $e');
    }
  }

  Future<String?> _fetchToken(String identity) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConstants.baseUrl}/call/token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identity': identity}),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Token fetched for: $identity');
        return data['token'] as String?;
      }
      debugPrint('Token fetch failed: ${response.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Token fetch error: $e');
      return null;
    }
  }

  Future<bool> makeCall(String toNumber) async {
    try {
      if (_identity != null) {
        final token = await _fetchToken(_identity!);
        final fcmToken = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          await _tv.setTokens(
            accessToken: token,
            deviceToken: fcmToken ?? '',
          );
          debugPrint('Token refreshed for: $_identity');
        } else {
          debugPrint('Token refresh failed — aborting call');
          return false;
        }
      } else {
        debugPrint('No identity set — aborting call');
        return false;
      }

      String formatted = toNumber.startsWith('+') ? toNumber : '+91$toNumber';
      debugPrint('Making VoIP call to: $formatted');

      final result = await _tv.call.place(
        to: formatted,
        from: 'flutter_agent',
      );

      debugPrint('Call result: $result');
      return result ?? false;
    } catch (e) {
      debugPrint('makeCall error: $e');
      return false;
    }
  }

  Future<void> hangUp() async {
    try {
      await _tv.call.hangUp();
      debugPrint('Call hung up');
    } catch (e) {
      debugPrint('hangUp error: $e');
    }
  }

  Future<void> toggleMute() async {
    try {
      _isMuted = !_isMuted;
      await _tv.call.toggleMute(_isMuted);
      debugPrint('Mute toggled: $_isMuted');
    } catch (e) {
      debugPrint('toggleMute error: $e');
    }
  }

  Future<void> toggleSpeaker(bool enabled) async {
    try {
      _isSpeaker = enabled;
      await _tv.call.toggleSpeaker(enabled);
      debugPrint('Speaker toggled: $enabled');
    } catch (e) {
      debugPrint('toggleSpeaker error: $e');
    }
  }

  void registerCallListeners({
    required Function() onRinging,
    required Function() onConnected,
    required Function() onDisconnected,
    required Function(String) onError,
  }) {
    _tv.callEventsListener.listen((event) {
      debugPrint('Twilio call event: $event');
      switch (event) {
        case CallEvent.ringing:
          onRinging();
          break;
        case CallEvent.connected:
          onConnected();
          break;
        case CallEvent.callEnded:
        case CallEvent.declined:
        case CallEvent.missedCall:
          onDisconnected();
          break;
        case CallEvent.log:
          break;
        default:
          break;
      }
    });
  }

  bool get isInitialized => _isInitialized;
  bool get isMuted => _isMuted;
  bool get isSpeaker => _isSpeaker;
}
