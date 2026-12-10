import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'dart:convert';
import 'dart:math';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/elysion_theme.dart';

// Memory cache for decoded base64 images (avatars, banners, playlist covers)
final Map<String, Uint8List> _b64Cache = {};

Uint8List? _decodeBase64Image(String dataUri) {
  if (_b64Cache.containsKey(dataUri)) return _b64Cache[dataUri];
  final idx = dataUri.indexOf(',');
  if (idx <= 0) return null;
  try {
    final bytes = base64Decode(dataUri.substring(idx + 1).replaceAll(RegExp(r'\s+'), ''));
    if (_b64Cache.length > 40) _b64Cache.clear();
    _b64Cache[dataUri] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

class ElysionImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final Widget? placeholder;

  const ElysionImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final u = (url ?? '').trim();
    Widget child;
    final fb = placeholder ??
        Container(
          width: width,
          height: height,
          color: const Color(0xFF1A141C),
          child: const Center(
            child: Icon(Icons.music_note_rounded, color: Colors.white24, size: 22),
          ),
        );

    if (u.isEmpty) {
      child = fb;
    } else if (u.startsWith('data:image')) {
      final bytes = _decodeBase64Image(u);
      if (bytes != null) {
        child = Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          gaplessPlayback: true,
        );
      } else {
        child = fb;
      }
    } else {
      final resolved = (u.startsWith('http://') || u.startsWith('https://')) ? u : '$kWorkerUrl/cover/$u';
      child = CachedNetworkImage(
        imageUrl: resolved,
        width: width,
        height: height,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 240),
        fadeOutDuration: const Duration(milliseconds: 160),
        placeholder: (_, __) => fb,
        errorWidget: (_, __, ___) => fb,
      );
    }

    if (radius > 0) {
      return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
    }
    return child;
  }
}

class ElysionAvatar extends StatelessWidget {
  final String? url;
  final String fallbackLetter;
  final double size;
  final Color borderColor;
  final double borderWidth;

  const ElysionAvatar({
    super.key,
    required this.url,
    required this.fallbackLetter,
    this.size = 44,
    this.borderColor = Colors.white24,
    this.borderWidth = 1.5,
  });

  @override
  Widget build(BuildContext context) {
    final hasImg = (url ?? '').trim().isNotEmpty;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF97316), Color(0xFFFB5A68)],
        ),
      ),
      child: ClipOval(
        child: hasImg
            ? ElysionImage(
                url: url,
                width: size,
                height: size,
                placeholder: Center(
                  child: Text(
                    fallbackLetter,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42),
                  ),
                ),
              )
            : Center(
                child: Text(
                  fallbackLetter,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42),
                ),
              ),
      ),
    );
  }
}

// Smooth cross-fading cover art (zero grey flash on track change!)
class ElysionCover extends StatelessWidget {
  final String url;
  final double size;
  final double radius;

  const ElysionCover({super.key, required this.url, required this.size, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 340),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: ElysionImage(
            key: ValueKey(url),
            url: url,
            width: size,
            height: size,
          ),
        ),
      ),
    );
  }
}

// Warm atmospheric glow backdrop matching Web v3.2 across all tabs
class AmbientBackdrop extends StatelessWidget {
  final Color c1;
  final Color c2;
  final Widget child;

  const AmbientBackdrop({super.key, required this.c1, required this.c2, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: kBgDark,
        gradient: RadialGradient(
          center: const Alignment(0.65, -0.78),
          radius: 1.35,
          colors: [
            cAlpha(c2, 0.34),
            cAlpha(c1, 0.16),
            kBgDark,
          ],
          stops: const [0.0, 0.42, 1.0],
        ),
      ),
      child: child,
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color? color;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.radius = 22,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? cAlpha(Colors.white, 0.065),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? cAlpha(Colors.white, 0.11)),
      ),
      child: child,
    );
  }
}

// 2x2 real album-art mosaic card for smart playlists (Web v3.2 1:1)
class PlaylistMosaicCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? singleCoverUrl;
  final List<String> mosaicUrls;
  final VoidCallback onTap;

  const PlaylistMosaicCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.singleCoverUrl,
    required this.mosaicUrls,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasSingle = (singleCoverUrl ?? '').trim().isNotEmpty;
    final imgs = mosaicUrls.where((u) => u.trim().isNotEmpty).take(4).toList();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cAlpha(Colors.white, 0.12)),
          color: const Color(0xFF19141C),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasSingle)
              ElysionImage(url: singleCoverUrl, fit: BoxFit.cover)
            else if (imgs.length >= 4)
              Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(child: ElysionImage(url: imgs[0], fit: BoxFit.cover)),
                        Expanded(child: ElysionImage(url: imgs[1], fit: BoxFit.cover)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(child: ElysionImage(url: imgs[2], fit: BoxFit.cover)),
                        Expanded(child: ElysionImage(url: imgs[3], fit: BoxFit.cover)),
                      ],
                    ),
                  ),
                ],
              )
            else if (imgs.isNotEmpty)
              ElysionImage(url: imgs.first, fit: BoxFit.cover),
            // Soft bottom scrim for crisp typography
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    cAlpha(Colors.black, 0.12),
                    cAlpha(Colors.black, 0.45),
                    cAlpha(Colors.black, 0.86),
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Signature Waveform Seekbar matching Web v3.2
class WaveformSeekBar extends StatefulWidget {
  final double progress; // 0..1
  final String seed;
  final Color activeColor;
  final ValueChanged<double> onSeek;

  const WaveformSeekBar({
    super.key,
    required this.progress,
    required this.seed,
    required this.activeColor,
    required this.onSeek,
  });

  @override
  State<WaveformSeekBar> createState() => _WaveformSeekBarState();
}

class _WaveformSeekBarState extends State<WaveformSeekBar> {
  double? _dragValue;

  List<double> _bars(String seed) {
    int h = 2166136261;
    for (int i = 0; i < seed.length; i++) {
      h ^= seed.codeUnitAt(i);
      h = (h * 16777619) & 0x7fffffff;
    }
    final rng = Random(h);
    return List.generate(46, (i) {
      final env = sin((i / 45.0) * pi);
      return (0.22 + rng.nextDouble() * 0.62 * (0.45 + 0.55 * env)).clamp(0.18, 1.0);
    });
  }

  void _updateFromLocal(double dx, double width) {
    if (width <= 0) return;
    final p = (dx / width).clamp(0.0, 1.0);
    setState(() => _dragValue = p);
  }

  @override
  Widget build(BuildContext context) {
    final val = (_dragValue ?? widget.progress).clamp(0.0, 1.0);
    final bars = _bars(widget.seed);

    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _updateFromLocal(d.localPosition.dx, w),
          onHorizontalDragUpdate: (d) => _updateFromLocal(d.localPosition.dx, w),
          onHorizontalDragEnd: (_) {
            if (_dragValue != null) widget.onSeek(_dragValue!);
            setState(() => _dragValue = null);
          },
          onTapDown: (d) {
            final p = (d.localPosition.dx / w).clamp(0.0, 1.0);
            widget.onSeek(p);
          },
          child: SizedBox(
            height: 44,
            width: double.infinity,
            child: CustomPaint(
              painter: _WaveformPainter(
                bars: bars,
                progress: val,
                activeColor: widget.activeColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> bars;
  final double progress;
  final Color activeColor;

  _WaveformPainter({required this.bars, required this.progress, required this.activeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final n = bars.length;
    final step = size.width / n;
    final barW = (step * 0.54).clamp(2.2, 4.0);
    final midY = size.height / 2;
    final cursorX = progress * size.width;

    final activePaint = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barW;

    final inactivePaint = Paint()
      ..color = cAlpha(Colors.white, 0.28)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barW;

    for (int i = 0; i < n; i++) {
      final x = i * step + step * 0.5;
      final h = bars[i] * (size.height * 0.68);
      final paint = x <= cursorX ? activePaint : inactivePaint;
      canvas.drawLine(Offset(x, midY - h / 2), Offset(x, midY + h / 2), paint);
    }

    // Glowing vertical playhead cursor
    final glowPaint = Paint()
      ..color = cAlpha(Colors.white, 0.45)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawLine(Offset(cursorX, 5), Offset(cursorX, size.height - 5), glowPaint);

    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cursorX, 4), Offset(cursorX, size.height - 4), linePaint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter old) =>
      old.progress != progress || old.activeColor != activeColor || old.bars != bars;
}

// Signature Elysion Twin 4-point Stars Painter (used in Splash, Profile, Branding)
class ElysionTwinStars extends StatelessWidget {
  final double size;
  final Color primaryColor;
  final Color secondaryColor;
  final double glow;

  const ElysionTwinStars({
    super.key,
    this.size = 48,
    this.primaryColor = Colors.white,
    this.secondaryColor = const Color(0xFFFB5A68),
    this.glow = 0.45,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _TwinStarsPainter(primaryColor, secondaryColor, glow),
    );
  }
}

class _TwinStarsPainter extends CustomPainter {
  final Color c1;
  final Color c2;
  final double glow;
  _TwinStarsPainter(this.c1, this.c2, this.glow);

  Path _starPath(Offset center, double r) {
    final p = Path();
    final inner = r * 0.24;
    p.moveTo(center.dx, center.dy - r);
    p.quadraticBezierTo(center.dx + inner * 0.4, center.dy - inner * 0.4, center.dx + r, center.dy);
    p.quadraticBezierTo(center.dx + inner * 0.4, center.dy + inner * 0.4, center.dx, center.dy + r);
    p.quadraticBezierTo(center.dx - inner * 0.4, center.dy + inner * 0.4, center.dx - r, center.dy);
    p.quadraticBezierTo(center.dx - inner * 0.4, center.dy - inner * 0.4, center.dx, center.dy - r);
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = _starPath(Offset(size.width * 0.43, size.height * 0.47), size.width * 0.42);
    final p2 = _starPath(Offset(size.width * 0.75, size.height * 0.66), size.width * 0.22);

    if (glow > 0) {
      canvas.drawPath(
        p1,
        Paint()
          ..color = cAlpha(c2, glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.16),
      );
    }

    canvas.drawPath(
      p1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      p2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c2, c1],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  @override
  bool shouldRepaint(covariant _TwinStarsPainter old) => old.c1 != c1 || old.c2 != c2 || old.glow != glow;
}

// Custom thin nav icons matching Web v3.2 (Library ||\ and Wave ~)
class ElysionLibraryIcon extends StatelessWidget {
  final Color color;
  final double size;
  const ElysionLibraryIcon({super.key, required this.color, this.size = 21});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _LibIconPainter(color));
}

class _LibIconPainter extends CustomPainter {
  final Color color;
  _LibIconPainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s.width * 0.22, s.height * 0.16), Offset(s.width * 0.22, s.height * 0.84), p);
    canvas.drawLine(Offset(s.width * 0.46, s.height * 0.16), Offset(s.width * 0.46, s.height * 0.84), p);
    canvas.drawLine(Offset(s.width * 0.68, s.height * 0.18), Offset(s.width * 0.84, s.height * 0.84), p);
  }
  @override
  bool shouldRepaint(covariant _LibIconPainter old) => old.color != color;
}

class ElysionWaveIcon extends StatelessWidget {
  final Color color;
  final double size;
  const ElysionWaveIcon({super.key, required this.color, this.size = 22});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _WaveIconPainter(color));
}

class _WaveIconPainter extends CustomPainter {
  final Color color;
  _WaveIconPainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(s.width * 0.08, s.height * 0.54)
      ..cubicTo(s.width * 0.24, s.height * 0.14, s.width * 0.40, s.height * 0.92, s.width * 0.56, s.height * 0.48)
      ..cubicTo(s.width * 0.70, s.height * 0.12, s.width * 0.82, s.height * 0.84, s.width * 0.94, s.height * 0.46);
    canvas.drawPath(path, p);
  }
  @override
  bool shouldRepaint(covariant _WaveIconPainter old) => old.color != color;
}

// Floating Live Jam reactions overlay
class FloatingReactionsLayer extends StatelessWidget {
  final List<FloatingReaction> reactions;
  const FloatingReactionsLayer({super.key, required this.reactions});

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(
        children: reactions.map((r) => _AnimatedFloatingReaction(key: ValueKey(r.id), reaction: r)).toList(),
      ),
    );
  }
}

class _AnimatedFloatingReaction extends StatefulWidget {
  final FloatingReaction reaction;
  const _AnimatedFloatingReaction({super.key, required this.reaction});

  @override
  State<_AnimatedFloatingReaction> createState() => _AnimatedFloatingReactionState();
}

class _AnimatedFloatingReactionState extends State<_AnimatedFloatingReaction> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  IconData _iconFor(String k) {
    switch (k) {
      case 'fire': return Icons.local_fire_department_rounded;
      case 'spark': return Icons.auto_awesome_rounded;
      case 'star': return Icons.star_rounded;
      case 'wave': return Icons.graphic_eq_rounded;
      default: return Icons.favorite_rounded;
    }
  }

  Color _colorFor(String k) {
    switch (k) {
      case 'fire': return const Color(0xFFF97316);
      case 'spark': return const Color(0xFFC084FC);
      case 'star': return const Color(0xFFFACC15);
      case 'wave': return const Color(0xFF38BDF8);
      default: return const Color(0xFFEC4899);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeOutCubic.transform(_c.value);
        final op = (1.0 - (_c.value > 0.65 ? (_c.value - 0.65) / 0.35 : 0.0)).clamp(0.0, 1.0);
        final sway = sin(_c.value * pi * 3.0) * 18.0;
        final x = sz.width * widget.reaction.xFrac + sway;
        final y = sz.height * (0.76 - t * 0.54);
        final sc = 0.7 + sin(min(1.0, _c.value * 3.0) * pi * 0.5) * 0.55;
        return Positioned(
          left: x - 24,
          top: y,
          child: Opacity(
            opacity: op,
            child: Transform.scale(
              scale: sc,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cAlpha(_colorFor(widget.reaction.kind), 0.22),
                  border: Border.all(color: cAlpha(_colorFor(widget.reaction.kind), 0.6)),
                ),
                child: Icon(_iconFor(widget.reaction.kind), color: _colorFor(widget.reaction.kind), size: 26),
              ),
            ),
          ),
        );
      },
    );
  }
}

class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const TapScale({super.key, required this.child, this.onTap});

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}


// Interactive Photo Crop / Zoom / Pan Editor (Avatar circle, Banner 16:9, Cover 1:1)
class ImageCropScreen extends StatefulWidget {
  final String dataUri;
  final String title;
  final double aspectRatio; // 1.0 for avatar/cover, 1.65 for banner
  final bool circleMask;

  const ImageCropScreen({
    super.key,
    required this.dataUri,
    required this.title,
    this.aspectRatio = 1.0,
    this.circleMask = false,
  });

  @override
  State<ImageCropScreen> createState() => _ImageCropScreenState();
}

class _ImageCropScreenState extends State<ImageCropScreen> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _tc = TransformationController();
  bool _saving = false;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Future<void> _exportCrop() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary = _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final img = await boundary.toImage(pixelRatio: 2.0);
        final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        if (byteData != null) {
          final b64 = base64Encode(byteData.buffer.asUint8List());
          if (mounted) Navigator.of(context).pop('data:image/png;base64,$b64');
          return;
        }
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).pop(widget.dataUri);
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final boxW = (screenW - 44).clamp(220.0, 360.0);
    final boxH = boxW / widget.aspectRatio;

    return Scaffold(
      backgroundColor: const Color(0xFF07060A),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _exportCrop,
                    child: Text(
                      _saving ? '...' : 'Готово',
                      style: const TextStyle(color: Color(0xFFFB5A68), fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Center(
              child: Container(
                width: boxW,
                height: boxH,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.circleMask ? boxW / 2 : 22),
                  border: Border.all(color: cAlpha(Colors.white, 0.45), width: 1.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: RepaintBoundary(
                  key: _cropKey,
                  child: InteractiveViewer(
                    transformationController: _tc,
                    minScale: 1.0,
                    maxScale: 4.5,
                    boundaryMargin: const EdgeInsets.all(140),
                    child: SizedBox(
                      width: boxW,
                      height: boxH,
                      child: ElysionImage(url: widget.dataUri, width: boxW, height: boxH, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Двигай и масштабируй двумя пальцами', style: TextStyle(color: Colors.white54, fontSize: 13)),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}


// Lyrics Quote Card Generator (select 1-4 lines -> styled card + copy text)
class QuoteCardScreen extends StatefulWidget {
  final Track track;
  final List<String> lines;
  final List<Color> colors4;

  const QuoteCardScreen({super.key, required this.track, required this.lines, required this.colors4});

  @override
  State<QuoteCardScreen> createState() => _QuoteCardScreenState();
}

class _QuoteCardScreenState extends State<QuoteCardScreen> {
  final _card = GlobalKey();
  Future<void> _export(bool share) async {
    try {
      final boundary = _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (share) {
        await Share.shareXFiles([XFile.fromData(bytes, mimeType: 'image/png')], fileNameOverrides: ['Elysion.png']);
      } else {
        await FilePicker.platform.saveFile(dialogTitle: 'Сохранить карточку', fileName: 'Elysion.png', bytes: bytes);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось экспортировать карточку')));
    }
  }
  final Set<int> _selected = {0};

  @override
  Widget build(BuildContext context) {
    final chosen = _selected.toList()..sort();
    final quoteLines = chosen.where((i) => i < widget.lines.length).map((i) => widget.lines[i]).toList();
    final c0 = widget.colors4.isNotEmpty ? widget.colors4[0] : const Color(0xFFF97316);
    final c1 = widget.colors4.length > 1 ? widget.colors4[1] : const Color(0xFFFB5A68);

    return Scaffold(
      backgroundColor: kBgDark,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                  const Expanded(child: Text('Карточка-цитата', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
                  IconButton(tooltip: 'Сохранить картинку', icon: const Icon(Icons.download), onPressed: quoteLines.isEmpty ? null : () => _export(false)),
                  IconButton(tooltip: 'Поделиться картинкой', icon: const Icon(Icons.share), onPressed: quoteLines.isEmpty ? null : () => _export(true)),
                  IconButton(tooltip: 'Копировать текст',
                    onPressed: quoteLines.isEmpty
                        ? null
                        : () {
                            final text = '«${quoteLines.join('\n')}»\n— ${widget.track.artist} · ${widget.track.title}';
                            Clipboard.setData(ClipboardData(text: text));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Цитата скопирована — можно отправить Маше')));
                          },
                    icon: const Icon(Icons.copy_rounded),
                  ),
                ],
              ),
            ),
            // Live Preview Card
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: RepaintBoundary(key: _card, child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [cAlpha(c0, 0.92), cAlpha(c1, 0.85), const Color(0xFF140D16)]),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: cAlpha(Colors.white, 0.22)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ElysionCover(url: widget.track.coverUrl, size: 42, radius: 10),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                              Text(widget.track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      quoteLines.isEmpty ? 'Выбери 1–4 строчки ниже' : quoteLines.join('\n'),
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.35),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const ElysionTwinStars(size: 16, primaryColor: Colors.white, secondaryColor: Color(0xFFFFD6CE), glow: 0),
                        const SizedBox(width: 6),
                        Text('ELYSION', style: GoogleFonts.cinzel(color: Colors.white70, fontSize: 11, letterSpacing: 3.0, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              )),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Align(alignment: Alignment.centerLeft, child: Text('Выбери до 4 строчек:', style: TextStyle(color: Colors.white54, fontSize: 12.5))),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: widget.lines.length,
                itemBuilder: (_, i) {
                  final sel = _selected.contains(i);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: TapScale(
                      onTap: () {
                        setState(() {
                          if (sel) {
                            _selected.remove(i);
                          } else if (_selected.length < 4) {
                            _selected.add(i);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: sel ? cAlpha(c1, 0.25) : cAlpha(Colors.white, 0.05),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: sel ? c1 : cAlpha(Colors.white, 0.08)),
                        ),
                        child: Text(widget.lines[i], style: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 14, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                      ),
                    ),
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
