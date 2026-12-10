import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/elysion_theme.dart';

class NativeShaderPlayerBg extends StatefulWidget {
  final String mode; // 'mesh' | 'silk' | 'bloom' | 'static'
  final List<Color> colors4;
  final bool dimmed;
  final bool playing;
  final double Function()? bass;

  const NativeShaderPlayerBg({
    super.key,
    required this.mode,
    required this.colors4,
    this.dimmed = false,
    this.playing = true,
    this.bass,
  });

  @override
  State<NativeShaderPlayerBg> createState() => _NativeShaderPlayerBgState();
}

class _NativeShaderPlayerBgState extends State<NativeShaderPlayerBg> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  ui.FragmentProgram? _program;
  double _phase = 0;
  DateTime _lastTick = DateTime.now();
  List<Color> _cur = const [Color(0xFFC24A34), Color(0xFF9C2944), Color(0xFF28121B), Color(0xFFD66048)];
  double _dimCur = 1.0;

  @override
  void initState() {
    super.initState();
    _cur = List<Color>.from(widget.colors4);
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))..addListener(_onTick);
    if (widget.mode != 'static') _ctrl.repeat();
    _loadProgram();
  }

  Future<void> _loadProgram() async {
    try {
      final prog = await ui.FragmentProgram.fromAsset('shaders/player_mesh.frag');
      if (mounted) setState(() => _program = prog);
    } catch (e) {
      debugPrint('player_mesh shader load error: $e');
    }
  }

  void _onTick() {
    final now = DateTime.now();
    final dt = ((now.difference(_lastTick).inMicroseconds) / 1e6).clamp(0.004, 0.05);
    _lastTick = now;
    _phase = (_phase + dt * (widget.playing ? 0.92 : 0.30)) % 628.3185;
    final lf = (dt * 2.1).clamp(0.0, 1.0);
    for (int i = 0; i < 4; i++) {
      _cur[i] = Color.lerp(_cur[i], widget.colors4[i], lf) ?? widget.colors4[i];
    }
    final targetDim = (widget.dimmed ? 0.54 : 1.0) * (1 + (widget.bass?.call() ?? 0) * 0.25);
    _dimCur += (targetDim - _dimCur) * (dt * 4.5).clamp(0.0, 1.0);
  }

  @override
  void didUpdateWidget(covariant NativeShaderPlayerBg oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mode == 'static' && _ctrl.isAnimating) {
      _ctrl.stop();
    } else if (widget.mode != 'static' && !_ctrl.isAnimating) {
      _lastTick = DateTime.now();
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == 'static' || _program == null) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 650),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cAlpha(_cur[0], 0.48), kBgDark, cAlpha(_cur[1], 0.38)],
          ),
        ),
      );
    }

    final modeFloat = widget.mode == 'silk' ? 1.0 : (widget.mode == 'bloom' ? 2.0 : 0.0);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _PlayerShaderPainter(_program!, _phase, _dimCur, modeFloat, _cur),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _PlayerShaderPainter extends CustomPainter {
  final ui.FragmentProgram prog;
  final double time;
  final double dim;
  final double mode;
  final List<Color> cols;

  _PlayerShaderPainter(this.prog, this.time, this.dim, this.mode, this.cols);

  @override
  void paint(Canvas canvas, Size size) {
    final s = prog.fragmentShader();
    int i = 0;
    // EXACT match with player_mesh.frag: u_res(2), u_time(1), u_dim(1), u_mode(1), u_c0..u_c3(12) = 17 floats
    s.setFloat(i++, size.width);
    s.setFloat(i++, size.height);
    s.setFloat(i++, time);
    s.setFloat(i++, dim);
    s.setFloat(i++, mode);
    for (int c = 0; c < 4; c++) {
      final col = cols[c];
      s.setFloat(i++, col.r);
      s.setFloat(i++, col.g);
      s.setFloat(i++, col.b);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(covariant _PlayerShaderPainter old) => true;
}

class NativeShaderWaveBg extends StatefulWidget {
  final String style; // 'silk' | 'aurora' | 'pulsar'
  final List<Color> colors4;
  final bool playing;
  final double Function()? bass;

  const NativeShaderWaveBg({
    super.key,
    required this.style,
    required this.colors4,
    this.playing = true,
    this.bass,
  });

  @override
  State<NativeShaderWaveBg> createState() => _NativeShaderWaveBgState();
}

class _NativeShaderWaveBgState extends State<NativeShaderWaveBg> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  ui.FragmentProgram? _program;
  double _phase = 0;
  DateTime _lastTick = DateTime.now();
  List<Color> _cur = const [Color(0xFFC24A34), Color(0xFF9C2944), Color(0xFF28121B), Color(0xFFD66048)];

  @override
  void initState() {
    super.initState();
    _cur = List<Color>.from(widget.colors4);
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..addListener(_onTick)
      ..repeat();
    _loadProgram();
  }

  Future<void> _loadProgram() async {
    try {
      final prog = await ui.FragmentProgram.fromAsset('shaders/wave_bg.frag');
      if (mounted) setState(() => _program = prog);
    } catch (e) {
      debugPrint('wave_bg shader load error: $e');
    }
  }

  void _onTick() {
    final now = DateTime.now();
    final dt = ((now.difference(_lastTick).inMicroseconds) / 1e6).clamp(0.004, 0.05);
    _lastTick = now;
    _phase = (_phase + dt * (widget.playing ? 0.95 : 0.35)) % 628.3185;
    final lf = (dt * 2.0).clamp(0.0, 1.0);
    for (int i = 0; i < 4; i++) {
      _cur[i] = Color.lerp(_cur[i], widget.colors4[i], lf) ?? widget.colors4[i];
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_program == null) {
      return Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 1.2,
            colors: [cAlpha(_cur[0], 0.45), cAlpha(_cur[1], 0.25), kBgDark],
          ),
        ),
      );
    }
    final styleFloat = widget.style == 'aurora' ? 1.0 : (widget.style == 'pulsar' ? 2.0 : 0.0);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _WaveShaderPainter(_program!, _phase, widget.playing ? (widget.bass == null ? 0.65 : 0.28 + widget.bass!() * 0.72) : 0.28, styleFloat, _cur),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WaveShaderPainter extends CustomPainter {
  final ui.FragmentProgram prog;
  final double time;
  final double energy;
  final double style;
  final List<Color> cols;

  _WaveShaderPainter(this.prog, this.time, this.energy, this.style, this.cols);

  @override
  void paint(Canvas canvas, Size size) {
    final s = prog.fragmentShader();
    int i = 0;
    // EXACT match with wave_bg.frag: u_res(2), u_time(1), u_energy(1), u_style(1), u_c1..u_c3(9) = 14 floats
    s.setFloat(i++, size.width);
    s.setFloat(i++, size.height);
    s.setFloat(i++, time);
    s.setFloat(i++, energy);
    s.setFloat(i++, style);
    for (int c = 0; c < 3; c++) {
      final col = cols[c];
      s.setFloat(i++, col.r);
      s.setFloat(i++, col.g);
      s.setFloat(i++, col.b);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(covariant _WaveShaderPainter old) => true;
}
