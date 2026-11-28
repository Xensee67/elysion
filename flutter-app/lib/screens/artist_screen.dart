import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';

class ArtistScreen extends StatefulWidget {
  final ElysionController ctrl;
  final String artistName;
  final void Function(Track t)? onOpenTrackMenu;

  const ArtistScreen({super.key, required this.ctrl, required this.artistName, this.onOpenTrackMenu});

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  @override
  void initState() {
    super.initState();
    widget.ctrl.ensureArtistPhoto(widget.artistName);
  }

  String _formatDuration(int sec) {
    if (sec <= 0) return '0 мин';
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0) return '$h ч $m мин';
    return '$m мин';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final p = ctrl.palette;
        final user = ctrl.currentUser ?? 'he';
        final lower = widget.artistName.toLowerCase();
        final tracks = ctrl.allTracks.where((t) => t.artistsList.any((a) => a.toLowerCase() == lower)).toList();
        tracks.sort((a, b) => (ctrl.playCounts[b.id] ?? 0).compareTo(ctrl.playCounts[a.id] ?? 0));

        final photoUrl = ctrl.artistPhotoCache[widget.artistName] ??
            tracks.firstWhere((t) => t.coverUrl.isNotEmpty, orElse: () => tracks.isNotEmpty ? tracks.first : Track(id: '0', title: '', artist: widget.artistName, sourceRef: '', addedBy: 'he', likedHe: false, likedShe: false, duration: 0)).coverUrl;
        final sec = ctrl.myProfile?.artistSec[widget.artistName] ?? 0;
        final matches = tracks.where((t) => t.isMatch).length;

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 310,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (photoUrl.isNotEmpty)
                          ElysionImage(url: photoUrl, fit: BoxFit.cover)
                        else
                          Container(color: const Color(0xFF14101A)),
                        // Seamless multi-stop fade into dark background (Web v3.2 1:1)
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                cAlpha(Colors.black, 0.32),
                                cAlpha(Colors.black, 0.12),
                                cAlpha(kBgDark, 0.55),
                                cAlpha(kBgDark, 0.92),
                                kBgDark,
                              ],
                              stops: const [0.0, 0.30, 0.65, 0.88, 1.0],
                            ),
                          ),
                        ),
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: TapScale(
                                onTap: () => Navigator.of(context).pop(),
                                child: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: cAlpha(Colors.black, 0.48),
                                    border: Border.all(color: cAlpha(Colors.white, 0.16)),
                                  ),
                                  child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 18,
                          right: 18,
                          bottom: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('ИСПОЛНИТЕЛЬ', style: TextStyle(color: Colors.white60, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(widget.artistName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, height: 1.05)),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _pill('${tracks.length} треков'),
                                  _pill(_formatDuration(sec)),
                                  _pill('$matches совп.'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3-Button Action Row (Web v3.2 1:1: ▶ Слушать | 🔀 | ✦ Микс)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: TapScale(
                            onTap: () {
                              if (tracks.isEmpty) return;
                              ctrl.haptic();
                              ctrl.playFromList(tracks, 0, source: widget.artistName);
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24),
                                  SizedBox(width: 6),
                                  Text('Слушать', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        TapScale(
                          onTap: () {
                            if (tracks.isEmpty) return;
                            ctrl.haptic();
                            final shuffled = List<Track>.from(tracks)..shuffle();
                            ctrl.playFromList(shuffled, 0, source: '${widget.artistName} · Вперемешку');
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cAlpha(Colors.white, 0.09),
                              border: Border.all(color: cAlpha(Colors.white, 0.14)),
                            ),
                            child: const Icon(Icons.shuffle_rounded, color: Colors.white, size: 21),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: TapScale(
                            onTap: () {
                              if (tracks.isEmpty) return;
                              ctrl.haptic();
                              ctrl.startWave(seedTrack: tracks.first);
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: cAlpha(Colors.white, 0.09),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: cAlpha(Colors.white, 0.14)),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('✦', style: TextStyle(color: Colors.white, fontSize: 16)),
                                  SizedBox(width: 6),
                                  Text('Микс', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 0, 18, 10),
                    child: Text('Топ треков', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((_, i) {
                      final t = tracks[i];
                      final playing = ctrl.currentTrack?.id == t.id;
                      final plays = ctrl.playCounts[t.id] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TapScale(
                          onTap: () => ctrl.playFromList(tracks, i, source: widget.artistName),
                          child: GlassCard(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            radius: 18,
                            borderColor: playing ? cAlpha(p.c2, 0.55) : null,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: Text('${i + 1}', textAlign: TextAlign.center, style: TextStyle(color: i < 3 ? p.c2 : Colors.white54, fontWeight: FontWeight.w800, fontSize: 14)),
                                ),
                                const SizedBox(width: 8),
                                ElysionCover(url: t.coverUrl, size: 48, radius: 11),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: playing ? p.c2 : Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                                      const SizedBox(height: 2),
                                      Text(plays > 0 ? '$plays просл.' : t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => ctrl.toggleLike(t),
                                  icon: Icon(t.isLikedBy(user) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: t.isLikedBy(user) ? const Color(0xFFEC4899) : Colors.white38, size: 20),
                                ),
                                if (widget.onOpenTrackMenu != null)
                                  IconButton(
                                    onPressed: () => widget.onOpenTrackMenu!(t),
                                    icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 19),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }, childCount: tracks.length),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pill(String txt) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: cAlpha(Colors.white, 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cAlpha(Colors.white, 0.12)),
        ),
        child: Text(txt, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}
