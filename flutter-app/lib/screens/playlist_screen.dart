import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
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

  void _openPlaylistEditor(BuildContext context) {
    final pl = playlist;
    if (pl == null) return;
    final nameTc = TextEditingController(text: pl.name);
    final descTc = TextEditingController(text: pl.description);
    String? newCover = pl.coverUrl;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setS) => AlertDialog(
          backgroundColor: const Color(0xFF18121B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('Редактировать плейлист', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () async {
                    final raw = await NativeBridge.pickImageBase64();
                    if (raw == null || !context.mounted) return;
                    final cropped = await Navigator.of(context).push<String>(MaterialPageRoute(
                      builder: (_) => ImageCropScreen(dataUri: raw, title: 'Обложка плейлиста', aspectRatio: 1.0, circleMask: false),
                    ));
                    if (cropped != null) setS(() => newCover = cropped);
                  },
                  child: Container(
                    height: 110,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: cAlpha(Colors.white, 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cAlpha(Colors.white, 0.14)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: (newCover ?? '').isNotEmpty
                        ? ElysionImage(url: newCover, fit: BoxFit.cover)
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_outlined, color: Colors.white60, size: 28),
                              SizedBox(height: 4),
                              Text('Выбрать и обрезать обложку', style: TextStyle(color: Colors.white54, fontSize: 12)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameTc,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Название',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: cAlpha(Colors.white, 0.08),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descTc,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Описание',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: cAlpha(Colors.white, 0.08),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ctrl.updatePlaylistInfo(pl, name: nameTc.text, description: descTc.text, coverBase64: newCover);
              },
              child: Text('Сохранить', style: TextStyle(color: ctrl.palette.c2, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final user = ctrl.currentUser ?? 'he';
        final list = playlist != null ? ctrl.tracksForPlaylist(playlist!) : tracks;
        final displayTitle = playlist?.name ?? title;
        final mosaic = list.map((t) => t.coverUrl).where((u) => u.isNotEmpty).take(4).toList();
        final hasCover = (playlist?.coverUrl ?? '').trim().isNotEmpty;

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                    child: Row(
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
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                              Text('${list.length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        if (playlist != null)
                          IconButton(
                            tooltip: 'Редактировать плейлист',
                            onPressed: () => _openPlaylistEditor(context),
                            icon: const Icon(Icons.edit_outlined, color: Colors.white70, size: 21),
                          ),
                        if (list.isNotEmpty)
                          TapScale(
                            onTap: () {
                              ctrl.haptic();
                              ctrl.playFromList(list, 0, source: displayTitle);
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

                  // Clean cover banner WITHOUT duplicate text overlay
                  if (hasCover || mosaic.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: SizedBox(
                          height: 130,
                          width: double.infinity,
                          child: hasCover
                              ? ElysionImage(url: playlist!.coverUrl, fit: BoxFit.cover)
                              : (mosaic.length >= 4
                                  ? Row(
                                      children: mosaic.map((u) => Expanded(child: ElysionImage(url: u, height: 130, fit: BoxFit.cover))).toList(),
                                    )
                                  : ElysionImage(url: mosaic.first, fit: BoxFit.cover)),
                        ),
                      ),
                    ),

                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('Пока пусто', style: TextStyle(color: Colors.white54)))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final t = list[i];
                              final playing = ctrl.currentTrack?.id == t.id;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TapScale(
                                  onTap: () => ctrl.playFromList(list, i, source: displayTitle),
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
                                        if (playlist != null)
                                          IconButton(
                                            tooltip: 'Убрать из плейлиста',
                                            onPressed: () => ctrl.removeTrackFromPlaylist(playlist!, t.id),
                                            icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.white38, size: 19),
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
