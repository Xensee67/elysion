import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/audio_controller.dart';
import '../services/native_bridge.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';
import '../widgets/shader_canvas.dart';
import 'artist_screen.dart';
import 'couple_wrapped_screen.dart';
import 'player_screen.dart';
import 'playlist_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  final ElysionController ctrl;
  const HomeShell({super.key, required this.ctrl});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _jamCtrl = TextEditingController();
  String _query = '';
  bool _selectMode = false;
  final Set<String> _selectedTrackIds = {};
  double _miniSwipeDx = 0.0;
  double _waveSwipeDx = 0.0;

  @override
  void initState() {
    super.initState();
    widget.ctrl.onRequestTab = (idx) {
      if (mounted) setState(() => _tab = idx.clamp(0, 4));
    };
    widget.ctrl.onRequestOpenLikes = () {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PlaylistScreen(ctrl: widget.ctrl, title: 'Мне нравится', tracks: widget.ctrl.likedTracks, onOpenTrackMenu: _openTrackMenu),
      ));
    };
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _jamCtrl.dispose();
    super.dispose();
  }

  void _openPlayer() {
    if (widget.ctrl.currentTrack == null) return;
    widget.ctrl.haptic();
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 360),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => PlayerScreen(ctrl: widget.ctrl, onOpenTrackMenu: _openTrackMenu),
      transitionsBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.14), end: Offset.zero).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
    ));
  }

  void _openTrackMenu(Track t) {
    final ctrl = widget.ctrl;
    final p = ctrl.palette;
    final cached = ctrl.cachedTrackIds.contains(t.id);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 14),
              Row(
                children: [
                  ElysionCover(url: t.coverUrl, size: 48, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _menuTile(Icons.waves_rounded, 'Запустить волну по треку', p.c2, () {
                Navigator.pop(ctx);
                ctrl.startWave(seedTrack: t);
                setState(() => _tab = 2);
              }),
              _menuTile(Icons.playlist_add_rounded, 'Добавить в плейлист', Colors.white, () {
                Navigator.pop(ctx);
                _showAddToPlaylistSheet([t.id]);
              }),
              _menuTile(Icons.push_pin_outlined, 'Закрепить в профиле', Colors.white, () {
                Navigator.pop(ctx);
                ctrl.pinTrack(t);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('«${t.title}» закреплён в профиле')));
              }),
              _menuTile(Icons.person_outline_rounded, 'Перейти к исполнителю', Colors.white, () {
                Navigator.pop(ctx);
                final a = t.artistsList.isNotEmpty ? t.artistsList.first : t.artist;
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(ctrl: ctrl, artistName: a, onOpenTrackMenu: _openTrackMenu)));
              }),
              _menuTile(Icons.edit_note_rounded, t.noteText != null ? 'Изменить заметку' : 'Личная заметка к треку', Colors.white, () {
                Navigator.pop(ctx);
                _showNoteDialog(t);
              }),
              _menuTile(cached ? Icons.offline_pin_rounded : Icons.download_for_offline_outlined, cached ? 'Уже сохранён в офлайн-кэш' : 'Сохранить в офлайн-кэш', cached ? Colors.greenAccent : Colors.white, () {
                Navigator.pop(ctx);
                if (!cached) {
                  ctrl.cacheTrackOffline(t);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Сохраняем трек в офлайн-кэш...')));
                }
              }),
              _menuTile(Icons.delete_outline_rounded, 'Удалить из коллекции', Colors.redAccent, () {
                Navigator.pop(ctx);
                _confirmDeleteTrack(t);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuTile(IconData icon, String title, Color color, VoidCallback onTap) => ListTile(
        dense: true,
        leading: Icon(icon, color: color, size: 22),
        title: Text(title, style: TextStyle(color: color == Colors.redAccent ? Colors.redAccent : Colors.white, fontWeight: FontWeight.w600, fontSize: 14.5)),
        onTap: onTap,
      );

  void _confirmDeleteTrack(Track t) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18121B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Удалить трек?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text('«${t.title}» будет удалён из общей коллекции.', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.ctrl.deleteTrackFromLibrary(t);
            },
            child: const Text('Удалить', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showNoteDialog(Track t) {
    final tc = TextEditingController(text: t.noteText ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18121B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Заметка · ${t.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: tc,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Оставь короткую заметку для двоих...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: cAlpha(Colors.white, 0.08),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () { widget.ctrl.updateTrackNote(t, tc.text); Navigator.pop(ctx); },
            child: Text('Сохранить', style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showCreatePlaylistDialog() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? pickedCover;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setS) => AlertDialog(
          backgroundColor: const Color(0xFF18121B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('Новый плейлист', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () async {
                  final b64 = await NativeBridge.pickImageBase64();
                  if (b64 != null) setS(() => pickedCover = b64);
                },
                child: Container(
                  height: 92,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: cAlpha(Colors.white, 0.07),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cAlpha(Colors.white, 0.14)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: pickedCover != null
                      ? ElysionImage(url: pickedCover, fit: BoxFit.cover)
                      : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined, color: Colors.white60, size: 26),
                            SizedBox(height: 4),
                            Text('Выбрать обложку (необязательно)', style: TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Название плейлиста',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: cAlpha(Colors.white, 0.08),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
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
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
            TextButton(
              onPressed: () async {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                Navigator.pop(ctx);
                await widget.ctrl.createNewPlaylist(n, descCtrl.text.trim(), coverBase64: pickedCover);
              },
              child: Text('Создать', style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddToPlaylistSheet(List<String> trackIds) {
    final ctrl = widget.ctrl;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Добавить в плейлист', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (ctrl.playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Сначала создай плейлист в Библиотеке', style: TextStyle(color: Colors.white54)),
                ),
              ...ctrl.playlists.map((pl) => ListTile(
                    leading: ElysionImage(url: pl.coverUrl, width: 42, height: 42, radius: 10),
                    title: Text(pl.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    subtitle: Text('${ctrl.tracksForPlaylist(pl).length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ctrl.addTracksToExistingPlaylist(pl.id, trackIds);
                      setState(() { _selectMode = false; _selectedTrackIds.clear(); });
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Добавлено в «${pl.name}»')));
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  void _showSortMenu() {
    final ctrl = widget.ctrl;
    final p = ctrl.palette;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 10),
            for (final item in const [
              (TrackSortMode.defaultOrder, 'По умолчанию'),
              (TrackSortMode.likedFirst, 'Сначала любимые'),
              (TrackSortMode.title, 'По названию (А–Я)'),
              (TrackSortMode.artist, 'По исполнителю'),
            ])
              ListTile(
                title: Text(item.$2, style: TextStyle(color: ctrl.sortMode == item.$1 ? p.c2 : Colors.white, fontWeight: FontWeight.w700)),
                trailing: ctrl.sortMode == item.$1 ? Icon(Icons.check_rounded, color: p.c2) : null,
                onTap: () { ctrl.setSortMode(item.$1); Navigator.pop(ctx); },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _showHistorySheet() {
    final hist = widget.ctrl.historyTracks;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlaylistScreen(ctrl: widget.ctrl, title: 'История прослушиваний', tracks: hist, onOpenTrackMenu: _openTrackMenu),
    ));
  }

  void _showEditStatusDialog() {
    final tc = TextEditingController(text: widget.ctrl.myProfile?.statusText ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18121B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Твой статус', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: tc,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Например: слушаю ночью...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: cAlpha(Colors.white, 0.08),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () { widget.ctrl.updateStatus(tc.text.trim()); Navigator.pop(ctx); },
            child: Text('Сохранить', style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final p = ctrl.palette;
        final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 60;

        return Scaffold(
          backgroundColor: kBgDark,
          resizeToAvoidBottomInset: true,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Active tab with smooth 120 FPS Fade + Slide transition
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.015), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey('tab_$_tab'),
                  child: _buildCurrentTab(ctrl, p),
                ),
              ),

              // Floating Jam Reactions over entire screen
              FloatingReactionsLayer(reactions: ctrl.floatingReactions),

              // Bottom scrim + Mini-player + Floating Glass NavBar (auto-hides when keyboard is open!)
              if (!keyboardOpen)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          cAlpha(kBgDark, 0.86),
                          kBgDark,
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_selectMode && _selectedTrackIds.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: TapScale(
                                onTap: () => _showAddToPlaylistSheet(_selectedTrackIds.toList()),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [p.c1, p.c2]),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text('Добавить в плейлист (${_selectedTrackIds.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ),
                          if (ctrl.currentTrack != null) _buildMiniPlayer(ctrl, p),
                          _buildBottomNav(ctrl, p),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCurrentTab(ElysionController ctrl, ElysionPalette p) {
    switch (_tab) {
      case 0: return _buildLibraryTab(ctrl, p);
      case 1: return _buildSearchTab(ctrl, p);
      case 2: return _buildWaveTab(ctrl, p);
      case 3: return _buildJamTab(ctrl, p);
      default: return _buildProfileTab(ctrl, p);
    }
  }

  // =========================================================================
  // TAB 0: БИБЛИОТЕКА (1:1 with Web v3.2)
  // =========================================================================
  Widget _buildLibraryTab(ElysionController ctrl, ElysionPalette p) {
    final user = ctrl.currentUser ?? 'he';
    final tracks = ctrl.sortedAllTracks;
    final me = ctrl.myProfile;

    // Unified 2-column grid of playlists & smart mixes (Web v3.2 1:1)
    final gridCards = <Widget>[
      ...ctrl.playlists.map((pl) {
        final plTracks = ctrl.tracksForPlaylist(pl);
        return PlaylistMosaicCard(
          title: pl.name,
          subtitle: '${plTracks.length} треков',
          singleCoverUrl: pl.coverUrl,
          mosaicUrls: plTracks.map((t) => t.coverUrl).toList(),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PlaylistScreen(ctrl: ctrl, title: pl.name, tracks: plTracks, playlist: pl, onOpenTrackMenu: _openTrackMenu),
          )),
        );
      }),
      PlaylistMosaicCard(
        title: 'Наши совпадения',
        subtitle: '${ctrl.matchedTracks.length} треков',
        mosaicUrls: ctrl.matchedTracks.map((t) => t.coverUrl).toList(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Наши совпадения', tracks: ctrl.matchedTracks, onOpenTrackMenu: _openTrackMenu),
        )),
      ),
      PlaylistMosaicCard(
        title: 'На репите',
        subtitle: '${ctrl.onRepeatTracks.length} треков',
        mosaicUrls: ctrl.onRepeatTracks.map((t) => t.coverUrl).toList(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'На репите', tracks: ctrl.onRepeatTracks, onOpenTrackMenu: _openTrackMenu),
        )),
      ),
      PlaylistMosaicCard(
        title: 'Вкус ${ctrl.partnerName}',
        subtitle: '${ctrl.partnerDiscoveryTracks.length} открытий',
        mosaicUrls: ctrl.partnerDiscoveryTracks.map((t) => t.coverUrl).toList(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Вкус ${ctrl.partnerName}', tracks: ctrl.partnerDiscoveryTracks, onOpenTrackMenu: _openTrackMenu),
        )),
      ),
      PlaylistMosaicCard(
        title: 'Давно не слушали',
        subtitle: '${ctrl.forgottenTracks.length} треков',
        mosaicUrls: ctrl.forgottenTracks.map((t) => t.coverUrl).toList(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Давно не слушали', tracks: ctrl.forgottenTracks, onOpenTrackMenu: _openTrackMenu),
        )),
      ),
      PlaylistMosaicCard(
        title: 'Вся коллекция',
        subtitle: '${ctrl.allTracks.length} треков',
        mosaicUrls: ctrl.allTracks.map((t) => t.coverUrl).toList(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Вся коллекция', tracks: ctrl.allTracks, onOpenTrackMenu: _openTrackMenu),
        )),
      ),
    ];

    String sortLabel() {
      switch (ctrl.sortMode) {
        case TrackSortMode.likedFirst: return 'Любимые';
        case TrackSortMode.title: return 'По названию';
        case TrackSortMode.artist: return 'По артисту';
        default: return 'По умолчанию';
      }
    }

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: p.c2,
          backgroundColor: const Color(0xFF1A131D),
          onRefresh: ctrl.refreshLibrary,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 16, 14),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Библиотека', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                      ),
                      _circleHeaderBtn(Icons.schedule_rounded, _showHistorySheet),
                      const SizedBox(width: 8),
                      _circleHeaderBtn(Icons.refresh_rounded, () { ctrl.haptic(); ctrl.refreshLibrary(); }),
                      const SizedBox(width: 8),
                      _circleHeaderBtn(Icons.add_rounded, _showCreatePlaylistDialog),
                      const SizedBox(width: 8),
                      TapScale(
                        onTap: () { ctrl.haptic(); setState(() => _tab = 4); },
                        child: ElysionAvatar(
                          url: me?.avatarUrl,
                          fallbackLetter: user == 'he' ? 'Р' : 'М',
                          size: 42,
                          borderColor: cAlpha(p.c2, 0.75),
                          borderWidth: 1.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Общие плейлисты', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      TapScale(
                        onTap: _showCreatePlaylistDialog,
                        child: Text('+ Создать', style: TextStyle(color: cAlpha(Colors.white, 0.75), fontSize: 13.5, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 11,
                    mainAxisSpacing: 11,
                    childAspectRatio: 1.48,
                  ),
                  delegate: SliverChildBuilderDelegate((_, i) => gridCards[i], childCount: gridCards.length),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 16, 12),
                  child: Row(
                    children: [
                      Text('Все треки', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 6),
                      Text('· ${tracks.length}', style: const TextStyle(color: Colors.white38, fontSize: 14, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      TapScale(
                        onTap: () {
                          ctrl.haptic();
                          setState(() {
                            _selectMode = !_selectMode;
                            if (!_selectMode) _selectedTrackIds.clear();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                          decoration: BoxDecoration(
                            color: _selectMode ? cAlpha(p.c2, 0.25) : cAlpha(Colors.white, 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _selectMode ? p.c2 : cAlpha(Colors.white, 0.12)),
                          ),
                          child: Text(_selectMode ? 'Готово' : 'Выбрать', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TapScale(
                        onTap: _showSortMenu,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: cAlpha(Colors.white, 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: cAlpha(Colors.white, 0.12)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(sortLabel(), style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 2),
                              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 17),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (ctrl.loading && tracks.isEmpty)
                const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Colors.white70))))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 170),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((_, i) {
                      final t = tracks[i];
                      final playing = ctrl.currentTrack?.id == t.id;
                      final selected = _selectedTrackIds.contains(t.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TapScale(
                          onTap: () {
                            if (_selectMode) {
                              ctrl.haptic();
                              setState(() {
                                if (selected) { _selectedTrackIds.remove(t.id); } else { _selectedTrackIds.add(t.id); }
                              });
                            } else {
                              ctrl.playFromList(tracks, i, source: 'Вся коллекция');
                            }
                          },
                          child: GlassCard(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            radius: 18,
                            borderColor: selected || playing ? cAlpha(p.c2, 0.55) : null,
                            child: Row(
                              children: [
                                if (_selectMode)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? p.c2 : Colors.white38, size: 22),
                                  ),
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
                                IconButton(
                                  onPressed: () => _openTrackMenu(t),
                                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 20),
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
      ),
    );
  }

  Widget _circleHeaderBtn(IconData icon, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cAlpha(Colors.white, 0.08),
            border: Border.all(color: cAlpha(Colors.white, 0.12)),
          ),
          child: Icon(icon, color: Colors.white, size: 19),
        ),
      );

  // =========================================================================
  // TAB 1: ПОИСК
  // =========================================================================
  Widget _buildSearchTab(ElysionController ctrl, ElysionPalette p) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? <Track>[]
        : ctrl.allTracks.where((t) => t.title.toLowerCase().contains(q) || t.artist.toLowerCase().contains(q)).toList();
    final artists = ctrl.topArtists.take(12).toList();

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 170),
          children: [
            const Text('Поиск', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextField(
              controller: _searchCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              onChanged: (v) => setState(() => _query = v),
              onSubmitted: (v) => ctrl.addRecentSearch(v),
              decoration: InputDecoration(
                hintText: 'Треки, исполнители...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white54),
                        onPressed: () { _searchCtrl.clear(); setState(() => _query = ''); },
                      )
                    : null,
                filled: true,
                fillColor: cAlpha(Colors.white, 0.08),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: cAlpha(Colors.white, 0.14))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: p.c2)),
              ),
            ),
            const SizedBox(height: 20),
            if (q.isEmpty) ...[
              const Text('ИСПОЛНИТЕЛИ В КОЛЛЕКЦИИ', style: TextStyle(color: Colors.white54, fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              SizedBox(
                height: 114,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: artists.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final a = artists[i];
                    return TapScale(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(ctrl: ctrl, artistName: a.name, onOpenTrackMenu: _openTrackMenu))),
                      child: SizedBox(
                        width: 78,
                        child: Column(
                          children: [
                            ElysionAvatar(url: a.coverUrl, fallbackLetter: a.name[0], size: 70, borderColor: cAlpha(Colors.white, 0.16), borderWidth: 1.5),
                            const SizedBox(height: 6),
                            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                            Text('${a.trackCount} тр.', style: const TextStyle(color: Colors.white54, fontSize: 10.5)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('НЕДАВНИЕ ЗАПРОСЫ', style: TextStyle(color: Colors.white54, fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
                  if (ctrl.recentSearches.isNotEmpty)
                    GestureDetector(
                      onTap: ctrl.clearRecentSearches,
                      child: Text('Очистить', style: TextStyle(color: p.c2, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (ctrl.recentSearches.isEmpty)
                const Text('Здесь появятся твои недавние поисковые запросы', style: TextStyle(color: Colors.white38, fontSize: 13))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ctrl.recentSearches
                      .map((s) => TapScale(
                            onTap: () { _searchCtrl.text = s; setState(() => _query = s); },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(color: cAlpha(Colors.white, 0.08), borderRadius: BorderRadius.circular(18), border: Border.all(color: cAlpha(Colors.white, 0.1))),
                              child: Text(s, style: const TextStyle(color: Colors.white, fontSize: 13)),
                            ),
                          ))
                      .toList(),
                ),
            ] else ...[
              if (filtered.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Text('Ничего не найдено', style: TextStyle(color: Colors.white54))))
              else
                ...filtered.asMap().entries.map((entry) {
                  final i = entry.key;
                  final t = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TapScale(
                      onTap: () {
                        ctrl.addRecentSearch(_query);
                        ctrl.playFromList(filtered, i, source: 'Поиск');
                      },
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        radius: 18,
                        child: Row(
                          children: [
                            ElysionCover(url: t.coverUrl, size: 48, radius: 11),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                                  Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                                ],
                              ),
                            ),
                            IconButton(onPressed: () => _openTrackMenu(t), icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 20)),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 2: НАША ВОЛНА 4.0 (120 FPS GLSL + Swipe + Smooth Cover)
  // =========================================================================
  Widget _buildWaveTab(ElysionController ctrl, ElysionPalette p) {
    final t = ctrl.currentTrack;
    final user = ctrl.currentUser ?? 'he';

    return Stack(
      fit: StackFit.expand,
      children: [
        NativeShaderWaveBg(style: ctrl.waveBgStyle, colors4: ctrl.coverColors4, playing: ctrl.player.playing),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [cAlpha(Colors.black, 0.28), Colors.transparent, cAlpha(Colors.black, 0.45), cAlpha(kBgDark, 0.92)],
              stops: const [0.0, 0.3, 0.65, 1.0],
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    const SizedBox(width: 44),
                    const Expanded(
                      child: Text('Наша волна', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                    ),
                    TapScale(
                      onTap: () => _openWaveSettings(ctrl),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cAlpha(Colors.white, 0.14),
                          border: Border.all(color: cAlpha(Colors.white, 0.18)),
                        ),
                        child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Swipeable center cover art
              GestureDetector(
                onTap: _openPlayer,
                onHorizontalDragUpdate: (d) => setState(() => _waveSwipeDx = (_waveSwipeDx + d.delta.dx).clamp(-120.0, 120.0)),
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (_waveSwipeDx < -48 || v < -350) {
                    ctrl.haptic();
                    ctrl.nextTrack(manualSkip: true);
                  } else if (_waveSwipeDx > 48 || v > 350) {
                    ctrl.haptic();
                    ctrl.prevTrack();
                  }
                  setState(() => _waveSwipeDx = 0.0);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  transform: Matrix4.translationValues(_waveSwipeDx * 0.55, 0, 0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [BoxShadow(color: cAlpha(Colors.black, 0.45), blurRadius: 34, offset: const Offset(0, 16))],
                  ),
                  child: ElysionCover(url: t?.coverUrl ?? '', size: 218, radius: 26),
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    TapScale(
                      onTap: () {
                        if (t == null) { ctrl.startWave(); } else { ctrl.togglePlay(); }
                      },
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cAlpha(Colors.white, 0.16),
                          border: Border.all(color: cAlpha(Colors.white, 0.22)),
                        ),
                        child: Icon(ctrl.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 28),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TapScale(
                        onTap: _openPlayer,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          decoration: BoxDecoration(
                            color: cAlpha(Colors.black, 0.36),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: cAlpha(Colors.white, 0.16)),
                          ),
                          child: Column(
                            children: [
                              Text(t?.title ?? 'Запустить волну', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                              const SizedBox(height: 2),
                              Text(t?.artist ?? 'Умный поток для двоих', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TapScale(
                      onTap: () { if (t != null) ctrl.toggleLike(t); },
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cAlpha(Colors.white, 0.16),
                          border: Border.all(color: cAlpha(Colors.white, 0.22)),
                        ),
                        child: Icon(
                          (t?.isLikedBy(user) ?? false) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: (t?.isLikedBy(user) ?? false) ? const Color(0xFFEC4899) : Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _waveScenarioBtn(ctrl, 'couple', 'Вечер вдвоём', Icons.nightlight_round, const Color(0xFFF472B6)),
                    _waveScenarioBtn(ctrl, 'drive', 'В дорогу', Icons.bolt_rounded, const Color(0xFFFACC15)),
                    _waveScenarioBtn(ctrl, 'partner', 'Вкус ${ctrl.partnerName}', Icons.add_circle_outline_rounded, const Color(0xFFC084FC)),
                    _waveScenarioBtn(ctrl, 'forgotten', 'Забытые\nхиты', Icons.history_rounded, const Color(0xFF38BDF8)),
                  ],
                ),
              ),
              const SizedBox(height: 175),
            ],
          ),
        ),
      ],
    );
  }

  Widget _waveScenarioBtn(ElysionController ctrl, String id, String label, IconData icon, Color tint) {
    final active = ctrl.waveScenario == id;
    return TapScale(
      onTap: () { ctrl.haptic(); ctrl.startWave(scenario: id); },
      child: SizedBox(
        width: 78,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? cAlpha(tint, 0.26) : cAlpha(Colors.white, 0.10),
                border: Border.all(color: active ? tint : cAlpha(Colors.white, 0.16), width: active ? 1.8 : 1.0),
              ),
              child: Icon(icon, color: tint, size: 24),
            ),
            const SizedBox(height: 7),
            Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2)),
          ],
        ),
      ),
    );
  }

  void _openWaveSettings(ElysionController ctrl) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 16),
              const Text('Баланс вкусов', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _modalChip('50 / 50', ctrl.waveBalance == '50-50', () { ctrl.startWave(balance: '50-50'); setS(() {}); }),
                  _modalChip('Мой вкус', ctrl.waveBalance == 'mine', () { ctrl.startWave(balance: 'mine'); setS(() {}); }),
                  _modalChip('Вкус ${ctrl.partnerName}', ctrl.waveBalance == 'partner', () { ctrl.startWave(balance: 'partner'); setS(() {}); }),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Стиль живого фона Волны', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _modalChip('Шёлк', ctrl.waveBgStyle == 'silk', () { ctrl.setWaveBgStyle('silk'); setS(() {}); }),
                  _modalChip('Сияние', ctrl.waveBgStyle == 'aurora', () { ctrl.setWaveBgStyle('aurora'); setS(() {}); }),
                  _modalChip('Пульсар', ctrl.waveBgStyle == 'pulsar', () { ctrl.setWaveBgStyle('pulsar'); setS(() {}); }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modalChip(String label, bool active, VoidCallback onTap) {
    final p = widget.ctrl.palette;
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          gradient: active ? LinearGradient(colors: [p.c1, p.c2]) : null,
          color: active ? null : cAlpha(Colors.white, 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }

  // =========================================================================
  // TAB 3: LIVE JAM 2.0 (1:1 with Web v3.2)
  // =========================================================================
  Widget _buildJamTab(ElysionController ctrl, ElysionPalette p) {
    final me = ctrl.myProfile;
    final partner = ctrl.partnerProfile;
    final pName = ctrl.partnerName;
    final myLetter = (ctrl.currentUser ?? 'he') == 'he' ? 'Р' : 'М';

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 170),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Live Jam', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                      Text('Общий эфир, очередь и живые реакции', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: ctrl.jamConnected ? cAlpha(const Color(0xFF10B981), 0.22) : cAlpha(Colors.white, 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: ctrl.jamConnected ? const Color(0xFF10B981) : cAlpha(Colors.white, 0.14)),
                  ),
                  child: Text(
                    ctrl.jamConnected ? 'В эфире' : 'Офлайн',
                    style: TextStyle(color: ctrl.jamConnected ? const Color(0xFF34D399) : Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Partner presence card (1:1 Web v3.2)
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ElysionAvatar(url: partner?.avatarUrl, fallbackLetter: pName[0], size: 46, borderColor: ctrl.partnerOnline ? const Color(0xFF34D399) : Colors.white24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ctrl.partnerOnline
                              ? (ctrl.partnerTrackTitle != null ? '$pName слушает «${ctrl.partnerTrackTitle}»' : '$pName в сети')
                              : '$pName пока не в сети',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ctrl.partnerOnline
                              ? (ctrl.partnerTrackArtist ?? 'Можно слушать синхронно')
                              : 'Как только включит трек — можно подключиться',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (ctrl.partnerOnline && ctrl.partnerTrackId != null)
                    TextButton(
                      onPressed: ctrl.joinPartnerTrack,
                      child: Text('Слушать', style: TextStyle(color: p.c2, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Room card + overlapping avatars + 5 live vector reactions (1:1 Web v3.2)
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 72,
                        height: 44,
                        child: Stack(
                          children: [
                            Positioned(left: 0, child: ElysionAvatar(url: me?.avatarUrl, fallbackLetter: myLetter, size: 42, borderColor: kBgDark, borderWidth: 2)),
                            Positioned(left: 28, child: ElysionAvatar(url: partner?.avatarUrl, fallbackLetter: pName[0], size: 42, borderColor: kBgDark, borderWidth: 2)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Комната', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
                            Text('Точная синхронизация', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                      ),
                      TapScale(
                        onTap: ctrl.toggleJam,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                          decoration: BoxDecoration(
                            gradient: ctrl.jamConnected
                                ? const LinearGradient(colors: [Color(0xFF059669), Color(0xFF10B981)])
                                : LinearGradient(colors: [p.c1, p.c2]),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(
                            ctrl.jamConnected ? 'В эфире' : 'Включить Jam',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(color: cAlpha(Colors.white, 0.1), height: 1),
                  const SizedBox(height: 12),
                  const Text('Живые реакции на экран обоим', style: TextStyle(color: Colors.white60, fontSize: 12.5)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _reactionBtn(ctrl, 'heart', Icons.favorite_rounded, const Color(0xFFEC4899)),
                      _reactionBtn(ctrl, 'fire', Icons.local_fire_department_rounded, const Color(0xFFF97316)),
                      _reactionBtn(ctrl, 'spark', Icons.auto_awesome_rounded, const Color(0xFFC084FC)),
                      _reactionBtn(ctrl, 'star', Icons.star_rounded, const Color(0xFFFACC15)),
                      _reactionBtn(ctrl, 'wave', Icons.graphic_eq_rounded, const Color(0xFF38BDF8)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Room chat & quick phrases (1:1 Web v3.2)
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Чат и события комнаты', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (ctrl.jamMessages.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Событий и сообщений пока нет', style: TextStyle(color: Colors.white38, fontSize: 13)),
                    )
                  else
                    ...ctrl.jamMessages.reversed.take(6).toList().reversed.map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m.author}: ', style: TextStyle(color: p.c2, fontWeight: FontWeight.w800, fontSize: 13)),
                              Expanded(child: Text(m.text, style: const TextStyle(color: Colors.white, fontSize: 13.5))),
                            ],
                          ),
                        )),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _quickPhraseChip(ctrl, 'Этот припев'),
                      _quickPhraseChip(ctrl, 'На репит'),
                      _quickPhraseChip(ctrl, 'Следующий мой'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _jamCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          onSubmitted: (v) { ctrl.sendJamChat(v); _jamCtrl.clear(); },
                          decoration: InputDecoration(
                            hintText: 'Кинуть фразу в эфир...',
                            hintStyle: const TextStyle(color: Colors.white38),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            filled: true,
                            fillColor: cAlpha(Colors.white, 0.08),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TapScale(
                        onTap: () { ctrl.sendJamChat(_jamCtrl.text); _jamCtrl.clear(); },
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [p.c1, p.c2])),
                          child: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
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
  }

  Widget _reactionBtn(ElysionController ctrl, String kind, IconData icon, Color tint) => TapScale(
        onTap: () => ctrl.sendJamReaction(kind),
        child: Container(
          width: 54,
          height: 50,
          decoration: BoxDecoration(
            color: cAlpha(Colors.white, 0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cAlpha(Colors.white, 0.11)),
          ),
          child: Icon(icon, color: tint, size: 22),
        ),
      );

  Widget _quickPhraseChip(ElysionController ctrl, String phrase) => TapScale(
        onTap: () { ctrl.haptic(); ctrl.sendJamChat(phrase); },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: cAlpha(Colors.white, 0.09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cAlpha(Colors.white, 0.1)),
          ),
          child: Text(phrase, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      );

  // =========================================================================
  // TAB 4: ПРОФИЛЬ (1:1 with Web v3.2: Banner, Real Avatar, Stats, Partner, Top Artists)
  // =========================================================================
  Widget _buildProfileTab(ElysionController ctrl, ElysionPalette p) {
    final me = ctrl.myProfile;
    final partner = ctrl.partnerProfile;
    final userName = (ctrl.currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';
    final pName = ctrl.partnerName;
    final likes = ctrl.likedTracks;
    final hours = ((me?.totalPlays ?? 0) * 3.1 / 60).round();
    final pinned = me?.pinnedTrackId != null
        ? ctrl.allTracks.cast<Track?>().firstWhere((t) => t?.id == me!.pinnedTrackId, orElse: () => null)
        : null;
    final favArtists = ctrl.topArtists.take(10).toList();

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 175),
        children: [
          // Full-width Profile Banner + Avatar + Top buttons (1:1 Web v3.2)
          SizedBox(
            height: 270,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if ((me?.bannerUrl ?? '').isNotEmpty)
                  ElysionImage(url: me!.bannerUrl, fit: BoxFit.cover)
                else
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [cAlpha(p.c1, 0.55), cAlpha(p.c2, 0.35), kBgDark],
                      ),
                    ),
                  ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [cAlpha(Colors.black, 0.25), Colors.transparent, cAlpha(kBgDark, 0.85), kBgDark],
                      stops: const [0.0, 0.38, 0.82, 1.0],
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _bannerCircleBtn(Icons.people_outline_rounded, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoupleWrappedScreen(ctrl: ctrl)))),
                          const SizedBox(width: 10),
                          _bannerCircleBtn(Icons.settings_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(ctrl: ctrl)))),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          TapScale(
                            onTap: () => ctrl.updateProfileImage(isBanner: false),
                            child: ElysionAvatar(url: me?.avatarUrl, fallbackLetter: userName[0], size: 80, borderColor: p.c2, borderWidth: 2.2),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(userName, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                                const SizedBox(height: 2),
                                GestureDetector(
                                  onTap: _showEditStatusDialog,
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          (me?.statusText ?? '').isNotEmpty ? me!.statusText : 'Добавить статус...',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.edit_outlined, color: Colors.white60, size: 14),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _profilePill('${likes.length} лайков'),
                          const SizedBox(width: 8),
                          _profilePill('$hours ч в Elysion'),
                          const SizedBox(width: 8),
                          _profilePill('${ctrl.matchedTracks.length} совп.'),
                        ],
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
                const SizedBox(height: 10),
                // Two signature cards: «Мне нравится» (coral gradient) + Partner card
                Row(
                  children: [
                    Expanded(
                      child: TapScale(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PlaylistScreen(ctrl: ctrl, title: 'Мне нравится', tracks: likes, onOpenTrackMenu: _openTrackMenu),
                        )),
                        child: Container(
                          height: 158,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.c1, p.c2]),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Мне\nнравится', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.15)),
                              const SizedBox(height: 4),
                              Text('${likes.length} треков', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                              const Spacer(),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TapScale(
                                    onTap: () { if (likes.isNotEmpty) ctrl.playFromList(likes, 0, source: 'Мне нравится'); },
                                    child: Container(
                                      width: 42,
                                      height: 42,
                                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                                      child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24),
                                    ),
                                  ),
                                  Icon(Icons.favorite_rounded, color: cAlpha(Colors.white, 0.45), size: 24),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TapScale(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PartnerProfileScreen(ctrl: ctrl, onOpenTrackMenu: _openTrackMenu),
                        )),
                        child: GlassCard(
                          padding: const EdgeInsets.all(16),
                          radius: 24,
                          child: SizedBox(
                            height: 126,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ElysionAvatar(url: partner?.avatarUrl, fallbackLetter: pName[0], size: 52, borderColor: cAlpha(p.c2, 0.7)),
                                const Spacer(),
                                Text(pName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                const Text('Профиль и лайки', style: TextStyle(color: Colors.white60, fontSize: 12.5)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (pinned != null) ...[
                  const SizedBox(height: 14),
                  TapScale(
                    onTap: () => ctrl.playFromList(ctrl.allTracks, ctrl.allTracks.indexOf(pinned), source: 'Закреплённый трек'),
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      radius: 22,
                      child: Row(
                        children: [
                          ElysionCover(url: pinned.coverUrl, size: 56, radius: 13),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('✦ ЗАКРЕПЛЁННЫЙ ТРЕК', style: TextStyle(color: p.c2, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.9)),
                                const SizedBox(height: 2),
                                Text(pinned.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
                                Text(pinned.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Favorite Artists (By Listening) with Gold/Silver/Bronze medal borders (1:1 Web v3.2)
                if (favArtists.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Любимые исполнители', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      Text('По прослушиваниям', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 118,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: favArtists.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (_, i) {
                        final a = favArtists[i];
                        final medalColor = i == 0
                            ? const Color(0xFFFACC15)
                            : (i == 1 ? const Color(0xFFE2E8F0) : (i == 2 ? const Color(0xFFD97706) : cAlpha(Colors.white, 0.16)));
                        return TapScale(
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(ctrl: ctrl, artistName: a.name, onOpenTrackMenu: _openTrackMenu))),
                          child: SizedBox(
                            width: 86,
                            child: Column(
                              children: [
                                ElysionAvatar(url: a.coverUrl, fallbackLetter: a.name[0], size: 80, borderColor: medalColor, borderWidth: i < 3 ? 2.4 : 1.4),
                                const SizedBox(height: 8),
                                Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerCircleBtn(IconData icon, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cAlpha(Colors.black, 0.42),
            border: Border.all(color: cAlpha(Colors.white, 0.18)),
          ),
          child: Icon(icon, color: Colors.white, size: 21),
        ),
      );

  Widget _profilePill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: cAlpha(Colors.white, 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cAlpha(Colors.white, 0.14)),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  // =========================================================================
  // MINI-PLAYER (Top Progress Bar + Horizontal Track Swipe + Vertical Open)
  // =========================================================================
  Widget _buildMiniPlayer(ElysionController ctrl, ElysionPalette p) {
    final t = ctrl.currentTrack!;
    final user = ctrl.currentUser ?? 'he';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: GestureDetector(
        onTap: _openPlayer,
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -240) _openPlayer();
        },
        onHorizontalDragUpdate: ctrl.swipeCoverEnabled
            ? (d) => setState(() => _miniSwipeDx = (_miniSwipeDx + d.delta.dx).clamp(-90.0, 90.0))
            : null,
        onHorizontalDragEnd: ctrl.swipeCoverEnabled
            ? (d) {
                final v = d.primaryVelocity ?? 0;
                if (_miniSwipeDx < -42 || v < -320) {
                  ctrl.haptic();
                  ctrl.nextTrack(manualSkip: true);
                } else if (_miniSwipeDx > 42 || v > 320) {
                  ctrl.haptic();
                  ctrl.prevTrack();
                }
                setState(() => _miniSwipeDx = 0.0);
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(_miniSwipeDx * 0.4, 0, 0),
          decoration: BoxDecoration(
            color: const Color(0xEC14111B),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: cAlpha(Colors.white, 0.13)),
            boxShadow: [BoxShadow(color: cAlpha(Colors.black, 0.45), blurRadius: 20, offset: const Offset(0, 8))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Signature top progress line (Web v3.2)
              StreamBuilder<Duration>(
                stream: ctrl.player.positionStream,
                builder: (_, snap) {
                  final pos = snap.data?.inMilliseconds ?? 0;
                  final dur = (ctrl.player.duration?.inMilliseconds ?? (t.duration * 1000)).clamp(1, 36000000);
                  final frac = (pos / dur).clamp(0.0, 1.0);
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [p.c1, p.c2])),
                      ),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Row(
                  children: [
                    Hero(tag: 'elysion_cover', child: ElysionCover(url: t.coverUrl, size: 46, radius: 12)),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                          const SizedBox(height: 1),
                          Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => ctrl.toggleLike(t),
                      icon: Icon(t.isLikedBy(user) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: t.isLikedBy(user) ? const Color(0xFFEC4899) : Colors.white54, size: 21),
                    ),
                    TapScale(
                      onTap: ctrl.togglePlay,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                        child: Icon(ctrl.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 23),
                      ),
                    ),
                    IconButton(
                      onPressed: () { ctrl.haptic(); ctrl.nextTrack(manualSkip: true); },
                      icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 24),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // BOTTOM NAV BAR (Sliding Glass Capsule + Signature Thin Icons)
  // =========================================================================
  Widget _buildBottomNav(ElysionController ctrl, ElysionPalette p) {
    final userName = (ctrl.currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';
    final labels = ['Библиотека', 'Поиск', 'Волна', 'Jam', userName];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        height: 62,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xF0110E17),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: cAlpha(Colors.white, 0.12)),
        ),
        child: LayoutBuilder(
          builder: (_, c) {
            final tabW = c.maxWidth / 5;
            return Stack(
              children: [
                // Smoothly sliding active tab pill
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: _tab * tabW,
                  top: 0,
                  bottom: 0,
                  width: tabW,
                  child: Container(
                    decoration: BoxDecoration(
                      color: cAlpha(p.c2, 0.24),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: cAlpha(p.c2, 0.42)),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(5, (i) {
                    final active = _tab == i;
                    final col = active ? p.c2 : Colors.white60;
                    Widget iconW;
                    if (i == 0) {
                      iconW = ElysionLibraryIcon(color: col, size: 20);
                    } else if (i == 1) {
                      iconW = Icon(Icons.search_rounded, color: col, size: 21);
                    } else if (i == 2) {
                      iconW = ElysionWaveIcon(color: col, size: 21);
                    } else if (i == 3) {
                      iconW = Icon(Icons.headphones_outlined, color: col, size: 20);
                    } else {
                      iconW = Icon(Icons.person_outline_rounded, color: col, size: 21);
                    }

                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ctrl.haptic();
                          setState(() => _tab = i);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            iconW,
                            const SizedBox(height: 3),
                            Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: active ? Colors.white : Colors.white54, fontSize: 10.5, fontWeight: active ? FontWeight.w700 : FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
