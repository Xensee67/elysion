import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/elysion_theme.dart';

class NativeShaderPlayerBg extends StatefulWidget {
  final String mode; // 'mesh' | 'silk' | 'bloom' | 'static'
  final List<Color> colors4;
  final bool dimmed;
  final bool playing;

  const NativeShaderPlayerBg({
    super.key,
    required this.mode,
    required this.colors4,
    this.dimmed = false,
    this.playing = true,
  });

  @override
  State<NativeShaderPlayerBg> createState() => _NativeShaderPlayerBgState();
}

class _NativeShaderPlayerBgState extends State<NativeShaderPlayerBg> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  ui.FragmentProgram? _program;
  double _phase = 0;
  DateTime _lastTick = DateTime.now();
  List<Color> _cur = const [Color(0xFFA43E76), Color(0xFF622C98), Color(0xFF2C347E), Color(0xFFC64E86)];
  double _dimCur = 1.0;

  @override
  void initState() {
    super.initState();
    _cur = List<Color>.from(widget.colors4);
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..addListener(_onTick);
    if (widget.mode != 'static') _ctrl.repeat();
    _loadProgram();
  }

  Future<void> _loadProgram() async {
    try {
      final prog = await ui.FragmentProgram.fromAsset('shaders/player_mesh.frag');
      if (mounted) setState(() => _program = prog);
    } catch (_) {}
  }

  void _onTick() {
    final now = DateTime.now();
    final dt = ((now.difference(_lastTick).inMicroseconds) / 1e6).clamp(0.004, 0.05);
    _lastTick = now;
    _phase = (_phase + dt * (widget.playing ? 1.0 : 0.35)) % 628.3185;
    final lf = (dt * 3.2).clamp(0.0, 1.0);
    for (int i = 0; i < 4; i++) {
      _cur[i] = Color.lerp(_cur[i], widget.colors4[i], lf) ?? widget.colors4[i];
    }
    final targetDim = widget.dimmed ? 0.56 : 1.0;
    _dimCur += (targetDim - _dimCur) * (dt * 5.0).clamp(0.0, 1.0);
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
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cAlpha(_cur[0], 0.45), kBgDark, cAlpha(_cur[1], 0.35)],
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => CustomPaint(
        painter: _PlayerFragPainter(
          program: _program!,
          time: _phase,
          dim: _dimCur,
          modeIdx: widget.mode == 'silk' ? 1.0 : (widget.mode == 'bloom' ? 2.0 : 0.0),
          cols: _cur,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _PlayerFragPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final double time;
  final double dim;
  final double modeIdx;
  final List<Color> cols;

  _PlayerFragPainter({required this.program, required this.time, required this.dim, required this.modeIdx, required this.cols});

  @override
  void paint(Canvas canvas, Size size) {
    final sh = program.fragmentShader();
    int i = 0;
    sh.setFloat(i++, size.width);
    sh.setFloat(i++, size.height);
    sh.setFloat(i++, time);
    sh.setFloat(i++, dim);
    sh.setFloat(i++, modeIdx);
    for (int k = 0; k < 4; k++) {
      final c = cols[k];
      sh.setFloat(i++, c.r);
      sh.setFloat(i++, c.g);
      sh.setFloat(i++, c.b);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = sh);
  }

  @override
  bool shouldRepaint(covariant _PlayerFragPainter old) => true;
}

class NativeShaderWaveBg extends StatefulWidget {
  final String style; // 'silk' | 'aurora' | 'pulsar'
  final Color c1;
  final Color c2;
  final Color c3;
  final bool active;
  final bool playing;

  const NativeShaderWaveBg({
    super.key,
    required this.style,
    required this.c1,
    required this.c2,
    required this.c3,
    required this.active,
    required this.playing,
  });

  @override
  State<NativeShaderWaveBg> createState() => _NativeShaderWaveBgState();
}

class _NativeShaderWaveBgState extends State<NativeShaderWaveBg> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  ui.FragmentProgram? _program;
  double _phase = 0;
  DateTime _lastTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))..addListener(_onTick);
    if (widget.active) _ctrl.repeat();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ui.FragmentProgram.fromAsset('shaders/wave_bg.frag');
      if (mounted) setState(() => _program = p);
    } catch (_) {}
  }

  void _onTick() {
    final now = DateTime.now();
    final dt = ((now.difference(_lastTick).inMicroseconds) / 1e6).clamp(0.004, 0.05);
    _lastTick = now;
    _phase = (_phase + dt * (widget.playing ? 1.15 : 0.40)) % 628.3185;
  }

  @override
  void didUpdateWidget(covariant NativeShaderWaveBg oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    } else if (widget.active && !_ctrl.isAnimating) {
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
    if (_program == null) return Container(color: kBgDark);
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, 0.74, 1.0],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _WaveFragPainter(
            program: _program!,
            time: _phase,
            energy: widget.playing ? 0.55 : 0.16,
            styleIdx: widget.style == 'aurora' ? 1.0 : (widget.style == 'pulsar' ? 2.0 : 0.0),
            c1: widget.c1,
            c2: widget.c2,
            c3: widget.c3,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WaveFragPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final double time;
  final double energy;
  final double styleIdx;
  final Color c1;
  final Color c2;
  final Color c3;

  _WaveFragPainter({required this.program, required this.time, required this.energy, required this.styleIdx, required this.c1, required this.c2, required this.c3});

  @override
  void paint(Canvas canvas, Size size) {
    final sh = program.fragmentShader();
    int i = 0;
    sh.setFloat(i++, size.width);
    sh.setFloat(i++, size.height);
    sh.setFloat(i++, time);
    sh.setFloat(i++, energy);
    sh.setFloat(i++, styleIdx);
    sh.setFloat(i++, c1.r); sh.setFloat(i++, c1.g); sh.setFloat(i++, c1.b);
    sh.setFloat(i++, c2.r); sh.setFloat(i++, c2.g); sh.setFloat(i++, c2.b);
    sh.setFloat(i++, c3.r); sh.setFloat(i++, c3.g); sh.setFloat(i++, c3.b);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sh);
  }

  @override
  bool shouldRepaint(covariant _WaveFragPainter old) => true;
}
