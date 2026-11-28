import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import 'playlist_screen.dart';

class CoupleHubScreen extends StatelessWidget {
  final ElysionController ctrl;
  final VoidCallback? onBack;
  const CoupleHubScreen({super.key, required this.ctrl, this.onBack});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final roma = ctrl.profiles['he'];
        final masha = ctrl.profiles['she'];
        final matches = ctrl.matchedTracks;
        final totalTracks = ctrl.allTracks.length;
        final totalPlays = (roma?.totalPlays ?? 0) + (masha?.totalPlays ?? 0);
        final compat = totalTracks > 0 ? ((matches.length / totalTracks) * 100).round() : 0;
        final notes = ctrl.allTracks.where((t) => (t.noteText ?? '').trim().isNotEmpty).toList();

        final badges = [
          ('На одной волне', 'Первые 3 общих совпадения по лайкам', Icons.favorite_border_rounded, matches.length.clamp(0, 3), 3),
          ('Своя коллекция', 'Собрать 50 треков в библиотеке', Icons.album_outlined, totalTracks.clamp(0, 50), 50),
          ('В наушниках', '25 прослушиваний вдвоём', Icons.headphones_rounded, totalPlays.clamp(0, 25), 25),
          ('Slowed-эстеты', 'Включить режим Slowed', Icons.nightlight_round, ctrl.usedSlowed ? 1 : 0, 1),
          ('Live Jam', 'Запустить совместное прослушивание', Icons.podcasts_rounded, ctrl.usedJam ? 1 : 0, 1),
          ('Наши моменты', 'Оставить заметку на треке', Icons.auto_awesome_rounded, notes.isNotEmpty ? 1 : 0, 1),
        ];
        final unlocked = badges.where((b) => b.$4 >= b.$5).length;

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 180),
                children: [
                  Row(
                    children: [
                      TapScale(
                        onTap: () => onBack != null ? onBack!() : Navigator.of(context).pop(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.08), border: Border.all(color: cAlpha(Colors.white, 0.12))),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Мы вдвоём', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                          Text('Рома × Маша', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Stats Card
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ваша статистика и бейджи', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                                  SizedBox(height: 2),
                                  Text('Общие треки и совпадения вкусов', style: TextStyle(color: Colors.white54, fontSize: 12)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: cAlpha(Colors.white, 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: cAlpha(Colors.white, 0.12)),
                              ),
                              child: Column(
                                children: [
                                  const Text('БЕЙДЖИ', style: TextStyle(color: Colors.white54, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1)),
                                  Text('$unlocked / ${badges.length}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 2.15,
                          children: [
                            _metricBox('Треков', '$totalTracks'),
                            _metricBox('Совпадений', '${matches.length}'),
                            _metricBox('Прослушиваний', '$totalPlays'),
                            _metricBox('Совместимость', '$compat%'),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Wrapped Launcher Card
                  TapScale(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoupleWrappedScreen(ctrl: ctrl))),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [cAlpha(p.c1, 0.42), cAlpha(p.c2, 0.28)]),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: cAlpha(p.c2, 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ELYSION WRAPPED', style: TextStyle(color: Colors.white70, fontSize: 10.5, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
                                SizedBox(height: 4),
                                Text('Итоги вашей пары', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                                SizedBox(height: 3),
                                Text('Сторис: минуты, Топ-5 артистов и карточка пары', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.18)),
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text('Наши моменты', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (notes.isEmpty)
                    GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: const Text('Нажми на любом треке → «Оставить заметку», чтобы сохранить ваш момент', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 13)),
                    )
                  else
                    ...notes.map((t) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TapScale(
                            onTap: () => ctrl.playFromList(ctrl.allTracks, ctrl.allTracks.indexOf(t), source: 'Наши моменты'),
                            child: GlassCard(
                              padding: const EdgeInsets.all(12),
                              radius: 18,
                              child: Row(
                                children: [
                                  ElysionCover(url: t.coverUrl, size: 46, radius: 10),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                                        const SizedBox(height: 2),
                                        Text('«${t.noteText}»', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.c2, fontSize: 12.5, fontStyle: FontStyle.italic)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )),

                  const SizedBox(height: 20),
                  const Text('Коллекция бейджей пары', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  ...badges.map((b) {
                    final done = b.$4 >= b.$5;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        radius: 20,
                        borderColor: done ? cAlpha(p.c2, 0.35) : null,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: done ? cAlpha(p.c2, 0.22) : cAlpha(Colors.white, 0.06),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(b.$3, color: done ? p.c2 : Colors.white38, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.$1, style: TextStyle(color: done ? Colors.white : Colors.white60, fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  const SizedBox(height: 2),
                                  Text(b.$2, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                ],
                              ),
                            ),
                            Text('${b.$4} / ${b.$5}', style: TextStyle(color: done ? Colors.white : Colors.white54, fontWeight: FontWeight.w800, fontSize: 13)),
                          ],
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

  Widget _metricBox(String label, String val) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: cAlpha(Colors.white, 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cAlpha(Colors.white, 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 2),
            Text(val, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          ],
        ),
      );
}

class CoupleWrappedScreen extends StatefulWidget {
  final ElysionController ctrl;
  const CoupleWrappedScreen({super.key, required this.ctrl});

  @override
  State<CoupleWrappedScreen> createState() => _CoupleWrappedScreenState();
}

class _CoupleWrappedScreenState extends State<CoupleWrappedScreen> {
  final PageController _pc = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final p = ctrl.palette;
    final matches = ctrl.matchedTracks;
    final roma = ctrl.profiles['he'];
    final masha = ctrl.profiles['she'];
    final topArtists = ctrl.topArtists.take(3).toList();
    final totalHours = ctrl.listeningHoursFor(roma) + ctrl.listeningHoursFor(masha);

    final slides = <Widget>[
      _slide(
        title: 'Мы вдвоём',
        big: '${matches.length}',
        sub: 'общих любимых треков в Elysion',
        p: p,
        extra: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElysionAvatar(url: roma?.avatarUrl, fallbackLetter: 'Р', size: 68, borderColor: p.c1, borderWidth: 2),
            const SizedBox(width: 16),
            Icon(Icons.favorite_rounded, color: p.c2, size: 28),
            const SizedBox(width: 16),
            ElysionAvatar(url: masha?.avatarUrl, fallbackLetter: 'М', size: 68, borderColor: p.c2, borderWidth: 2),
          ],
        ),
      ),
      _slide(
        title: 'Ваша коллекция',
        big: '${ctrl.allTracks.length}',
        sub: 'треков собрано вместе · ~$totalHours ч звучания',
        p: p,
      ),
      _slide(
        title: 'Топ-3 артиста',
        big: topArtists.isNotEmpty ? topArtists.first.name : 'Elysion',
        sub: topArtists.map((a) => '${a.name} (${a.trackCount})').join(' · '),
        p: p,
      ),
      _slide(
        title: 'Открытия от ${ctrl.partnerGenitive}',
        big: '${ctrl.partnerDiscoveryTracks.length}',
        sub: 'треков, которые любит ${ctrl.partnerName}, но ты ещё не лайкнул',
        p: p,
      ),
      _slide(
        title: 'Общий микс',
        big: '✦',
        sub: 'Запусти все ваши совпадения в одно касание',
        p: p,
        extra: TapScale(
          onTap: () {
            if (matches.isNotEmpty) {
              ctrl.playFromList(matches, 0, source: 'Наши совпадения');
              Navigator.of(context).pop();
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            decoration: BoxDecoration(gradient: LinearGradient(colors: [p.c1, p.c2]), borderRadius: BorderRadius.circular(24)),
            child: const Text('Включить микс совпадений', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: kBgDark,
      body: AmbientBackdrop(
        c1: p.c1,
        c2: p.c2,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    ...List.generate(
                      slides.length,
                      (i) => Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          height: 3.5,
                          decoration: BoxDecoration(
                            color: i <= _page ? Colors.white : cAlpha(Colors.white, 0.22),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pc,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: slides,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slide({required String title, required String big, required String sub, required ElysionPalette p, Widget? extra}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title.toUpperCase(), style: TextStyle(color: p.c2, fontSize: 13, letterSpacing: 2.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 22),
          Text(big, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15.5, height: 1.45)),
          if (extra != null) ...[const SizedBox(height: 30), extra],
        ],
      ),
    );
  }
}

class PartnerProfileScreen extends StatelessWidget {
  final ElysionController ctrl;
  final VoidCallback? onBack;
  final void Function(Track t)? onOpenTrackMenu;
  final void Function(String title, List<Track> tracks)? onOpenTrackList;
  final void Function(String artistName)? onOpenArtist;
  final VoidCallback? onOpenCouple;
  const PartnerProfileScreen({super.key, required this.ctrl, this.onBack, this.onOpenTrackMenu, this.onOpenTrackList, this.onOpenArtist, this.onOpenCouple});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final partner = ctrl.partnerProfile;
        final pName = ctrl.partnerName;
        final pGen = ctrl.partnerGenitive;
        final likes = ctrl.partnerLikedTracks;
        final pinned = partner?.pinnedTrackId != null
            ? ctrl.allTracks.cast<Track?>().firstWhere((t) => t?.id == partner!.pinnedTrackId, orElse: () => null)
            : null;
        final hours = ctrl.listeningHoursFor(partner);

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 185),
              children: [
                SizedBox(
                  height: 250,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((partner?.bannerUrl ?? '').isNotEmpty)
                        ElysionImage(url: partner!.bannerUrl, fit: BoxFit.cover)
                      else
                        Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [cAlpha(p.c1, 0.45), cAlpha(p.c2, 0.25), Colors.transparent], begin: Alignment.topLeft, end: Alignment.bottomCenter))),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [cAlpha(Colors.black, 0.30), Colors.transparent, cAlpha(kBgDark, 0.65), Colors.transparent],
                            stops: const [0.0, 0.35, 0.85, 1.0],
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: TapScale(
                              onTap: () => onBack != null ? onBack!() : Navigator.of(context).pop(),
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.black, 0.45), border: Border.all(color: cAlpha(Colors.white, 0.16))),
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
                        child: Row(
                          children: [
                            ElysionAvatar(url: partner?.avatarUrl, fallbackLetter: pName[0], size: 78, borderColor: p.c2, borderWidth: 2.2),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(pName, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                                  if ((partner?.statusText ?? '').isNotEmpty)
                                    Text(partner!.statusText, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _statPill('${likes.length} лайков'),
                          const SizedBox(width: 8),
                          _statPill('$hours ч в Elysion'),
                          const SizedBox(width: 8),
                          _statPill('${ctrl.matchedTracks.length} совп.'),
                        ],
                      ),
                      if (pinned != null) ...[
                        const SizedBox(height: 16),
                        TapScale(
                          onTap: () => ctrl.playFromList(ctrl.allTracks, ctrl.allTracks.indexOf(pinned), source: 'Закреплённый · $pName'),
                          child: GlassCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ElysionCover(url: pinned.coverUrl, size: 54, radius: 12),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('✦ ЗАКРЕПЛЁННЫЙ ТРЕК', style: TextStyle(color: p.c2, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.9)),
                                      const SizedBox(height: 2),
                                      Text(pinned.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                                      Text(pinned.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 22),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TapScale(
                              onTap: () => onOpenTrackList != null ? onOpenTrackList!('Лайки $pGen', likes) : Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Лайки $pGen', tracks: likes, onOpenTrackMenu: onOpenTrackMenu))),
                              child: GlassCard(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Лайки $pGen', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                                    const SizedBox(height: 4),
                                    Text('${likes.length} треков', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TapScale(
                              onTap: () => onOpenCouple != null ? onOpenCouple!() : Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoupleHubScreen(ctrl: ctrl))),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(gradient: LinearGradient(colors: [p.c1, p.c2]), borderRadius: BorderRadius.circular(22)),
                                child: const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Мы вдвоём', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                                    SizedBox(height: 4),
                                    Text('Бейджи и Итоги ✦', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text('Любимые исполнители $pGen', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: ctrl.topArtists.take(8).length,
                          separatorBuilder: (_, __) => const SizedBox(width: 14),
                          itemBuilder: (_, i) {
                            final a = ctrl.topArtists[i];
                            return TapScale(
                              onTap: () => onOpenArtist?.call(a.name),
                              child: SizedBox(
                                width: 82,
                                child: Column(
                                  children: [
                                    ElysionAvatar(url: a.coverUrl, fallbackLetter: a.name[0], size: 74, borderColor: cAlpha(p.c2, 0.5)),
                                    const SizedBox(height: 6),
                                    Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statPill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: cAlpha(Colors.white, 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cAlpha(Colors.white, 0.12)),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}
