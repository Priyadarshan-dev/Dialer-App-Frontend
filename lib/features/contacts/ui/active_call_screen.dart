import 'dart:async';
import 'dart:ui';
import 'package:dialer_ios_app/services/twilio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/providers.dart';
import '../../../core/app_theme.dart';

class ActiveCallScreen extends ConsumerStatefulWidget {
  const ActiveCallScreen({super.key});

  @override
  ConsumerState<ActiveCallScreen> createState() => _ActiveCallScreenState();
}

class _ActiveCallScreenState extends ConsumerState<ActiveCallScreen>
    with TickerProviderStateMixin {
  Timer? _timer;
  int _seconds = 0;
  bool _isMuted = false;
  bool _isSpeaker = false;

  late AnimationController _pulseController;
  late AnimationController _floatController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _floatAnimation;

  final _twilioVoice = TwilioVoiceService();

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOutQuart),
    );

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: 0.0, end: 15.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    _twilioVoice.registerCallListeners(
      onRinging: () {
        ref
            .read(callStateProvider.notifier)
            .onWebSocketEvent({'status': 'ringing'});
      },
      onConnected: () {
        ref
            .read(callStateProvider.notifier)
            .onWebSocketEvent({'status': 'in-progress'});
        _startTimer();
      },
      onDisconnected: () {
        ref
            .read(callStateProvider.notifier)
            .onWebSocketEvent({'status': 'completed'});
        _stopTimer();
      },
      onError: (error) {
        debugPrint('Call error: $error');
        _stopTimer();
      },
    );

    ref.listenManual(callStateProvider, (previous, next) {
      if (next.callStatus == CallStatus.ended ||
          next.callStatus == CallStatus.idle) {
        _stopTimer();
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final callState = ref.read(callStateProvider);
      if (callState.lastDialedNumber != null) {
        _twilioVoice.makeCall(callState.lastDialedNumber!);
      }
    });

    // Check initial mute/speaker states from service
    _isMuted = _twilioVoice.isMuted;
    _isSpeaker = _twilioVoice.isSpeaker;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  void _stopTimer() {
    _timer?.cancel();
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final callState = ref.watch(callStateProvider);
    final isConnected = callState.callStatus == CallStatus.connected;
    final isRinging = callState.callStatus == CallStatus.ringing;

    final contactName = callState.lastDialedContactName ?? 'Unknown';
    final phoneNumber = callState.lastDialedNumber ?? '';

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: Stack(
        children: [
          // ─── Dynamic Background ───
          _buildAnimatedBackground(),

          // ─── Main UI ───
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),
                  _buildStatusIndicator(isRinging, isConnected),
                  const Spacer(flex: 2),

                  // ─── Contact Info Avatar & Card ───
                  AnimatedBuilder(
                    animation: _floatAnimation,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, -_floatAnimation.value),
                        child: child,
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildAvatar(isRinging, isConnected, contactName),
                        const SizedBox(height: 40),
                        _buildContactInfo(contactName, phoneNumber),
                        const SizedBox(height: 24),
                        if (isConnected) _buildTimer(),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // ─── Action Buttons ───
                  if (isConnected) ...[
                    _buildActionButtons(),
                    const SizedBox(height: 48),
                  ],

                  // ─── End Call Button ───
                  _buildEndCallButton(),

                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        Positioned(
          top: -100,
          right: -50,
          child: _BlurredCircle(
            color: AppColors.primary.withOpacity(0.2),
            size: 300,
          ),
        ),
        Positioned(
          bottom: -50,
          left: -100,
          child: _BlurredCircle(
            color: AppColors.callGreen.withOpacity(0.15),
            size: 400,
          ),
        ),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(color: Colors.transparent),
        ),
      ],
    );
  }

  Widget _buildStatusIndicator(bool isRinging, bool isConnected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isRinging)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
          if (isConnected)
            const Icon(Icons.check_circle, color: AppColors.callGreen, size: 16),
          const SizedBox(width: 10),
          Text(
            isRinging
                ? 'RINGING'
                : isConnected
                    ? 'CONNECTED'
                    : 'CONNECTING',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(bool isRinging, bool isConnected, String name) {
    final initials = name.isNotEmpty
        ? name
            .trim()
            .split(' ')
            .map((p) => p.isNotEmpty ? p[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    return Stack(
      alignment: Alignment.center,
      children: [
        if (isRinging)
          ...List.generate(3, (index) {
            return AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                final delay = index * 0.3;
                final value = (_pulseAnimation.value + delay) % 1.0;
                return Container(
                  width: 120 + (100 * value),
                  height: 120 + (100 * value),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withOpacity(1.0 - value),
                      width: 2,
                    ),
                  ),
                );
              },
            );
          }),
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                isConnected ? AppColors.callGreen : AppColors.primary,
                isConnected
                    ? AppColors.callGreen.withOpacity(0.7)
                    : AppColors.primary.withOpacity(0.7),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: (isConnected ? AppColors.callGreen : AppColors.primary)
                    .withOpacity(0.4),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Center(
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 52,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContactInfo(String name, String number) {
    return Column(
      children: [
        Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          number,
          style: TextStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: 18,
            fontWeight: FontWeight.w400,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildTimer() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Text(
            _formatDuration(_seconds),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
              letterSpacing: 4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _GlassActionButton(
            icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            label: 'MUTE',
            isActive: _isMuted,
            onTap: () async {
              await _twilioVoice.toggleMute();
              setState(() => _isMuted = _twilioVoice.isMuted);
            },
          ),
          _GlassActionButton(
            icon: _isSpeaker ? Icons.volume_up_rounded : Icons.volume_down_rounded,
            label: 'SPEAKER',
            isActive: _isSpeaker,
            onTap: () async {
              setState(() => _isSpeaker = !_isSpeaker);
              await _twilioVoice.toggleSpeaker(_isSpeaker);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEndCallButton() {
    return GestureDetector(
      onTap: () async {
        await _twilioVoice.hangUp();
        ref.read(callStateProvider.notifier).resetCall();
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      },
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.callRed,
          boxShadow: [
            BoxShadow(
              color: AppColors.callRed.withOpacity(0.4),
              blurRadius: 25,
              spreadRadius: 2,
            ),
          ],
        ),
        child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 40),
      ),
    );
  }
}

class _BlurredCircle extends StatelessWidget {
  final Color color;
  final double size;

  const _BlurredCircle({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}

class _GlassActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _GlassActionButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.white.withOpacity(0.9)
                      : Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isActive
                        ? Colors.white
                        : Colors.white.withOpacity(0.2),
                  ),
                ),
                child: Icon(
                  icon,
                  color: isActive ? AppColors.bgDark : Colors.white,
                  size: 32,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}