import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import 'playlist_screen.dart';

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
    final totalHours = (((roma?.totalPlays ?? 0) + (masha?.totalPlays ?? 0)) * 3.1 / 60).round();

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
        title: 'Открытия от ${ctrl.partnerName}',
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
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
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
  final void Function(Track t)? onOpenTrackMenu;
  const PartnerProfileScreen({super.key, required this.ctrl, this.onOpenTrackMenu});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final p = ctrl.palette;
        final partner = ctrl.partnerProfile;
        final pName = ctrl.partnerName;
        final likes = ctrl.partnerLikedTracks;
        final pinned = partner?.pinnedTrackId != null
            ? ctrl.allTracks.cast<Track?>().firstWhere((t) => t?.id == partner!.pinnedTrackId, orElse: () => null)
            : null;
        final hours = ((partner?.totalPlays ?? 0) * 3.1 / 60).round();

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                SizedBox(
                  height: 250,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((partner?.bannerUrl ?? '').isNotEmpty)
                        ElysionImage(url: partner!.bannerUrl, fit: BoxFit.cover)
                      else
                        Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [cAlpha(p.c1, 0.55), cAlpha(p.c2, 0.35), kBgDark], begin: Alignment.topLeft, end: Alignment.bottomRight))),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [cAlpha(Colors.black, 0.35), Colors.transparent, kBgDark],
                            stops: const [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: TapScale(
                              onTap: () => Navigator.of(context).pop(),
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
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Лайки $pName', tracks: likes, onOpenTrackMenu: onOpenTrackMenu))),
                              child: GlassCard(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Лайки $pName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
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
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoupleWrappedScreen(ctrl: ctrl))),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [p.c1, p.c2]),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Итоги 2.0', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                                    SizedBox(height: 4),
                                    Text('Мы вдвоём ✦', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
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
