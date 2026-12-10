import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../services/native_bridge.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import '../widgets/shader_canvas.dart';

class PlayerScreen extends StatefulWidget {
  final ElysionController ctrl;
  final void Function(Track t)? onOpenTrackMenu;
  const PlayerScreen({super.key, required this.ctrl, this.onOpenTrackMenu});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with SingleTickerProviderStateMixin {
  bool _showLyrics = false;
  bool _showQueue = false;
  double _dragDownOffset = 0.0;
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  StreamSubscription<List<double>>? _tiltSub;
  String? _lastTrackId;

  late PageController _coverPager;
  bool _syncingPager = false;

  late final AnimationController _heartAnim;
  bool _showHeartBurst = false;

  final ScrollController _lyricsScroll = ScrollController();
  List<GlobalKey> _lineKeys = [];
  bool _manualLyricsScroll = false;
  DateTime _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastActiveLine = -1;

  @override
  void initState() {
    super.initState();
    _heartAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
    _lastTrackId = widget.ctrl.currentTrack?.id;
    final startIdx = widget.ctrl.currentIndex.clamp(0, widget.ctrl.queue.isEmpty ? 0 : widget.ctrl.queue.length - 1);
    _coverPager = PageController(initialPage: startIdx, viewportFraction: 0.90);

    if (widget.ctrl.keepScreenOn) NativeBridge.setKeepScreenOn(true);
    if (widget.ctrl.autoOpenLyrics) {
      _showLyrics = true;
      widget.ctrl.loadLyricsForCurrent();
    }
    _tiltSub = NativeBridge.tiltStream.listen((xy) {
      if (!mounted || !widget.ctrl.parallaxEnabled) return;
      setState(() {
        _tiltX = (_tiltX * 0.82 + xy[0] * 0.18).clamp(-1.0, 1.0);
        _tiltY = (_tiltY * 0.82 + xy[1] * 0.18).clamp(-1.0, 1.0);
      });
    });
  }

  @override
  void dispose() {
    _tiltSub?.cancel();
    _heartAnim.dispose();
    _coverPager.dispose();
    if (widget.ctrl.keepScreenOn) NativeBridge.setKeepScreenOn(false);
    _lyricsScroll.dispose();
    super.dispose();
  }

  void _triggerDoubleTapLike(Track t) {
    final u = widget.ctrl.currentUser ?? 'he';
    if (!t.isLikedBy(u)) widget.ctrl.toggleLike(t);
    widget.ctrl.haptic(heavy: true);
    setState(() => _showHeartBurst = true);
    _heartAnim.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _showHeartBurst = false);
    });
  }

  String _fmt(Duration d) {
    final s = d.inSeconds.clamp(0, 35999);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _openQuickSettings() {
    final ctrl = widget.ctrl;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5141018),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 16),
              const Text('Живой фон плеера', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('Облачный Mesh', ctrl.playerBgMode == 'mesh', () { ctrl.setPlayerBgMode('mesh'); setS(() {}); }),
                  _chip('Шёлковый Mesh', ctrl.playerBgMode == 'silk', () { ctrl.setPlayerBgMode('silk'); setS(() {}); }),
                  _chip('OLED-гало', ctrl.playerBgMode == 'bloom', () { ctrl.setPlayerBgMode('bloom'); setS(() {}); }),
                  _chip('Статичный', ctrl.playerBgMode == 'static', () { ctrl.setPlayerBgMode('static'); setS(() {}); }),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Эквалайзер / Bass Boost', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('Обычный', ctrl.eqPreset == 'normal', () { ctrl.applyEqPreset('normal'); setS(() {}); }),
                  _chip('Мягкий бас', ctrl.eqPreset == 'bass', () { ctrl.applyEqPreset('bass'); setS(() {}); }),
                  _chip('Чистый вокал', ctrl.eqPreset == 'vocal', () { ctrl.applyEqPreset('vocal'); setS(() {}); }),
                  _chip('Ночной', ctrl.eqPreset == 'night', () { ctrl.applyEqPreset('night'); setS(() {}); }),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Плавный переход (Crossfade)', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _chip('Выкл', ctrl.crossfadeSec == 0, () { ctrl.setCrossfadeSec(0); setS(() {}); }),
                  _chip('3 с', ctrl.crossfadeSec == 3, () { ctrl.setCrossfadeSec(3); setS(() {}); }),
                  _chip('5 с', ctrl.crossfadeSec == 5, () { ctrl.setCrossfadeSec(5); setS(() {}); }),
                  _chip('8 с', ctrl.crossfadeSec == 8, () { ctrl.setCrossfadeSec(8); setS(() {}); }),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Скорость воспроизведения', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _chip('Slowed 0.85×', (ctrl.playbackSpeed - 0.85).abs() < 0.02, () { ctrl.setSpeed(0.85); setS(() {}); }),
                  _chip('Обычная 1.0×', (ctrl.playbackSpeed - 1.0).abs() < 0.02, () { ctrl.setSpeed(1.0); setS(() {}); }),
                  _chip('Speed Up 1.15×', (ctrl.playbackSpeed - 1.15).abs() < 0.02, () { ctrl.setSpeed(1.15); setS(() {}); }),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Таймер сна (плавное затухание)', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('Выкл', ctrl.sleepMode == 'off', () { ctrl.setSleepMode('off'); setS(() {}); }),
                  _chip('15 мин', ctrl.sleepMode == '15', () { ctrl.setSleepMode('15'); setS(() {}); }),
                  _chip('30 мин', ctrl.sleepMode == '30', () { ctrl.setSleepMode('30'); setS(() {}); }),
                  _chip('60 мин', ctrl.sleepMode == '60', () { ctrl.setSleepMode('60'); setS(() {}); }),
                  _chip('До конца трека', ctrl.sleepMode == 'track', () { ctrl.setSleepMode('track'); setS(() {}); }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final p = widget.ctrl.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          gradient: active ? LinearGradient(colors: [p.c1, p.c2]) : null,
          color: active ? null : cAlpha(Colors.white, 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? cAlpha(Colors.white, 0.35) : cAlpha(Colors.white, 0.10)),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final t = ctrl.currentTrack;
        if (t == null) return const SizedBox.shrink();

        if (_lastTrackId != t.id) {
          _lastTrackId = t.id;
          _lastActiveLine = -1;
          if (_showLyrics) WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _showLyrics && ctrl.currentTrack?.id == t.id) ctrl.loadLyricsForCurrent();
          });
          if (_coverPager.hasClients && ctrl.currentIndex >= 0 && ctrl.currentIndex < ctrl.queue.length) {
            final curPage = _coverPager.page?.round() ?? -1;
            if (curPage != ctrl.currentIndex) {
              _syncingPager = true;
              _coverPager.animateToPage(ctrl.currentIndex, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic).whenComplete(() => _syncingPager = false);
            }
          }
        }

        final p = ctrl.palette;
        final size = MediaQuery.of(context).size;
        final isLandscape = size.width > size.height;
        final dragRatio = (_dragDownOffset / size.height).clamp(0.0, 0.45);
        final scale = 1.0 - dragRatio * 0.08;
        final radius = dragRatio * 40.0;

        return Container(
          color: Colors.black,
          child: GestureDetector(
            onVerticalDragUpdate: (d) {
              if (_showLyrics || _showQueue) return;
              if (d.delta.dy > 0 || _dragDownOffset > 0) {
                setState(() => _dragDownOffset = (_dragDownOffset + d.delta.dy).clamp(0.0, size.height * 0.55));
              }
            },
            onVerticalDragEnd: (d) {
              if (_showLyrics || _showQueue) return;
              if (_dragDownOffset > 110 || (d.primaryVelocity ?? 0) > 620) {
                Navigator.of(context).pop();
              } else {
                setState(() => _dragDownOffset = 0.0);
              }
            },
            child: Transform.translate(
              offset: Offset(0, _dragDownOffset),
              child: Transform.scale(
                scale: scale,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Scaffold(
                    backgroundColor: kBgDark,
                    body: Stack(
                      fit: StackFit.expand,
                      children: [
                        NativeShaderPlayerBg(
                          mode: ctrl.playerBgMode,
                          colors4: ctrl.coverColors4,
                          bass: ctrl.bassEnabled ? () => ctrl.bass : null,
                          dimmed: _showLyrics || _showQueue,
                          playing: ctrl.player.playing,
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [cAlpha(Colors.black, 0.16), Colors.transparent, cAlpha(Colors.black, 0.50), cAlpha(Colors.black, 0.86)],
                              stops: const [0.0, 0.35, 0.72, 1.0],
                            ),
                          ),
                        ),
                        SafeArea(
                          child: isLandscape
                              ? _buildLandscapeBody(ctrl, t, p, size)
                              : _buildPortraitBody(ctrl, t, p),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Portrait Player (compact header when Lyrics is open -> 1:1 Web v3.2!)
  Widget _buildPortraitBody(ElysionController ctrl, Track t, ElysionPalette p) {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.only(top: 6),
          width: 38,
          height: 4,
          decoration: BoxDecoration(color: cAlpha(Colors.white, 0.28), borderRadius: BorderRadius.circular(4)),
        ),
        _buildHeader(ctrl),
        Expanded(
          child: _showQueue
              ? _buildQueueView(ctrl, p)
              : (_showLyrics
                  ? _buildLyricsView(ctrl, t, p)
                  : _buildCoverCarousel(ctrl, (MediaQuery.of(context).size.width - 56).clamp(220.0, 326.0))),
        ),
        if (!_showLyrics && !_showQueue) ...[
          _buildTitleRow(ctrl, t, p),
          const SizedBox(height: 12),
        ],
        _buildWaveformRow(ctrl, t, p),
        const SizedBox(height: 10),
        _buildTransportRow(ctrl),
        const SizedBox(height: 14),
        _buildBottomBar(ctrl, t, p),
      ],
    );
  }

  // Landscape Player 1:1 with Web v3.2 (Full-height cover on left, complete control column on right!)
  Widget _buildLandscapeBody(ElysionController ctrl, Track t, ElysionPalette p, Size size) {
    final coverSz = (size.height - 46).clamp(180.0, 320.0);
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Stack(
            children: [
              Center(child: _buildCoverCarousel(ctrl, coverSz)),
              Positioned(
                top: 4,
                left: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 30),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.only(right: 16, top: 6, bottom: 6),
            child: Column(
              children: [
                Text('СЕЙЧАС ИГРАЕТ', style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w600)),
                Text(ctrl.queueSource, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Expanded(
                  child: _showQueue
                      ? _buildQueueView(ctrl, p)
                      : (_showLyrics
                          ? _buildLyricsView(ctrl, t, p)
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildTitleRow(ctrl, t, p),
                                const SizedBox(height: 10),
                                _buildWaveformRow(ctrl, t, p),
                                const SizedBox(height: 10),
                                _buildTransportRow(ctrl),
                              ],
                            )),
                ),
                _buildBottomBar(ctrl, t, p),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ElysionController ctrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 30),
            ),
            Expanded(
              child: Column(
                children: [
                  const Text('СЕЙЧАС ИГРАЕТ', style: TextStyle(color: Colors.white60, fontSize: 10.5, letterSpacing: 1.4, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(ctrl.queueSource, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      );

  Widget _buildTitleRow(ElysionController ctrl, Track t, ElysionPalette p) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                TapScale(
                  onTap: () => ctrl.toggleLike(t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: cAlpha(Colors.white, 0.10),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: cAlpha(Colors.white, 0.14)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.favorite_rounded, size: 18, color: t.likedHe ? const Color(0xFFEC4899) : cAlpha(Colors.white, 0.28)),
                        const SizedBox(width: 8),
                        Icon(Icons.favorite_rounded, size: 18, color: t.likedShe ? const Color(0xFFEC4899) : cAlpha(Colors.white, 0.28)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if ((t.noteText ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: cAlpha(p.c2, 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cAlpha(p.c2, 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: p.c2, size: 14),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '«${t.noteText}»',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );

  Widget _buildWaveformRow(ElysionController ctrl, Track t, ElysionPalette p) => StreamBuilder<Duration>(
        stream: ctrl.player.positionStream,
        builder: (_, snap) {
          final pos = snap.data ?? Duration.zero;
          final dur = ctrl.player.duration ?? Duration(seconds: t.duration > 0 ? t.duration : 180);
          final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds : 1;
          final prog = (pos.inMilliseconds / maxMs).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                WaveformSeekBar(
                  progress: prog,
                  seed: '${t.id}_${t.title}',
                  activeColor: p.c2,
                  onSeek: (v) => ctrl.seek(Duration(milliseconds: (v * maxMs).round())),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmt(pos), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    Text(_fmt(dur), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ],
            ),
          );
        },
      );

  Widget _buildTransportRow(ElysionController ctrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TapScale(
              onTap: ctrl.cycleRepeat,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ctrl.repeatMode > 0 ? cAlpha(Colors.white, 0.14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: ctrl.repeatMode > 0 ? Border.all(color: cAlpha(Colors.white, 0.18)) : null,
                ),
                child: Icon(ctrl.repeatMode == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: ctrl.repeatMode > 0 ? Colors.white : Colors.white60, size: 23),
              ),
            ),
            TapScale(
              onTap: () { ctrl.haptic(); ctrl.prevTrack(); },
              child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.skip_previous_rounded, color: Colors.white, size: 34)),
            ),
            TapScale(
              onTap: ctrl.togglePlay,
              child: Container(
                width: 66,
                height: 66,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: Icon(ctrl.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: const Color(0xFF0A080E), size: 35),
              ),
            ),
            TapScale(
              onTap: () { ctrl.haptic(); ctrl.nextTrack(manualSkip: true); },
              child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.skip_next_rounded, color: Colors.white, size: 34)),
            ),
            TapScale(
              onTap: ctrl.toggleShuffle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ctrl.shuffle ? cAlpha(Colors.white, 0.14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: ctrl.shuffle ? Border.all(color: cAlpha(Colors.white, 0.18)) : null,
                ),
                child: Icon(Icons.shuffle_rounded, color: ctrl.shuffle ? Colors.white : Colors.white60, size: 22),
              ),
            ),
          ],
        ),
      );

  Widget _buildBottomBar(ElysionController ctrl, Track t, ElysionPalette p) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _bottomBtn(
              child: Text('Тт', style: TextStyle(color: _showLyrics ? p.c2 : Colors.white70, fontSize: 16, fontWeight: FontWeight.w800)),
              onTap: () {
                ctrl.haptic();
                setState(() {
                  _showLyrics = !_showLyrics;
                  if (_showLyrics) { _showQueue = false; ctrl.loadLyricsForCurrent(); }
                });
              },
            ),
            _bottomBtn(
              child: Icon(Icons.tune_rounded, color: ctrl.sleepMode != 'off' || ctrl.eqPreset != 'normal' || ctrl.crossfadeSec > 0 ? p.c2 : Colors.white70, size: 22),
              onTap: () { ctrl.haptic(); _openQuickSettings(); },
            ),
            _bottomBtn(
              child: Icon(Icons.notes_rounded, color: _showQueue ? p.c2 : Colors.white70, size: 23),
              onTap: () {
                ctrl.haptic();
                setState(() {
                  _showQueue = !_showQueue;
                  if (_showQueue) _showLyrics = false;
                });
              },
            ),
            _bottomBtn(
              child: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 22),
              onTap: () { ctrl.haptic(); widget.onOpenTrackMenu?.call(t); },
            ),
          ],
        ),
      );

  Widget _bottomBtn({required Widget child, required VoidCallback onTap}) => TapScale(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: child),
      );

  // Live PageView Cover Carousel showing real neighbor album covers when swiping!
  Widget _buildCoverCarousel(ElysionController ctrl, double sz) {
    final rx = ctrl.parallaxEnabled ? _tiltY * 0.08 : 0.0;
    final ry = ctrl.parallaxEnabled ? -_tiltX * 0.08 : 0.0;

    return SizedBox(
      height: sz + 24,
      child: PageView.builder(
        controller: _coverPager,
        physics: ctrl.swipeCoverEnabled ? const BouncingScrollPhysics() : const NeverScrollableScrollPhysics(),
        itemCount: ctrl.queue.length,
        onPageChanged: (idx) {
          if (_syncingPager || idx == ctrl.currentIndex) return;
          ctrl.haptic();
          ctrl.playFromList(ctrl.queue, idx, source: ctrl.queueSource);
        },
        itemBuilder: (_, idx) {
          final item = ctrl.queue[idx];
          final isCur = idx == ctrl.currentIndex;
          return Center(
            child: GestureDetector(
              onDoubleTap: isCur ? () => _triggerDoubleTapLike(item) : null,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(isCur ? rx : 0.0)
                      ..rotateY(isCur ? ry : 0.0)
                      ..scale(isCur ? 1.0 : 0.90),
                    transformAlignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: cAlpha(Colors.black, 0.45), blurRadius: 32, offset: const Offset(0, 16))],
                    ),
                    child: ElysionImage(url: item.coverUrl, width: sz, height: sz, radius: 24),
                  ),
                  if (isCur && _showHeartBurst)
                    AnimatedBuilder(
                      animation: _heartAnim,
                      builder: (_, __) {
                        final sc = Curves.easeOutBack.transform((_heartAnim.value * 1.5).clamp(0.0, 1.0));
                        final op = (1.0 - (_heartAnim.value > 0.55 ? (_heartAnim.value - 0.55) / 0.45 : 0.0)).clamp(0.0, 1.0);
                        return Opacity(
                          opacity: op,
                          child: Transform.scale(scale: 0.5 + sc * 0.7, child: const Icon(Icons.favorite_rounded, color: Color(0xFFEC4899), size: 96)),
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // 1:1 Web v3.2 Lyrics View: compact top bar + rock-solid GlobalKey ensureVisible auto-scroll + Quote Card button!
  Widget _buildLyricsView(ElysionController ctrl, Track t, ElysionPalette p) {
    final ly = ctrl.currentLyrics;
    final offStr = t.lyricOffset == 0 ? '0.0с' : '${t.lyricOffset > 0 ? '+' : ''}${t.lyricOffset.toStringAsFixed(1)}с';

    final topBar = Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 18, 8),
      child: Row(
        children: [
          ElysionCover(url: t.coverUrl, size: 42, radius: 10),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Compact sync offset pill matching Web v3.2 (- 0.0с +)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: cAlpha(Colors.white, 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cAlpha(Colors.white, 0.14)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => ctrl.nudgeLyricOffset(-0.5),
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text('−', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800))),
                ),
                Text(offStr, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                GestureDetector(
                  onTap: () => ctrl.nudgeLyricOffset(0.5),
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text('+', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800))),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (ly != null && !ly.isEmpty)
            TapScale(
              onTap: () {
                final lines = ly.synced.isNotEmpty
                    ? ly.synced.map((l) => l.text).toList()
                    : ly.plain.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => QuoteCardScreen(track: t, lines: lines, colors4: ctrl.coverColors4),
                ));
              },
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.10)),
                child: const Icon(Icons.format_quote_rounded, color: Colors.white, size: 18),
              ),
            ),
          const SizedBox(width: 6),
          TapScale(
            onTap: () => setState(() => _showLyrics = false),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.10)),
              child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );

    if (ctrl.lyricsLoading) {
      return Column(children: [topBar, const Expanded(child: Center(child: Text('Ищу синхронизированный текст...', style: TextStyle(color: Colors.white60, fontSize: 14))))]);
    }
    if (ly == null || ly.isEmpty) {
      return Column(children: [topBar, const Expanded(child: Center(child: Text('Текст песни не найден', style: TextStyle(color: Colors.white54, fontSize: 15))))]);
    }
    if (ly.synced.isEmpty) {
      return Column(
        children: [
          topBar,
          Expanded(
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent], stops: [0.0, 0.08, 0.90, 1.0]).createShader(rect),
              blendMode: BlendMode.dstIn,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 20, 26, 40),
                child: Text(ly.plain, style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.55, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      );
    }

    if (_lineKeys.length != ly.synced.length) {
      _lineKeys = List.generate(ly.synced.length, (_) => GlobalKey());
    }

    return Column(
      children: [
        topBar,
        Expanded(
          child: StreamBuilder<Duration>(
            stream: ctrl.player.positionStream,
            builder: (_, snap) {
              final rawPos = snap.data ?? Duration.zero;
              final adjMs = rawPos.inMilliseconds + (t.lyricOffset * 1000).round();
              int active = 0;
              for (int i = 0; i < ly.synced.length; i++) {
                if (adjMs >= ly.synced[i].time.inMilliseconds) active = i;
              }
              if (active != _lastActiveLine) {
                _lastActiveLine = active;
                final sinceManual = DateTime.now().difference(_lastManualScroll).inMilliseconds;
                if (!_manualLyricsScroll && sinceManual > 3000) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || active >= _lineKeys.length) return;
                    final ctx = _lineKeys[active].currentContext;
                    if (ctx != null) {
                      Scrollable.ensureVisible(
                        ctx,
                        alignment: 0.36,
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  });
                }
              }

              return NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n is ScrollStartNotification && n.dragDetails != null) {
                    _manualLyricsScroll = true;
                  } else if (n is ScrollEndNotification && _manualLyricsScroll) {
                    _manualLyricsScroll = false;
                    _lastManualScroll = DateTime.now();
                  }
                  return false;
                },
                child: ShaderMask(
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                    stops: [0.0, 0.12, 0.86, 1.0],
                  ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: SingleChildScrollView(
                    controller: _lyricsScroll,
                    padding: const EdgeInsets.fromLTRB(26, 48, 26, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(ly.synced.length, (i) {
                        final line = ly.synced[i];
                        final isAct = i == active;
                        return GestureDetector(
                          key: _lineKeys[i],
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            ctrl.haptic();
                            ctrl.seek(line.time);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 240),
                              opacity: isAct ? 1.0 : 0.36,
                              child: Text(
                                line.text,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: isAct ? FontWeight.w800 : FontWeight.w600,
                                  height: 1.32,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQueueView(ElysionController ctrl, ElysionPalette p) {
    return Column(
      key: const ValueKey('queue'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Row(
            children: [
              const Text('Очередь', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              const Spacer(),
              TapScale(
                onTap: () { ctrl.haptic(); ctrl.setInfiniteWave(!ctrl.infiniteWave); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: ctrl.infiniteWave ? cAlpha(p.c2, 0.25) : cAlpha(Colors.white, 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: ctrl.infiniteWave ? p.c2 : cAlpha(Colors.white, 0.14)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.all_inclusive_rounded, color: ctrl.infiniteWave ? p.c2 : Colors.white60, size: 15),
                      const SizedBox(width: 6),
                      const Text('Бесконечная волна', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            itemCount: ctrl.queue.length,
            onReorder: ctrl.reorderQueue,
            proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: child),
            itemBuilder: (_, i) {
              final item = ctrl.queue[i];
              final isCur = i == ctrl.currentIndex;
              return ListTile(
                key: ValueKey('q_${item.id}_$i'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                leading: ElysionCover(url: item.coverUrl, size: 46, radius: 10),
                title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isCur ? p.c2 : Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                subtitle: Text(item.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                trailing: const Icon(Icons.drag_handle_rounded, color: Colors.white38, size: 20),
                onTap: () => ctrl.playFromList(ctrl.queue, i, source: ctrl.queueSource),
              );
            },
          ),
        ),
      ],
    );
  }
}
