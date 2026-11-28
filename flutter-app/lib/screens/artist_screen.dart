import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';

class ArtistScreen extends StatelessWidget {
  final ElysionController ctrl;
  final String artistName;
  final void Function(Track t)? onOpenTrackMenu;

  const ArtistScreen({super.key, required this.ctrl, required this.artistName, this.onOpenTrackMenu});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final user = ctrl.currentUser ?? 'he';
        final lower = artistName.toLowerCase();
        final tracks = ctrl.allTracks.where((t) => t.artistsList.any((a) => a.toLowerCase() == lower)).toList();
        final cover = tracks.firstWhere((t) => t.coverUrl.isNotEmpty, orElse: () => tracks.isNotEmpty ? tracks.first : Track(id: '0', title: '', artist: artistName, sourceRef: '', addedBy: 'he', likedHe: false, likedShe: false, duration: 0)).coverUrl;
        final mins = ((ctrl.myProfile?.artistSec[artistName] ?? 0) / 60).round();

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  Row(
                    children: [
                      TapScale(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.08), border: Border.all(color: cAlpha(Colors.white, 0.12))),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: ElysionAvatar(url: cover, fallbackLetter: artistName.isNotEmpty ? artistName[0] : 'A', size: 112, borderColor: p.c2, borderWidth: 2),
                  ),
                  const SizedBox(height: 14),
                  Center(child: Text(artistName, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800))),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      '${tracks.length} треков в коллекции${mins > 0 ? ' · $mins мин прослушано' : ''}',
                      style: const TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (tracks.isNotEmpty)
                    Center(
                      child: TapScale(
                        onTap: () { ctrl.haptic(); ctrl.playFromList(tracks, 0, source: artistName); },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [p.c1, p.c2]),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                              SizedBox(width: 6),
                              Text('Слушать всё', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  ...tracks.asMap().entries.map((entry) {
                    final i = entry.key;
                    final t = entry.value;
                    final playing = ctrl.currentTrack?.id == t.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TapScale(
                        onTap: () => ctrl.playFromList(tracks, i, source: artistName),
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          radius: 18,
                          borderColor: playing ? cAlpha(p.c2, 0.55) : null,
                          child: Row(
                            children: [
                              ElysionCover(url: t.coverUrl, size: 48, radius: 11),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: playing ? p.c2 : Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                                    Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => ctrl.toggleLike(t),
                                icon: Icon(t.isLikedBy(user) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: t.isLikedBy(user) ? const Color(0xFFEC4899) : Colors.white38, size: 20),
                              ),
                              if (onOpenTrackMenu != null)
                                IconButton(
                                  onPressed: () => onOpenTrackMenu!(t),
                                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 19),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
