import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../services/api_service.dart';
import '../services/native_bridge.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';

class PlaylistScreen extends StatelessWidget {
  final ElysionController ctrl;
  final String title;
  final List<Track> tracks;
  final ElysionPlaylist? playlist;
  final void Function(Track t)? onOpenTrackMenu;

  const PlaylistScreen({
    super.key,
    required this.ctrl,
    required this.title,
    required this.tracks,
    this.playlist,
    this.onOpenTrackMenu,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final user = ctrl.currentUser ?? 'he';
        final mosaic = tracks.map((t) => t.coverUrl).where((u) => u.isNotEmpty).take(4).toList();

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    child: Row(
                      children: [
                        TapScale(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cAlpha(Colors.white, 0.08),
                              border: Border.all(color: cAlpha(Colors.white, 0.12)),
                            ),
                            child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                              Text('${tracks.length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        if (playlist != null)
                          IconButton(
                            tooltip: 'Сменить обложку',
                            onPressed: () async {
                              final b64 = await NativeBridge.pickImageBase64();
                              if (b64 != null) {
                                playlist!.coverUrl = b64;
                                await ElysionApi.updatePlaylistCover(playlist!.id, b64);
                                ctrl.refreshLibrary();
                              }
                            },
                            icon: const Icon(Icons.photo_library_outlined, color: Colors.white70),
                          ),
                        if (tracks.isNotEmpty)
                          TapScale(
                            onTap: () {
                              ctrl.haptic();
                              ctrl.playFromList(tracks, 0, source: title);
                            },
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [p.c1, p.c2])),
                              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (playlist != null && (playlist!.coverUrl ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: ElysionImage(url: playlist!.coverUrl, height: 150, width: double.infinity, radius: 22),
                    )
                  else if (mosaic.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: SizedBox(
                        height: 118,
                        child: PlaylistMosaicCard(
                          title: title,
                          subtitle: '${tracks.length} треков',
                          mosaicUrls: mosaic,
                          onTap: () { if (tracks.isNotEmpty) ctrl.playFromList(tracks, 0, source: title); },
                        ),
                      ),
                    ),
                  Expanded(
                    child: tracks.isEmpty
                        ? const Center(child: Text('Пока пусто', style: TextStyle(color: Colors.white54)))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
                            itemCount: tracks.length,
                            itemBuilder: (_, i) {
                              final t = tracks[i];
                              final playing = ctrl.currentTrack?.id == t.id;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TapScale(
                                  onTap: () => ctrl.playFromList(tracks, i, source: title),
                                  child: GlassCard(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    radius: 18,
                                    borderColor: playing ? cAlpha(p.c2, 0.55) : null,
                                    child: Row(
                                      children: [
                                        ElysionCover(url: t.coverUrl, size: 50, radius: 12),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: playing ? p.c2 : Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                                              const SizedBox(height: 2),
                                              Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => ctrl.toggleLike(t),
                                          icon: Icon(t.isLikedBy(user) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: t.isLikedBy(user) ? const Color(0xFFEC4899) : Colors.white38, size: 21),
                                        ),
                                        if (onOpenTrackMenu != null)
                                          IconButton(
                                            onPressed: () => onOpenTrackMenu!(t),
                                            icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 20),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
