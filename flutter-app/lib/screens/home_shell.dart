import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/api_service.dart';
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
  final ScrollController _libScroll = ScrollController();
  String _query = '';
  bool _selectMode = false;
  final Set<String> _selectedTrackIds = {};
  double _miniSwipeDx = 0.0;
  double _waveSwipeDx = 0.0;
  DateTime _lastBackPress = DateTime.fromMillisecondsSinceEpoch(0);
  final List<Widget> _subStack = [];
  String? _jamBannerTitle;
  String? _jamBannerSub;

  void _pushSub(Widget screen) => setState(() => _subStack.add(screen));
  void _popSub() {
    if (_subStack.isNotEmpty) setState(() => _subStack.removeLast());
  }

  void _openArtistSub(String name) => _pushSub(ArtistScreen(
        ctrl: widget.ctrl,
        artistName: name,
        onBack: _popSub,
        onOpenTrackMenu: _openTrackMenu,
        onOpenPlaylist: (pl) => _openPlaylistSub(pl.name, widget.ctrl.tracksForPlaylist(pl), playlist: pl),
      ));

  void _openPlaylistSub(String title, List<Track> tracks, {ElysionPlaylist? playlist}) => _pushSub(PlaylistScreen(
        ctrl: widget.ctrl,
        title: title,
        tracks: tracks,
        playlist: playlist,
        onBack: _popSub,
        onOpenTrackMenu: _openTrackMenu,
      ));

  void _openCoupleSub() => _pushSub(CoupleHubScreen(ctrl: widget.ctrl, onBack: _popSub));

  void _openPartnerSub() => _pushSub(PartnerProfileScreen(
        ctrl: widget.ctrl,
        onBack: _popSub,
        onOpenTrackMenu: _openTrackMenu,
        onOpenTrackList: (t, l) => _openPlaylistSub(t, l),
        onOpenArtist: _openArtistSub,
        onOpenCouple: _openCoupleSub,
      ));

  void _openSettingsSub() => _pushSub(SettingsScreen(ctrl: widget.ctrl, onBack: _popSub));

  void _showPinPickerSheet() {
    final ctrl = widget.ctrl;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF6140F17),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.70,
        builder: (_, sc) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Align(alignment: Alignment.centerLeft, child: Text('Выбрать закреплённый трек', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
            ),
            Expanded(
              child: ListView.builder(
                controller: sc,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                itemCount: ctrl.allTracks.length,
                itemBuilder: (_, i) {
                  final t = ctrl.allTracks[i];
                  return ListTile(
                    leading: ElysionCover(url: t.coverUrl, size: 44, radius: 10),
                    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    onTap: () {
                      Navigator.pop(ctx);
                      ctrl.pinTrack(t);
                      _toast('«${t.title}» закреплён в профиле');
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    widget.ctrl.onRequestTab = (idx) {
      if (mounted) setState(() => _tab = idx.clamp(0, 4));
    };
    widget.ctrl.onRequestOpenLikes = () {
      if (!mounted) return;
      _openPlaylistSub('Мне нравится', widget.ctrl.likedTracks);
    };
    widget.ctrl.onJamBanner = (title, sub) {
      if (!mounted || _tab == 3) return;
      setState(() { _jamBannerTitle = title; _jamBannerSub = sub; });
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted && _jamBannerTitle == title) setState(() { _jamBannerTitle = null; _jamBannerSub = null; });
      });
    };
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _jamCtrl.dispose();
    _libScroll.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xEE1D1622),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        duration: const Duration(milliseconds: 1800),
      ));
  }

  void _openPlayer() {
    if (widget.ctrl.currentTrack == null) return;
    widget.ctrl.haptic();
    Navigator.of(context).push(PageRouteBuilder(
      opaque: true,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => PlayerScreen(ctrl: widget.ctrl, onOpenTrackMenu: _openTrackMenu),
      transitionsBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 1.0), end: Offset.zero).animate(curved),
          child: child,
        );
      },
    ));
  }

  void _openArtistOrPicker(Track t) {
    final artists = t.artistsList;
    if (artists.length <= 1) {
      final a = artists.isNotEmpty ? artists.first : t.artist;
      _openArtistSub(a);
      return;
    }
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
              const Text('Выбери исполнителя', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ...artists.map((a) => ListTile(
                    leading: ElysionAvatar(url: widget.ctrl.artistPhotoCache[a], fallbackLetter: a[0], size: 40),
                    title: Text(a, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openArtistSub(a);
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  void _showManualCoverPicker(Track t) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => FutureBuilder<List<String>>(
        future: ElysionApi.searchCoverCandidates(t.artist, t.title),
        builder: (_, snap) {
          final items = snap.data ?? [];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
                  const SizedBox(height: 14),
                  Text('Обложка · ${t.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(color: Colors.white70)))
                  else if (items.isEmpty)
                    const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Обложки не найдены', style: TextStyle(color: Colors.white54))))
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10),
                      itemBuilder: (_, i) => TapScale(
                        onTap: () async {
                          Navigator.pop(ctx);
                          await widget.ctrl.setTrackCoverUrl(t, items[i]);
                          _toast('Обложка обновлена');
                        },
                        child: ElysionImage(url: items[i], radius: 14, fit: BoxFit.cover),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showRenameTrackDialog(Track t) {
    final titleTc = TextEditingController(text: t.title);
    final artistTc = TextEditingController(text: t.artist);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18121B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Переименовать трек', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleTc,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(hintText: 'Название', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: cAlpha(Colors.white, 0.08), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: artistTc,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(hintText: 'Исполнитель', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: cAlpha(Colors.white, 0.08), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () { widget.ctrl.renameTrack(t, titleTc.text, artistTc.text); Navigator.pop(ctx); _toast('Трек обновлён'); },
            child: Text('Сохранить', style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // 1:1 Web v3.2 Track Menu Sheet (3 glass action tiles on top + full list + red delete button)
  void _openTrackMenu(Track t) {
    final ctrl = widget.ctrl;
    final p = ctrl.palette;
    final cached = ctrl.cachedTrackIds.contains(t.id);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF6130F17),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 14),
              Row(
                children: [
                  ElysionCover(url: t.coverUrl, size: 50, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 13)),
                      ],
                    ),
                  ),
                  TapScale(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.08)),
                      child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Top 3 Glass Tiles (Web v3.2 1:1)
              Row(
                children: [
                  Expanded(child: _menuTopTile(Icons.skip_next_rounded, 'Следующим', () { Navigator.pop(ctx); ctrl.queuePlayNext(t); _toast('Сыграет следующим'); })),
                  const SizedBox(width: 10),
                  Expanded(child: _menuTopTile(Icons.queue_music_rounded, 'В очередь', () { Navigator.pop(ctx); ctrl.queueAddEnd(t); _toast('Добавлено в очередь'); })),
                  const SizedBox(width: 10),
                  Expanded(child: _menuTopTile(Icons.add_rounded, 'В плейлист', () { Navigator.pop(ctx); _showAddToPlaylistSheet([t.id]); })),
                ],
              ),
              const SizedBox(height: 10),
              _menuTile(Icons.waves_rounded, 'Запустить волну по треку', p.c2, () {
                Navigator.pop(ctx);
                ctrl.startWave(seedTrack: t);
                setState(() => _tab = 2);
              }),
              _menuTile(Icons.chat_bubble_outline_rounded, t.noteText != null ? 'Изменить заметку (Наш момент)' : 'Оставить заметку (Наш момент)', Colors.white, () {
                Navigator.pop(ctx);
                _showNoteDialog(t);
              }),
              _menuTile(Icons.push_pin_outlined, 'Закрепить в профиле', Colors.white, () {
                Navigator.pop(ctx);
                ctrl.pinTrack(t);
                _toast('«${t.title}» закреплён в профиле');
              }),
              _menuTile(Icons.person_outline_rounded, 'Перейти к исполнителю', Colors.white, () {
                Navigator.pop(ctx);
                _openArtistOrPicker(t);
              }),
              _menuTile(Icons.image_outlined, 'Сменить обложку', Colors.white, () {
                Navigator.pop(ctx);
                _showManualCoverPicker(t);
              }),
              _menuTile(Icons.edit_outlined, 'Переименовать трек', Colors.white, () {
                Navigator.pop(ctx);
                _showRenameTrackDialog(t);
              }),
              _menuTile(cached ? Icons.offline_pin_rounded : Icons.download_for_offline_outlined, cached ? 'Сохранён в офлайн-кэш' : 'Сохранить в офлайн-кэш', cached ? Colors.greenAccent : Colors.white, () {
                Navigator.pop(ctx);
                if (!cached) { ctrl.cacheTrackOffline(t); _toast('Сохраняем трек...'); }
              }),
              const SizedBox(height: 8),
              TapScale(
                onTap: () { Navigator.pop(ctx); _confirmDeleteTrack(t); },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: cAlpha(Colors.redAccent, 0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cAlpha(Colors.redAccent, 0.30)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 19),
                      SizedBox(width: 8),
                      Text('Удалить из коллекции', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuTopTile(IconData icon, String label, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: cAlpha(Colors.white, 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cAlpha(Colors.white, 0.10)),
          ),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(height: 5),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _menuTile(IconData icon, String title, Color color, VoidCallback onTap) => ListTile(
        dense: true,
        visualDensity: const VisualDensity(vertical: -1),
        leading: Icon(icon, color: color, size: 20),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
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
            onPressed: () { Navigator.pop(ctx); widget.ctrl.deleteTrackFromLibrary(t); _toast('Трек удалён'); },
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
            onPressed: () { widget.ctrl.updateTrackNote(t, tc.text); Navigator.pop(ctx); _toast('Момент сохранён'); },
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
                  final raw = await NativeBridge.pickImageBase64();
                  if (raw == null || !mounted) return;
                  final cropped = await Navigator.of(context).push<String>(MaterialPageRoute(
                    builder: (_) => ImageCropScreen(dataUri: raw, title: 'Обложка плейлиста', aspectRatio: 1.0, circleMask: false),
                  ));
                  if (cropped != null) setS(() => pickedCover = cropped);
                },
                child: Container(
                  height: 96,
                  width: double.infinity,
                  decoration: BoxDecoration(color: cAlpha(Colors.white, 0.07), borderRadius: BorderRadius.circular(16), border: Border.all(color: cAlpha(Colors.white, 0.14))),
                  clipBehavior: Clip.antiAlias,
                  child: pickedCover != null
                      ? ElysionImage(url: pickedCover, fit: BoxFit.cover)
                      : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined, color: Colors.white60, size: 26),
                            SizedBox(height: 4),
                            Text('Выбрать и обрезать обложку', style: TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(hintText: 'Название плейлиста', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: cAlpha(Colors.white, 0.08), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(hintText: 'Описание', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: cAlpha(Colors.white, 0.08), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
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
                const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('Сначала создай плейлист в Библиотеке', style: TextStyle(color: Colors.white54))),
              ...ctrl.playlists.map((pl) => ListTile(
                    leading: ElysionImage(url: pl.coverUrl, width: 42, height: 42, radius: 10),
                    title: Text(pl.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    subtitle: Text('${ctrl.tracksForPlaylist(pl).length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ctrl.addTracksToExistingPlaylist(pl.id, trackIds);
                      setState(() { _selectMode = false; _selectedTrackIds.clear(); });
                      _toast('Добавлено в «${pl.name}»');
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
    _openPlaylistSub('История прослушиваний', widget.ctrl.historyTracks);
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
          decoration: InputDecoration(hintText: 'Например: слушаю ночью...', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: cAlpha(Colors.white, 0.08), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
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

  Future<void> _pickAndCropProfilePhoto({required bool isBanner}) async {
    final raw = await NativeBridge.pickImageBase64();
    if (raw == null || !mounted) return;
    final cropped = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => ImageCropScreen(
        dataUri: raw,
        title: isBanner ? 'Кадрирование обложки профиля' : 'Кадрирование аватара',
        aspectRatio: isBanner ? 1.65 : 1.0,
        circleMask: !isBanner,
      ),
    ));
    if (cropped != null) {
      await widget.ctrl.setProfileImageDirect(isBanner: isBanner, base64Uri: cropped);
      _toast(isBanner ? 'Фон профиля обновлён' : 'Аватар обновлён');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_subStack.isNotEmpty) {
          _popSub();
          return;
        }
        if (_selectMode) {
          setState(() { _selectMode = false; _selectedTrackIds.clear(); });
          return;
        }
        if (_tab != 0) {
          setState(() => _tab = 0);
          return;
        }
        final now = DateTime.now();
        if (now.difference(_lastBackPress).inMilliseconds < 2000) {
          SystemNavigator.pop();
        } else {
          _lastBackPress = now;
          _toast('Свайпни ещё раз, чтобы выйти');
        }
      },
      child: AnimatedBuilder(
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
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: KeyedSubtree(
                    key: ValueKey('tab_$_tab'),
                    child: _buildCurrentTab(ctrl, p),
                  ),
                ),

                if (_subStack.isNotEmpty) Positioned.fill(child: _subStack.last),

                if (_jamBannerTitle != null)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 8,
                    left: 16,
                    right: 16,
                    child: TapScale(
                      onTap: () {
                        setState(() { _subStack.clear(); _tab = 3; _jamBannerTitle = null; });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xF21B1422),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: cAlpha(p.c2, 0.55)),
                          boxShadow: [BoxShadow(color: cAlpha(Colors.black, 0.45), blurRadius: 18)],
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.headphones_rounded, color: p.c2, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_jamBannerTitle!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5)),
                                  if ((_jamBannerSub ?? '').isNotEmpty)
                                    Text(_jamBannerSub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                FloatingReactionsLayer(reactions: ctrl.floatingReactions),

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
                          colors: [Colors.transparent, cAlpha(kBgDark, 0.88), kBgDark],
                          stops: const [0.0, 0.42, 1.0],
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_selectMode) _buildCompactMultiSelectBar(ctrl, p),
                            if (!_selectMode && ctrl.currentTrack != null) _buildMiniPlayer(ctrl, p),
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
      ),
    );
  }

  // 1:1 Web v3.2 Compact Single-Row Multi-Select Bar (✕ | N | Лайк | В плейлист | Удалить)
  Widget _buildCompactMultiSelectBar(ElysionController ctrl, ElysionPalette p) {
    final ids = _selectedTrackIds.toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xF015111D),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cAlpha(Colors.white, 0.14)),
        ),
        child: Row(
          children: [
            TapScale(
              onTap: () => setState(() { _selectMode = false; _selectedTrackIds.clear(); }),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.08)),
                child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
              ),
            ),
            const SizedBox(width: 10),
            Text('${ids.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
            const Spacer(),
            _msActionBtn('Лайк', cAlpha(Colors.white, 0.10), Colors.white, () async {
              if (ids.isEmpty) return;
              await ctrl.batchLikeTracks(ids);
              setState(() { _selectMode = false; _selectedTrackIds.clear(); });
              _toast('Отмечено лайком: ${ids.length}');
            }),
            const SizedBox(width: 6),
            _msActionBtn('В плейлист', cAlpha(Colors.white, 0.14), Colors.white, () {
              if (ids.isEmpty) return;
              _showAddToPlaylistSheet(ids);
            }),
            const SizedBox(width: 6),
            _msActionBtn('Удалить', cAlpha(Colors.redAccent, 0.22), Colors.redAccent, () async {
              if (ids.isEmpty) return;
              await ctrl.batchDeleteTracks(ids);
              setState(() { _selectMode = false; _selectedTrackIds.clear(); });
              _toast('Удалено треков: ${ids.length}');
            }),
          ],
        ),
      ),
    );
  }

  Widget _msActionBtn(String label, Color bg, Color fg, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Text(label, style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      );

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
  // TAB 0: БИБЛИОТЕКА (1-line Header + Correct Genitive + Swipeable Rows + Alpha Jump)
  // =========================================================================
  Widget _buildLibraryTab(ElysionController ctrl, ElysionPalette p) {
    final user = ctrl.currentUser ?? 'he';
    final tracks = ctrl.sortedAllTracks;
    final me = ctrl.myProfile;
    final pGen = ctrl.partnerGenitive;

    final gridCards = <Widget>[
      ...ctrl.playlists.map((pl) {
        final plTracks = ctrl.tracksForPlaylist(pl);
        return PlaylistMosaicCard(
          title: pl.name,
          subtitle: '${plTracks.length} треков',
          singleCoverUrl: pl.coverUrl,
          mosaicUrls: plTracks.map((t) => t.coverUrl).toList(),
          onTap: () => _openPlaylistSub(pl.name, plTracks, playlist: pl),
        );
      }),
      PlaylistMosaicCard(
        title: 'Наши совпадения',
        subtitle: '${ctrl.matchedTracks.length} треков',
        mosaicUrls: ctrl.matchedTracks.map((t) => t.coverUrl).toList(),
        onTap: () => _openPlaylistSub('Наши совпадения', ctrl.matchedTracks),
      ),
      PlaylistMosaicCard(
        title: 'На репите',
        subtitle: '${ctrl.onRepeatTracks.length} треков',
        mosaicUrls: ctrl.onRepeatTracks.map((t) => t.coverUrl).toList(),
        onTap: () => _openPlaylistSub('На репите', ctrl.onRepeatTracks),
      ),
      PlaylistMosaicCard(
        title: 'Вкус $pGen',
        subtitle: '${ctrl.partnerDiscoveryTracks.length} открытий',
        mosaicUrls: ctrl.partnerDiscoveryTracks.map((t) => t.coverUrl).toList(),
        onTap: () => _openPlaylistSub('Вкус $pGen', ctrl.partnerDiscoveryTracks),
      ),
      PlaylistMosaicCard(
        title: 'Давно не слушали',
        subtitle: '${ctrl.forgottenTracks.length} треков',
        mosaicUrls: ctrl.forgottenTracks.map((t) => t.coverUrl).toList(),
        onTap: () => _openPlaylistSub('Давно не слушали', ctrl.forgottenTracks),
      ),
      PlaylistMosaicCard(
        title: 'Вся коллекция',
        subtitle: '${ctrl.allTracks.length} треков',
        mosaicUrls: ctrl.allTracks.map((t) => t.coverUrl).toList(),
        onTap: () => _openPlaylistSub('Вся коллекция', ctrl.allTracks),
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

    final showAlpha = ctrl.sortMode == TrackSortMode.title || ctrl.sortMode == TrackSortMode.artist;

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              color: p.c2,
              backgroundColor: const Color(0xFF1A131D),
              onRefresh: ctrl.refreshLibrary,
              child: CustomScrollView(
                controller: _libScroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 14, 14),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Библиотека',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _circleHeaderBtn(Icons.schedule_rounded, _showHistorySheet),
                          const SizedBox(width: 6),
                          _circleHeaderBtn(Icons.refresh_rounded, () { ctrl.haptic(); ctrl.refreshLibrary(); }),
                          const SizedBox(width: 6),
                          _circleHeaderBtn(Icons.add_rounded, _showCreatePlaylistDialog),
                          const SizedBox(width: 6),
                          TapScale(
                            onTap: () { ctrl.haptic(); setState(() => _tab = 4); },
                            child: ElysionAvatar(url: me?.avatarUrl, fallbackLetter: user == 'he' ? 'Р' : 'М', size: 38, borderColor: cAlpha(p.c2, 0.75), borderWidth: 1.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Общие плейлисты', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                          TapScale(
                            onTap: _showCreatePlaylistDialog,
                            child: Text('+ Создать', style: TextStyle(color: cAlpha(Colors.white, 0.78), fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.50,
                      ),
                      delegate: SliverChildBuilderDelegate((_, i) => gridCards[i], childCount: gridCards.length),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 22, 14, 12),
                      child: Row(
                        children: [
                          const Text('Все треки', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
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
                      padding: EdgeInsets.fromLTRB(14, 0, showAlpha ? 26 : 14, 175),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((_, i) {
                          final t = tracks[i];
                          final playing = ctrl.currentTrack?.id == t.id;
                          final selected = _selectedTrackIds.contains(t.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Dismissible(
                              key: ValueKey('row_${t.id}'),
                              direction: _selectMode ? DismissDirection.none : DismissDirection.horizontal,
                              confirmDismiss: (dir) async {
                                if (dir == DismissDirection.startToEnd) {
                                  ctrl.queuePlayNext(t);
                                  _toast('«${t.title}» сыграет следующим');
                                } else {
                                  ctrl.toggleLike(t);
                                }
                                return false;
                              },
                              background: Container(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(left: 18),
                                decoration: BoxDecoration(color: cAlpha(p.c1, 0.28), borderRadius: BorderRadius.circular(18)),
                                child: const Icon(Icons.queue_play_next_rounded, color: Colors.white),
                              ),
                              secondaryBackground: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 18),
                                decoration: BoxDecoration(color: cAlpha(const Color(0xFFEC4899), 0.28), borderRadius: BorderRadius.circular(18)),
                                child: const Icon(Icons.favorite_rounded, color: Color(0xFFEC4899)),
                              ),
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
                                            Row(
                                              children: [
                                                Flexible(child: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5))),
                                                if ((t.noteText ?? '').trim().isNotEmpty) ...[
                                                  const SizedBox(width: 6),
                                                  Icon(Icons.auto_awesome_rounded, color: p.c2, size: 12),
                                                ],
                                              ],
                                            ),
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
                            ),
                          );
                        }, childCount: tracks.length),
                      ),
                    ),
                ],
              ),
            ),

            // Alphabet quick jump bar when sorted by title or artist
            if (showAlpha && tracks.length > 20)
              Positioned(
                right: 2,
                top: 160,
                bottom: 180,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: 'A,D,G,K,M,P,S,T,А,Д,К,М,П,С,Я'.split(',').map((ch) => GestureDetector(
                        onTap: () {
                          final idx = tracks.indexWhere((t) {
                            final s = (ctrl.sortMode == TrackSortMode.artist ? t.artist : t.title).toUpperCase();
                            return s.startsWith(ch);
                          });
                          if (idx >= 0 && _libScroll.hasClients) {
                            _libScroll.animateTo((470.0 + idx * 74.0).clamp(0.0, _libScroll.position.maxScrollExtent), duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                          child: Text(ch, style: const TextStyle(color: Colors.white54, fontSize: 9.5, fontWeight: FontWeight.w700)),
                        ),
                      )).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _circleHeaderBtn(IconData icon, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cAlpha(Colors.white, 0.08),
            border: Border.all(color: cAlpha(Colors.white, 0.12)),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
          children: [
            const Text('Поиск', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextField(
              controller: _searchCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              onChanged: (v) => setState(() => _query = v),
              onSubmitted: (v) => ctrl.addRecentSearch(v),
              decoration: InputDecoration(
                hintText: 'Треки, исполнители, плейлисты...',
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
                      onTap: () => _openArtistSub(a.name),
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
              if (ctrl.playlists.where((pl) => pl.name.toLowerCase().contains(q)).isNotEmpty) ...[
                const Text('ПЛЕЙЛИСТЫ', style: TextStyle(color: Colors.white54, fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...ctrl.playlists.where((pl) => pl.name.toLowerCase().contains(q)).map((pl) {
                  final plTracks = ctrl.tracksForPlaylist(pl);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TapScale(
                      onTap: () => _openPlaylistSub(pl.name, plTracks, playlist: pl),
                      child: GlassCard(
                        padding: const EdgeInsets.all(10),
                        radius: 16,
                        child: Row(
                          children: [
                            ElysionImage(url: pl.coverUrl, width: 46, height: 46, radius: 10),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(pl.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  Text('${plTracks.length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),
              ],
              if (filtered.isEmpty && ctrl.playlists.where((pl) => pl.name.toLowerCase().contains(q)).isEmpty)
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
  // TAB 2: НАША ВОЛНА 4.0 (Fixed Live Shader + Opaque Backdrop + Full Web v3.2 Settings Sheet)
  // =========================================================================
  Widget _buildWaveTab(ElysionController ctrl, ElysionPalette p) {
    final t = ctrl.currentTrack;
    final user = ctrl.currentUser ?? 'he';

    return Container(
      color: kBgDark,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NativeShaderWaveBg(bass: ctrl.bassEnabled ? () => ctrl.bass : null, style: ctrl.waveBgStyle, colors4: ctrl.coverColors4, playing: ctrl.player.playing),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [cAlpha(Colors.black, 0.25), Colors.transparent, cAlpha(Colors.black, 0.42), cAlpha(kBgDark, 0.90)],
                stops: const [0.0, 0.30, 0.66, 1.0],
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
                    transform: Matrix4.identity()..translate(_waveSwipeDx * 0.70, (_waveSwipeDx.abs() * 0.08))..rotateZ(_waveSwipeDx * 0.0018),
                    transformAlignment: Alignment.center,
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
                      _waveScenarioBtn(ctrl, 'partner', 'Вкус ${ctrl.partnerGenitive}', Icons.add_circle_outline_rounded, const Color(0xFFC084FC)),
                      _waveScenarioBtn(ctrl, 'forgotten', 'Забытые\nхиты', Icons.history_rounded, const Color(0xFF38BDF8)),
                    ],
                  ),
                ),
                const SizedBox(height: 175),
              ],
            ),
          ),
        ],
      ),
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

  // 1:1 Web v3.2 Full Wave Settings Sheet
  void _openWaveSettings(ElysionController ctrl) {
    String selBal = ctrl.waveBalance;
    String selChar = ctrl.waveChar;
    String selVibe = ctrl.waveVibe;
    final p = ctrl.palette;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF815111B),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Настройка Нашей волны', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                          SizedBox(height: 2),
                          Text('Подбери идеальный баланс и настроение для вас двоих', style: TextStyle(color: Colors.white54, fontSize: 12)),
                        ],
                      ),
                    ),
                    TapScale(
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.white, 0.08)),
                        child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('БАЛАНС ПАРЫ', style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 3.3,
                  children: [
                    _waveOpt('50 на 50', selBal == '50-50', p, () => setS(() => selBal = '50-50')),
                    _waveOpt('Больше Ромы', selBal == 'mine', p, () => setS(() => selBal = 'mine')),
                    _waveOpt('Больше Маши', selBal == 'partner', p, () => setS(() => selBal = 'partner')),
                    _waveOpt('Только совпадения', selBal == 'matches', p, () => setS(() => selBal = 'matches')),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('ХАРАКТЕР', style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 3.3,
                  children: [
                    _waveOpt('Всё подряд', selChar == 'all', p, () => setS(() => selChar = 'all')),
                    _waveOpt('Любимое', selChar == 'liked', p, () => setS(() => selChar = 'liked')),
                    _waveOpt('Давно не слушали', selChar == 'forgotten', p, () => setS(() => selChar = 'forgotten')),
                    _waveOpt('Открытия', selChar == 'discovery', p, () => setS(() => selChar = 'discovery')),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('ВАЙБ', style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 3.3,
                  children: [
                    _waveOpt('Любой', selVibe == 'any', p, () => setS(() => selVibe = 'any')),
                    _waveOpt('Ночной', selVibe == 'night', p, () => setS(() => selVibe = 'night')),
                    _waveOpt('Энергичный', selVibe == 'drive', p, () => setS(() => selVibe = 'drive')),
                    _waveOpt('Спокойный', selVibe == 'chill', p, () => setS(() => selVibe = 'chill')),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('СТИЛЬ АНИМАЦИИ ВОЛНЫ', style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _waveOpt('Шёлк', ctrl.waveBgStyle == 'silk', p, () { ctrl.setWaveBgStyle('silk'); setS(() {}); })),
                    const SizedBox(width: 8),
                    Expanded(child: _waveOpt('Сияние', ctrl.waveBgStyle == 'aurora', p, () { ctrl.setWaveBgStyle('aurora'); setS(() {}); })),
                    const SizedBox(width: 8),
                    Expanded(child: _waveOpt('Пульсар', ctrl.waveBgStyle == 'pulsar', p, () { ctrl.setWaveBgStyle('pulsar'); setS(() {}); })),
                  ],
                ),
                const SizedBox(height: 18),
                TapScale(
                  onTap: () {
                    Navigator.pop(ctx);
                    ctrl.startWave(balance: selBal, charMode: selChar, vibeMode: selVibe);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(gradient: LinearGradient(colors: [p.c1, p.c2]), borderRadius: BorderRadius.circular(22)),
                    child: const Text('Запустить волну с этими настройками', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _waveOpt(String label, bool active, ElysionPalette p, VoidCallback onTap) => TapScale(
        onTap: () { widget.ctrl.haptic(); onTap(); },
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: active ? cAlpha(p.c2, 0.24) : cAlpha(Colors.white, 0.06),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? cAlpha(p.c2, 0.75) : cAlpha(Colors.white, 0.10)),
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      );

  // =========================================================================
  // TAB 3: LIVE JAM 2.0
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Live Jam', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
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
            if (ctrl.jamConnected && ctrl.currentTrack != null) ...[
              GlassCard(
                padding: const EdgeInsets.all(12),
                borderColor: cAlpha(const Color(0xFF34D399), 0.35),
                child: Row(
                  children: [
                    ElysionCover(url: ctrl.currentTrack!.coverUrl, size: 48, radius: 11),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('СЕЙЧАС В ЭФИРЕ', style: TextStyle(color: Color(0xFF34D399), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                          Text(ctrl.currentTrack!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                          Text(ctrl.currentTrack!.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: ctrl.togglePlay,
                      icon: Icon(ctrl.player.playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded, color: Colors.white, size: 34),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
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
                          ctrl.partnerOnline ? (ctrl.partnerTrackArtist ?? 'Можно слушать синхронно') : 'Как только включит трек — можно подключиться',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (ctrl.partnerOnline && ctrl.partnerTrackId != null)
                    TextButton(onPressed: ctrl.joinPartnerTrack, child: Text('Слушать', style: TextStyle(color: p.c2, fontWeight: FontWeight.w800))),
                ],
              ),
            ),
            const SizedBox(height: 14),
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
                            gradient: ctrl.jamConnected ? const LinearGradient(colors: [Color(0xFF059669), Color(0xFF10B981)]) : LinearGradient(colors: [p.c1, p.c2]),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(ctrl.jamConnected ? 'В эфире' : 'Включить Jam', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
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
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Чат и события комнаты', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (ctrl.jamMessages.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Событий и сообщений пока нет', style: TextStyle(color: Colors.white38, fontSize: 13)))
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
          decoration: BoxDecoration(color: cAlpha(Colors.white, 0.07), borderRadius: BorderRadius.circular(16), border: Border.all(color: cAlpha(Colors.white, 0.11))),
          child: Icon(icon, color: tint, size: 22),
        ),
      );

  Widget _quickPhraseChip(ElysionController ctrl, String phrase) => TapScale(
        onTap: () { ctrl.haptic(); ctrl.sendJamChat(phrase); },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(color: cAlpha(Colors.white, 0.09), borderRadius: BorderRadius.circular(18), border: Border.all(color: cAlpha(Colors.white, 0.1))),
          child: Text(phrase, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      );

  // =========================================================================
  // TAB 4: ПРОФИЛЬ (Seamless Banner + Exact Hours + CoupleHubScreen + Real Artist Portraits)
  // =========================================================================
  Widget _buildProfileTab(ElysionController ctrl, ElysionPalette p) {
    final me = ctrl.myProfile;
    final partner = ctrl.partnerProfile;
    final userName = (ctrl.currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';
    final pName = ctrl.partnerName;
    final likes = ctrl.likedTracks;
    final hours = ctrl.listeningHoursFor(me);
    final pinned = me?.pinnedTrackId != null
        ? ctrl.allTracks.cast<Track?>().firstWhere((t) => t?.id == me!.pinnedTrackId, orElse: () => null)
        : null;
    final favArtists = ctrl.topArtists.take(10).toList();

    return AmbientBackdrop(
      c1: p.c1,
      c2: p.c2,
      child: Stack(
        children: [
          // Seamless full-bleed profile banner dissolving smoothly into ambient backdrop (ZERO harsh seam!)
          if ((me?.bannerUrl ?? '').isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 320,
              child: ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Color(0x99FFFFFF), Colors.transparent],
                  stops: [0.0, 0.42, 0.72, 1.0],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: ElysionImage(url: me!.bannerUrl, fit: BoxFit.cover),
              ),
            ),
          ListView(
            padding: const EdgeInsets.only(bottom: 175),
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _bannerCircleBtn(Icons.people_outline_rounded, () => _openCoupleSub()),
                      const SizedBox(width: 10),
                      _bannerCircleBtn(Icons.settings_outlined, () => _openSettingsSub()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 54),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TapScale(
                          onTap: () => _pickAndCropProfilePhoto(isBanner: false),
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
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: TapScale(
                            onTap: () => _openPlaylistSub('Мне нравится', likes),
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
                            onTap: () => _openPartnerSub(),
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
                                    Row(
                                      children: [
                                        Text('✦ ЗАКРЕПЛЁННЫЙ ТРЕК', style: TextStyle(color: p.c2, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.9)),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: _showPinPickerSheet,
                                          child: const Icon(Icons.edit_outlined, color: Colors.white54, size: 13),
                                        ),
                                      ],
                                    ),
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
                              onTap: () => _openArtistSub(a.name),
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
        ],
      ),
    );
  }

  Widget _bannerCircleBtn(IconData icon, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(Colors.black, 0.42), border: Border.all(color: cAlpha(Colors.white, 0.18))),
          child: Icon(icon, color: Colors.white, size: 21),
        ),
      );

  Widget _profilePill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(color: cAlpha(Colors.white, 0.12), borderRadius: BorderRadius.circular(18), border: Border.all(color: cAlpha(Colors.white, 0.14))),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  // =========================================================================
  // MINI-PLAYER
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
                      child: Container(height: 2.5, decoration: BoxDecoration(gradient: LinearGradient(colors: [p.c1, p.c2]))),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Row(
                  children: [
                    ElysionCover(url: t.coverUrl, size: 46, radius: 12),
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
  // BOTTOM NAV BAR (1:1 Web v3.2 proportions — "Библиотека" fits cleanly inside capsule!)
  // =========================================================================
  Widget _buildBottomNav(ElysionController ctrl, ElysionPalette p) {
    final userName = (ctrl.currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';
    final labels = ['Библиотека', 'Поиск', 'Волна', 'Jam', userName];

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Container(
        height: 64,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xF2120E18),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: cAlpha(Colors.white, 0.13)),
        ),
        child: LayoutBuilder(
          builder: (_, c) {
            final tabW = c.maxWidth / 5;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: _tab * tabW,
                  top: 0,
                  bottom: 0,
                  width: tabW,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [cAlpha(p.c2, 0.30), cAlpha(p.c1, 0.18)],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: cAlpha(p.c2, 0.45)),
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
                      iconW = Icon(Icons.search_rounded, color: col, size: 20);
                    } else if (i == 2) {
                      iconW = ElysionWaveIcon(color: col, size: 20);
                    } else if (i == 3) {
                      iconW = Icon(Icons.headphones_outlined, color: col, size: 20);
                    } else {
                      iconW = Icon(Icons.person_outline_rounded, color: col, size: 20);
                    }

                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () { ctrl.haptic(); setState(() { _subStack.clear(); _tab = i; }); },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              iconW,
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  labels[i],
                                  maxLines: 1,
                                  style: TextStyle(color: active ? Colors.white : Colors.white54, fontSize: 10.0, fontWeight: active ? FontWeight.w700 : FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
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
