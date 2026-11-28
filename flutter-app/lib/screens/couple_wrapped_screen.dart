import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import 'player_screen.dart';

class CoupleScreen extends StatelessWidget {
  final ElysionAppController ctrl;
  const CoupleScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final matches = ctrl.getSmartPlaylist('matches');
    final total = ctrl.tracks.length;
    final compat = total > 0 ? ((matches.length / total) * 100 * 2.5).clamp(12, 99).round() : 0;
    final notes = ctrl.tracks.where((t) => (t.noteText ?? '').isNotEmpty).toList();

    return Scaffold(
      backgroundColor: kBgDark,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: const Text('Мы вдвоём · Рома × Маша', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              _statBox('Треков', '$total', Colors.white),
              _statBox('Совпадений', '${matches.length}', ctrl.palette.c2),
              _statBox('Совместимость', '$compat%', ctrl.palette.c1),
              _statBox('Заметок', '${notes.length}', Colors.white70),
            ],
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Wrapped2Screen(ctrl: ctrl))),
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [cAlpha(ctrl.palette.c1, 0.55), cAlpha(ctrl.palette.c2, 0.45)]),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: cAlpha(Colors.white, 0.18)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ELYSION WRAPPED 2.0', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.8, color: cAlpha(Colors.white, 0.8))),
                        const SizedBox(height: 4),
                        const Text('Итоги вашей пары', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('5 слайдов + микс итогов в 1 тап', style: TextStyle(fontSize: 12, color: cAlpha(Colors.white, 0.72))),
                      ],
                    ),
                  ),
                  const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 42),
                ],
              ),
            ),
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Text('Наши моменты', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 10),
            for (final t in notes)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kCardGlass, borderRadius: BorderRadius.circular(20), border: Border.all(color: kCardBorder)),
                child: Row(
                  children: [
                    TrackCover(url: t.coverUrl, size: 46, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                          Text('«${t.noteText}»', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: cAlpha(Colors.white, 0.75))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String label, String val, Color col) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCardGlass, borderRadius: BorderRadius.circular(20), border: Border.all(color: kCardBorder)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: cAlpha(Colors.white, 0.55))),
            const SizedBox(height: 4),
            Text(val, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: col)),
          ],
        ),
      );
}

class Wrapped2Screen extends StatefulWidget {
  final ElysionAppController ctrl;
  const Wrapped2Screen({super.key, required this.ctrl});

  @override
  State<Wrapped2Screen> createState() => _Wrapped2ScreenState();
}

class _Wrapped2ScreenState extends State<Wrapped2Screen> {
  int _idx = 0;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final matches = ctrl.getSmartPlaylist('matches');
    final compat = ctrl.tracks.isNotEmpty ? ((matches.length / ctrl.tracks.length) * 100 * 2.5).clamp(12, 99).round() : 0;
    final topHe = ctrl.getArtistsSummary('he').take(5).toList();
    final topShe = ctrl.getArtistsSummary('she').take(5).toList();
    final topTracks = (List<Track>.from(ctrl.tracks)..sort((a, b) => (b.isMatch ? 3 : 0).compareTo(a.isMatch ? 3 : 0))).take(5).toList();
    final heroTrack = matches.isNotEmpty ? matches.first : (ctrl.tracks.isNotEmpty ? ctrl.tracks.first : null);

    final slides = <Widget>[
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('ИТОГИ 2.0 · ВАША ВСЕЛЕННАЯ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: ctrl.palette.c2)),
          const SizedBox(height: 16),
          Text('${ctrl.tracks.length}', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: Colors.white)),
          Text('треков в общей коллекции Elysion', style: TextStyle(fontSize: 14, color: cAlpha(Colors.white, 0.7))),
          const SizedBox(height: 28),
          Text('$compat%', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: ctrl.palette.c2)),
          Text('совместимость вкусов', style: TextStyle(fontSize: 13, color: cAlpha(Colors.white, 0.6))),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ТОП-5 АРТИСТОВ ПАРЫ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: ctrl.palette.c1)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _artistCol('Рома', topHe, const Color(0xFFC084FC))),
              const SizedBox(width: 12),
              Expanded(child: _artistCol('Маша', topShe, const Color(0xFFF472B6))),
            ],
          ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ТОП-5 ЛЮБИМЫХ ТРЕКОВ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: ctrl.palette.c2)),
          const SizedBox(height: 16),
          for (int i = 0; i < topTracks.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white54))),
                  TrackCover(url: topTracks[i].coverUrl, size: 42, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(topTracks[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 13)),
                        Text(topTracks[i].artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cAlpha(Colors.white, 0.55), fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('ГЛАВНЫЙ ТРЕК ПАРЫ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: ctrl.palette.c2)),
          const SizedBox(height: 18),
          if (heroTrack != null) ...[
            TrackCover(url: heroTrack.coverUrl, size: 170, radius: 28),
            const SizedBox(height: 18),
            Text(heroTrack.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            Text(heroTrack.artist, style: TextStyle(fontSize: 14, color: cAlpha(Colors.white, 0.65))),
          ],
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('ВАШ САУНДТРЕК ГОТОВ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: ctrl.palette.c2)),
          const SizedBox(height: 12),
          const Text('Микс итогов Ромы × Маши', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ctrl.palette.c2,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
              shape: const StadiumBorder(),
            ),
            onPressed: topTracks.isEmpty
                ? null
                : () {
                    Navigator.of(context).pop();
                    ctrl.playTrack(topTracks.first, customQueue: [...matches, ...ctrl.tracks].take(30).toList(), contextLabel: 'Микс итогов');
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FullPlayerSheet(ctrl: ctrl)));
                  },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Запустить микс итогов', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF100722),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: List.generate(
                  slides.length,
                  (i) => Expanded(
                    child: Container(
                      height: 3.5,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(color: i <= _idx ? Colors.white : cAlpha(Colors.white, 0.2), borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white70))),
              Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: KeyedSubtree(key: ValueKey(_idx), child: slides[_idx]))),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(onPressed: _idx > 0 ? () => setState(() => _idx--) : null, child: const Text('Назад')),
                  if (_idx < slides.length - 1)
                    ElevatedButton(onPressed: () => setState(() => _idx++), child: const Text('Дальше'))
                  else
                    ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Готово')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _artistCol(String title, List<ArtistSummary> list, Color col) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCardGlass, borderRadius: BorderRadius.circular(20), border: Border.all(color: kCardBorder)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: col)),
            const SizedBox(height: 10),
            for (int i = 0; i < list.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${i + 1}. ${list[i].name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
          ],
        ),
      );
}
