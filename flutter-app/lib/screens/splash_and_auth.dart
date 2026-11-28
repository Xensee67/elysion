import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/audio_controller.dart';
import '../services/native_bridge.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import '../widgets/shader_canvas.dart';

class ElysionSplash extends StatefulWidget {
  final VoidCallback onDone;
  const ElysionSplash({super.key, required this.onDone});

  @override
  State<ElysionSplash> createState() => _ElysionSplashState();
}

class _ElysionSplashState extends State<ElysionSplash> with TickerProviderStateMixin {
  late final AnimationController _entry;
  late final AnimationController _ripple;
  StreamSubscription<List<double>>? _tiltSub;
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  Offset? _tapOffset;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(vsync: this, duration: const Duration(milliseconds: 1450))..forward();
    _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _tiltSub = NativeBridge.tiltStream.listen((xy) {
      if (!mounted) return;
      setState(() {
        _tiltX = (_tiltX * 0.8 + xy[0] * 0.2).clamp(-1.0, 1.0);
        _tiltY = (_tiltY * 0.8 + xy[1] * 0.2).clamp(-1.0, 1.0);
      });
    });
    Future.delayed(const Duration(milliseconds: 1850), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _tiltSub?.cancel();
    _entry.dispose();
    _ripple.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails d) {
    setState(() => _tapOffset = d.localPosition);
    _ripple.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      child: Scaffold(
        backgroundColor: kBgDark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Live Coral Glass Silk shader blooming from obsidian
            AnimatedBuilder(
              animation: _entry,
              builder: (_, __) {
                final bgOp = Curves.easeOut.transform((_entry.value * 1.4).clamp(0.0, 1.0));
                return Opacity(
                  opacity: bgOp * 0.82,
                  child: const NativeShaderPlayerBg(
                    mode: 'silk',
                    colors4: [
                      Color(0xFFD94A38),
                      Color(0xFF9C2242),
                      Color(0xFF1A0B12),
                      Color(0xFFF97316),
                    ],
                    playing: true,
                  ),
                );
              },
            ),
            // Dark vignette so center coral glass pops dramatically
            Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.95,
                  colors: [
                    Colors.transparent,
                    cAlpha(kBgDark, 0.72),
                    kBgDark,
                  ],
                  stops: const [0.15, 0.72, 1.0],
                ),
              ),
            ),
            // Interactive tap light ripple
            if (_tapOffset != null)
              AnimatedBuilder(
                animation: _ripple,
                builder: (_, __) {
                  final t = Curves.easeOutCubic.transform(_ripple.value);
                  return CustomPaint(
                    painter: _TapRipplePainter(_tapOffset!, t),
                    size: Size.infinite,
                  );
                },
              ),
            // Animated Coral Glass Twin Stars + Cinzel ELYSION wordmark with live gyroscope parallax
            Center(
              child: AnimatedBuilder(
                animation: _entry,
                builder: (_, __) {
                  final starT = Curves.easeOutBack.transform((_entry.value * 1.35).clamp(0.0, 1.0));
                  final textT = Curves.easeOutCubic.transform(((_entry.value - 0.35) / 0.65).clamp(0.0, 1.0));
                  final px = _tiltX * 14.0;
                  final py = _tiltY * 10.0;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(px, py),
                        child: Transform.scale(
                          scale: 0.65 + 0.35 * starT,
                          child: Opacity(
                            opacity: starT.clamp(0.0, 1.0),
                            child: Container(
                              width: 118,
                              height: 118,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(32),
                                color: cAlpha(const Color(0xFF1A0E14), 0.72),
                                border: Border.all(color: cAlpha(const Color(0xFFFB7185), 0.45), width: 1.4),
                                boxShadow: [
                                  BoxShadow(
                                    color: cAlpha(const Color(0xFFF97316), 0.28),
                                    blurRadius: 36,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: ElysionTwinStars(
                                  size: 68,
                                  primaryColor: const Color(0xFFFFD6CE),
                                  secondaryColor: const Color(0xFFFB5A68),
                                  glow: 0.65,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Opacity(
                        opacity: textT,
                        child: Transform.translate(
                          offset: Offset(px * 0.4, (1.0 - textT) * 14.0 + py * 0.3),
                          child: Text(
                            'ELYSION',
                            style: GoogleFonts.cinzel(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 8.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TapRipplePainter extends CustomPainter {
  final Offset center;
  final double t;
  _TapRipplePainter(this.center, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final op = (1.0 - t).clamp(0.0, 1.0) * 0.45;
    final p = Paint()
      ..color = cAlpha(const Color(0xFFFB7185), op)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * (1.0 - t * 0.6);
    canvas.drawCircle(center, 16 + t * 140, p);
  }

  @override
  bool shouldRepaint(covariant _TapRipplePainter old) => old.t != t || old.center != center;
}

class ProfileSelectScreen extends StatefulWidget {
  final ElysionController ctrl;
  const ProfileSelectScreen({super.key, required this.ctrl});

  @override
  State<ProfileSelectScreen> createState() => _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends State<ProfileSelectScreen> {
  String? _selectedUser;
  String _enteredPin = '';
  bool _pinError = false;

  void _onDigit(String d) {
    widget.ctrl.haptic();
    if (_enteredPin.length >= 4) return;
    setState(() {
      _pinError = false;
      _enteredPin += d;
    });
    if (_enteredPin.length == 4) {
      if (_enteredPin == widget.ctrl.pinCode) {
        widget.ctrl.completeLogin(_selectedUser!);
      } else {
        widget.ctrl.haptic(heavy: true);
        setState(() => _pinError = true);
        Future.delayed(const Duration(milliseconds: 520), () {
          if (mounted) setState(() { _enteredPin = ''; _pinError = false; });
        });
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    widget.ctrl.haptic();
    setState(() {
      _pinError = false;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.ctrl.palette;
    final roma = widget.ctrl.profiles['he'];
    final masha = widget.ctrl.profiles['she'];

    return Scaffold(
      backgroundColor: kBgDark,
      body: AmbientBackdrop(
        c1: p.c1,
        c2: p.c2,
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            switchInCurve: Curves.easeOutCubic,
            child: _selectedUser == null
                ? _buildProfileChooser(roma?.avatarUrl, masha?.avatarUrl, p)
                : _buildPinPad(p),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileChooser(String? romaAvatar, String? mashaAvatar, ElysionPalette p) {
    return Center(
      key: const ValueKey('choose'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElysionTwinStars(size: 52, primaryColor: Colors.white, secondaryColor: p.c2),
            const SizedBox(height: 16),
            Text(
              'ELYSION',
              style: GoogleFonts.cinzel(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: 7),
            ),
            const SizedBox(height: 10),
            const Text('Выбери профиль для входа', style: TextStyle(color: Colors.white60, fontSize: 14)),
            const SizedBox(height: 36),
            Row(
              children: [
                Expanded(child: _profileTile('he', 'Рома', 'Р', romaAvatar, p)),
                const SizedBox(width: 16),
                Expanded(child: _profileTile('she', 'Маша', 'М', mashaAvatar, p)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileTile(String id, String name, String letter, String? avatar, ElysionPalette p) {
    return TapScale(
      onTap: () {
        widget.ctrl.haptic();
        setState(() { _selectedUser = id; _enteredPin = ''; _pinError = false; });
      },
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
        radius: 26,
        child: Column(
          children: [
            ElysionAvatar(url: avatar, fallbackLetter: letter, size: 72, borderColor: p.c2, borderWidth: 2),
            const SizedBox(height: 14),
            Text(name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _buildPinPad(ElysionPalette p) {
    final name = _selectedUser == 'he' ? 'Рома' : 'Маша';
    final avatar = widget.ctrl.profiles[_selectedUser]?.avatarUrl;
    return Column(
      key: const ValueKey('pin'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() { _selectedUser = null; _enteredPin = ''; }),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70),
              ),
              const Spacer(),
              Text('PIN-код · $name', style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)),
              const Spacer(),
              const SizedBox(width: 48),
            ],
          ),
        ),
        const Spacer(),
        ElysionAvatar(url: avatar, fallbackLetter: name[0], size: 68, borderColor: p.c2, borderWidth: 2),
        const SizedBox(height: 16),
        Text(
          _pinError ? 'Неверный PIN-код' : 'Введи PIN-код',
          style: TextStyle(color: _pinError ? Colors.redAccent : Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (widget.ctrl.pinCode == '1234')
          const Text('По умолчанию: 1234 (можно сменить в Настройках)', style: TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final filled = i < _enteredPin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: filled ? 16 : 14,
              height: filled ? 16 : 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _pinError
                    ? Colors.redAccent
                    : (filled ? p.c2 : cAlpha(Colors.white, 0.14)),
                border: Border.all(color: filled ? p.c2 : cAlpha(Colors.white, 0.25)),
              ),
            );
          }),
        ),
        const SizedBox(height: 36),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 42),
          child: Column(
            children: [
              _pinRow(['1', '2', '3']),
              const SizedBox(height: 14),
              _pinRow(['4', '5', '6']),
              const SizedBox(height: 14),
              _pinRow(['7', '8', '9']),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const SizedBox(width: 68, height: 68),
                  _pinKey('0'),
                  TapScale(
                    onTap: _onBackspace,
                    child: Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      child: const Icon(Icons.backspace_outlined, color: Colors.white70, size: 24),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Spacer(),
      ],
    );
  }

  Widget _pinRow(List<String> digits) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: digits.map(_pinKey).toList(),
      );

  Widget _pinKey(String d) => TapScale(
        onTap: () => _onDigit(d),
        child: Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cAlpha(Colors.white, 0.08),
            border: Border.all(color: cAlpha(Colors.white, 0.12)),
          ),
          child: Text(d, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
        ),
      );
}
