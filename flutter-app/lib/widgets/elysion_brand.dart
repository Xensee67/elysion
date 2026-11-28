import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../screens/artist_screen.dart';
import '../screens/player_screen.dart';

class TrackCover extends StatelessWidget {
  final String url;
  final double size;
  final double radius;
  const TrackCover({super.key, required this.url, this.size = 48, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: const Color(0x18FFFFFF)),
                errorWidget: (_, __, ___) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF3B1D60), Color(0xFF1A1033)]),
        ),
        child: Icon(Icons.music_note_rounded, color: cAlpha(Colors.white, 0.4), size: size * 0.45),
      );
}

void showTrackOptionsSheet(BuildContext context, ElysionAppController ctrl, Track track) {
  final noteCtrl = TextEditingController(text: track.noteText ?? '');
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF120B24),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: cAlpha(Colors.white, 0.2), borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 14),
            Row(
              children: [
                TrackCover(url: track.coverUrl, size: 48, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cAlpha(Colors.white, 0.6))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _sheetAction(Icons.waves_rounded, 'Запустить волну по треку', () {
              Navigator.of(ctx).pop();
              ctrl.launchWaveByTrack(track);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => FullPlayerSheet(ctrl: ctrl)));
            }),
            _sheetAction(Icons.push_pin_rounded, 'Закрепить в профиле', () {
              Navigator.of(ctx).pop();
              ctrl.pinTrackToProfile(track);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Трек закреплён в профиле')));
            }),
            _sheetAction(Icons.person_search_rounded, 'Перейти к исполнителю', () {
              Navigator.of(ctx).pop();
              final first = track.artistsList.isNotEmpty ? track.artistsList.first : track.artist;
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(ctrl: ctrl, artistName: first)));
            }),
            _sheetAction(Icons.edit_note_rounded, 'Личная заметка к треку', () {
              Navigator.of(ctx).pop();
              showDialog(
                context: context,
                builder: (dCtx) => AlertDialog(
                  backgroundColor: const Color(0xFF160E2B),
                  title: const Text('Заметка к треку', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                  content: TextField(
                    controller: noteCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(hintText: 'Тёплое воспоминание...', hintStyle: TextStyle(color: cAlpha(Colors.white, 0.4))),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: const Text('Отмена')),
                    ElevatedButton(
                      onPressed: () {
                        ctrl.saveTrackNote(track, noteCtrl.text);
                        Navigator.of(dCtx).pop();
                      },
                      child: const Text('Сохранить'),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    ),
  );
}

Widget _sheetAction(IconData icon, String label, VoidCallback onTap) => ListTile(
      leading: Icon(icon, color: Colors.white70, size: 22),
      title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onTap: onTap,
    );

class TrackRowTile extends StatelessWidget {
  final Track track;
  final String activeUser;
  final bool isPlaying;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback? onMore;
  final int? rankNumber;

  const TrackRowTile({
    super.key,
    required this.track,
    required this.activeUser,
    required this.isPlaying,
    required this.accentColor,
    required this.onTap,
    required this.onLike,
    this.onMore,
    this.rankNumber,
  });

  @override
  Widget build(BuildContext context) {
    final liked = track.isLikedBy(activeUser);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isPlaying ? cAlpha(accentColor, 0.16) : const Color(0x0DFFFFFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: isPlaying ? cAlpha(accentColor, 0.45) : const Color(0x12FFFFFF)),
        ),
        child: Row(
          children: [
            if (rankNumber != null)
              SizedBox(
                width: 24,
                child: Text(
                  '$rankNumber',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: rankNumber == 1 ? accentColor : cAlpha(Colors.white, 0.45)),
                ),
              ),
            TrackCover(url: track.coverUrl, size: 46, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isPlaying ? accentColor : Colors.white)),
                  const SizedBox(height: 2),
                  Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cAlpha(Colors.white, 0.55))),
                ],
              ),
            ),
            IconButton(
              onPressed: onLike,
              icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 20, color: liked ? accentColor : cAlpha(Colors.white, 0.35)),
            ),
            if (onMore != null)
              IconButton(
                onPressed: onMore,
                icon: Icon(Icons.more_vert_rounded, size: 19, color: cAlpha(Colors.white, 0.42)),
              ),
          ],
        ),
      ),
    );
  }
}
