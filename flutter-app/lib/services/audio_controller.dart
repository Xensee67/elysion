import 'dart:async';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../theme/elysion_theme.dart';
import 'api_service.dart';
import 'live_jam_service.dart';
import 'native_bridge.dart';

class ElysionAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player;
  VoidCallback? onNext;
  VoidCallback? onPrev;

  ElysionAudioHandler(this.player) {
    player.playbackEventStream.map(_transformEvent).pipe(playbackState);
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: player.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: event.currentIndex,
    );
  }

  void setCurrentMediaItem(Track t) {
    final cUrl = t.coverUrl;
    final art = (cUrl.startsWith('http://') || cUrl.startsWith('https://')) ? Uri.tryParse(cUrl) : null;
    mediaItem.add(MediaItem(
      id: t.id,
      title: t.title,
      artist: t.artist,
      album: 'Elysion',
      duration: t.duration > 0 ? Duration(seconds: t.duration) : player.duration,
      artUri: art,
    ));
  }

  @override Future<void> play() => player.play();
  @override Future<void> pause() => player.pause();
  @override Future<void> seek(Duration position) => player.seek(position);
  @override Future<void> skipToNext() async => onNext?.call();
  @override Future<void> skipToPrevious() async => onPrev?.call();
}

class ElysionController extends ChangeNotifier {
  final AndroidEqualizer _equalizer = AndroidEqualizer();
  late final AudioPlayer player;
  late final ElysionAudioHandler audioHandler;
  final LiveJamService jam = LiveJamService();

  bool loading = true;
  String? errorMsg;

  String? currentUser; // 'he' | 'she'
  String pinCode = '1234';
  bool pinVerified = false;

  String paletteId = kDefaultPaletteId;
  String playerBgMode = 'silk'; // 'mesh' | 'silk' | 'bloom' | 'static'
  String waveBgStyle = 'silk'; // 'silk' | 'aurora' | 'pulsar'
  String waveScenario = 'couple'; // 'couple' | 'drive' | 'partner' | 'forgotten'
  String waveBalance = '50-50'; // '50-50' | 'mine' | 'partner' | 'matches'
  String waveChar = 'all'; // 'all' | 'liked' | 'forgotten' | 'discovery'
  String waveVibe = 'any'; // 'any' | 'night' | 'drive' | 'chill'
  bool infiniteWave = true;
  bool usedSlowed = false;
  bool usedJam = false;
  final Map<String, String> artistPhotoCache = {};
  String? waveSeedTrackId;
  String? waveSeedTitle;

  // Settings (1:1 with Web v3.2 + Native)
  bool swipeCoverEnabled = true;
  bool autoOpenLyrics = false;
  bool disableHaptics = false;
  bool keepScreenOn = false;
  bool parallaxEnabled = true;
  bool bassEnabled = false;
  double bass = 0;
  Timer? _bassTimer;
  bool _readingBass = false;
  static const _bassChannel = MethodChannel('com.elysion.native/bridge');

  Future<bool> enableBass(bool on) async {
    if (on && !(await Permission.microphone.request()).isGranted) return false;
    _configureBass(on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('elysion_bass', on);
    notifyListeners();
    return true;
  }

  void _configureBass(bool on) {
    _bassTimer?.cancel();
    bassEnabled = on;
    bass = 0;
    if (!on) { _bassChannel.invokeMethod<void>('releaseBass'); return; }
    _bassTimer = Timer.periodic(const Duration(milliseconds: 65), (_) async {
      if (_readingBass) return;
      _readingBass = true;
      try {
        final id = player.androidAudioSessionId;
        final sample = player.playing && id != null && id > 0
            ? await _bassChannel.invokeMethod<double>('readBass', id) : 0.0;
        bass += ((sample ?? 0) - bass) * 0.45;
      } on PlatformException { bass = 0; } finally { _readingBass = false; }
    });
  }

  List<double> eqGains = [];
  String eqPreset = 'normal'; // 'normal' | 'bass' | 'vocal' | 'night'
  String sleepMode = 'off'; // 'off' | '15' | '30' | '60' | 'track'
  int crossfadeSec = 0; // 0 | 3 | 5 | 8
  bool _crossfadeTriggered = false;
  Timer? _cfFadeTimer;
  String offlineBatchStatus = '';
  void Function(String title, String subtitle)? onJamBanner;
  Track? _statsActiveTrack;
  final _heard = Stopwatch();

  List<Track> allTracks = [];
  List<ElysionPlaylist> playlists = [];
  Map<String, List<String>> playlistTrackIds = {};
  Map<String, UserProfile> profiles = {};

  List<Track> queue = [];
  int currentIndex = -1;
  String queueSource = 'Вся коллекция';
  bool shuffle = false;
  int repeatMode = 0; // 0 off, 1 all, 2 one
  double playbackSpeed = 1.0;

  // Play history & repeat counters
  final List<String> playHistoryIds = [];
  final Map<String, int> playCounts = {};
  TrackSortMode sortMode = TrackSortMode.defaultOrder;

  // Live 4-color cover palette
  List<Color> coverColors4 = const [
    Color(0xFFC24A34),
    Color(0xFF9C2944),
    Color(0xFF28121B),
    Color(0xFFD66048),
  ];

  // Offline Cache
  Directory? _cacheDir;
  final Set<String> cachedTrackIds = {};
  int cacheSizeBytes = 0;

  // Sleep Timer
  Timer? _sleepTimer;
  Timer? _fadeTimer;
  DateTime? sleepEndTime;

  // HD Cover batch refresh status
  bool refreshingCovers = false;
  String coverRefreshStatus = '';

  // Wave 4.0 Session Skip Adaptation
  final Set<String> _recentPlayedIds = {};
  final Map<String, int> _sessionArtistPenalty = {};
  DateTime? _trackStartedAt;

  // Live Jam 2.0 state
  bool jamConnected = false;
  bool partnerOnline = false;
  String? partnerTrackTitle;
  String? partnerTrackArtist;
  String? partnerTrackId;
  final List<JamMessage> jamMessages = [];
  final List<FloatingReaction> floatingReactions = [];
  int _reactionSeq = 0;
  bool _applyingRemoteJam = false;

  // Lyrics cache
  final Map<String, LyricsData> _lyricsCache = {};
  LyricsData? currentLyrics;
  bool lyricsLoading = false;

  // Recent searches
  List<String> recentSearches = [];

  // Navigation trigger from native shortcuts / widgets
  void Function(int tabIndex)? onRequestTab;
  void Function()? onRequestOpenLikes;

  ElysionPalette get palette => paletteById(paletteId);
  Track? get currentTrack => (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;
  UserProfile? get myProfile => profiles[currentUser ?? 'he'];
  UserProfile? get partnerProfile => profiles[(currentUser ?? 'he') == 'he' ? 'she' : 'he'];
  String get partnerName => (currentUser ?? 'he') == 'he' ? 'Маша' : 'Рома';
  String get partnerGenitive => (currentUser ?? 'he') == 'he' ? 'Маши' : 'Ромы';

  int listeningHoursFor(UserProfile? prof) {
    if (prof == null) return 0;
    final secSum = prof.artistSec.values.fold<int>(0, (s, v) => s + v);
    if (secSum > 0) return (secSum / 3600.0).round();
    return ((prof.totalPlays * 180) / 3600.0).round();
  }

  List<Track> get likedTracks => allTracks.where((t) => t.isLikedBy(currentUser ?? 'he')).toList();
  List<Track> get partnerLikedTracks => allTracks.where((t) => t.isLikedBy((currentUser ?? 'he') == 'he' ? 'she' : 'he')).toList();
  List<Track> get matchedTracks => allTracks.where((t) => t.isMatch).toList();
  List<Track> get partnerDiscoveryTracks {
    final me = currentUser ?? 'he';
    final partner = me == 'he' ? 'she' : 'he';
    return allTracks.where((t) => t.isLikedBy(partner) && !t.isLikedBy(me)).toList();
  }

  List<Track> get onRepeatTracks {
    if (playCounts.isEmpty) {
      return allTracks.where((t) => t.isLikedBy(currentUser ?? 'he')).take(20).toList();
    }
    final byId = {for (final t in allTracks) t.id: t};
    final sorted = playCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final res = sorted.map((e) => byId[e.key]).whereType<Track>().take(25).toList();
    return res.isNotEmpty ? res : likedTracks.take(20).toList();
  }

  List<Track> get forgottenTracks {
    final recent = playHistoryIds.take(30).toSet();
    final cand = allTracks.where((t) => !recent.contains(t.id)).toList();
    return (cand.isNotEmpty ? cand : allTracks).reversed.take(40).toList();
  }

  List<Track> get historyTracks {
    final byId = {for (final t in allTracks) t.id: t};
    return playHistoryIds.map((id) => byId[id]).whereType<Track>().toList();
  }

  List<Track> get sortedAllTracks {
    final list = List<Track>.from(allTracks);
    switch (sortMode) {
      case TrackSortMode.defaultOrder:
        return list;
      case TrackSortMode.newest:
        return list;
      case TrackSortMode.title:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        return list;
      case TrackSortMode.artist:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        return list;
      case TrackSortMode.likedFirst:
        final u = currentUser ?? 'he';
        list.sort((a, b) => (b.isLikedBy(u) ? 1 : 0).compareTo(a.isLikedBy(u) ? 1 : 0));
        return list;
    }
  }

  void haptic({bool heavy = false}) {
    if (disableHaptics) return;
    if (heavy) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> init() async {
    player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
    );

    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    audioHandler = await AudioService.init(
      builder: () => ElysionAudioHandler(player),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.elysion.native.channel.audio',
        androidNotificationChannelName: 'Elysion',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
    audioHandler.onNext = () => nextTrack(manualSkip: true);
    audioHandler.onPrev = prevTrack;

    final prefs = await SharedPreferences.getInstance();
    currentUser = prefs.getString('elysion_user');
    pinCode = prefs.getString('elysion_pin') ?? '1234';
    pinVerified = prefs.getBool('elysion_pin_ok') ?? false;
    paletteId = prefs.getString('elysion_palette') ?? kDefaultPaletteId;
    playerBgMode = prefs.getString('elysion_player_bg') ?? 'silk';
    waveBgStyle = prefs.getString('elysion_wave_bg') ?? 'silk';
    swipeCoverEnabled = prefs.getBool('elysion_swipe_cover') ?? true;
    autoOpenLyrics = prefs.getBool('elysion_auto_lyrics') ?? false;
    disableHaptics = prefs.getBool('elysion_no_haptics') ?? false;
    keepScreenOn = prefs.getBool('elysion_keep_screen') ?? false;
    parallaxEnabled = prefs.getBool('elysion_parallax') ?? true;
    if (prefs.getBool('elysion_bass') == true && await Permission.microphone.isGranted) _configureBass(true);
    eqPreset = prefs.getString('elysion_eq') ?? 'normal';
    crossfadeSec = prefs.getInt('elysion_crossfade') ?? 0;
    recentSearches = prefs.getStringList('elysion_recent_search') ?? [];
    infiniteWave = prefs.getBool('elysion_infinite_wave') ?? true;
    usedSlowed = prefs.getBool('elysion_used_slowed') ?? false;
    usedJam = prefs.getBool('elysion_used_jam') ?? false;
    final rawArtistPics = prefs.getString('elysion_artist_photos');
    if (rawArtistPics != null) {
      try {
        final d = jsonDecode(rawArtistPics) as Map<String, dynamic>;
        d.forEach((k, v) { if (v is String && v.isNotEmpty) artistPhotoCache[k] = v; });
      } catch (_) {}
    }
    final savedHist = prefs.getStringList('elysion_history') ?? [];
    playHistoryIds.addAll(savedHist);
    final rawCounts = prefs.getString('elysion_play_counts');
    if (rawCounts != null) {
      try {
        final decoded = jsonDecode(rawCounts) as Map<String, dynamic>;
        decoded.forEach((k, v) { if (v is num) playCounts[k] = v.toInt(); });
      } catch (_) {}
    }

    coverColors4 = ElysionApi.buildContrasting4(palette.c1, palette.c2, palette.c1);
    await _initCacheDir();

    player.positionStream.listen((pos) {
      final duration = player.duration;
      if (crossfadeSec > 0 && player.playing && duration != null && duration.inSeconds > crossfadeSec + 6) {
        final remaining = (duration - pos).inMilliseconds;
        final fade = remaining <= crossfadeSec * 1000;
        if (fade || _crossfadeTriggered) {
          player.setVolume(fade ? (remaining / (crossfadeSec * 1000)).clamp(0.05, 1.0) : 1.0);
        }
        _crossfadeTriggered = fade;
      }
    });

    player.playerStateStream.listen((st) {
      if (st.playing && st.processingState == ProcessingState.ready) {
        _heard.start();
      } else {
        _heard.stop();
      }
      if (st.processingState == ProcessingState.completed) {
        if (sleepMode == 'track') {
          sleepMode = 'off';
          player.pause();
          notifyListeners();
          return;
        }
        nextTrack(manualSkip: false);
      }
      _syncWidget();
      notifyListeners();
    });

    jam.onStatusChanged = (ok) {
      jamConnected = ok;
      if (ok) {
        jam.broadcast({'action': 'ping_sync', 'from': currentUser});
      }
      notifyListeners();
    };
    jam.onEvent = _handleJamEvent;

    NativeBridge.listenNativeActions(_handleNativeAction);

    await refreshLibrary();
    await applyEqPreset(eqPreset, persist: false);
    final lastId = prefs.getString('elysion_last_track_id');
    if (lastId != null && allTracks.isNotEmpty) {
      final idx = allTracks.indexWhere((t) => t.id == lastId);
      if (idx >= 0) {
        queue = List.from(allTracks);
        currentIndex = idx;
        queueSource = 'Вся коллекция';
        final t = allTracks[idx];
        audioHandler.setCurrentMediaItem(t);
        ElysionApi.extractCover4Colors(t.coverUrl, palette.c1, palette.c2).then((cols) {
          if (currentTrack?.id == t.id) { coverColors4 = cols; notifyListeners(); }
        });
        notifyListeners();
      }
    }
    _prefetchTopArtistPhotos();

    final initAct = await NativeBridge.getInitialAction();
    if (initAct != null) {
      _handleNativeAction(initAct);
    }
  }

  void _handleNativeAction(String act) {
    if (act == 'toggle') {
      togglePlay();
    } else if (act == 'next') {
      nextTrack(manualSkip: true);
    } else if (act == 'wave') {
      onRequestTab?.call(2);
      if (currentTrack == null || !player.playing) {
        startWave(scenario: waveScenario);
      }
    } else if (act == 'likes') {
      onRequestTab?.call(0);
      onRequestOpenLikes?.call();
    } else if (act == 'jam') {
      onRequestTab?.call(3);
    }
  }

  void _syncWidget() {
    final t = currentTrack;
    NativeBridge.updateWidget(
      title: t?.title ?? 'Elysion',
      artist: t?.artist ?? 'Твоя коллекция',
      isPlaying: player.playing,
      coverUrl: t?.coverUrl ?? '',
    );
  }

  Future<void> _initCacheDir() async {
    try {
      final base = await getApplicationDocumentsDirectory();
      _cacheDir = Directory('${base.path}/elysion_audio_cache');
      if (!await _cacheDir!.exists()) await _cacheDir!.create(recursive: true);
      await _scanCache();
      await _loadDiskLyricsCache();
    } catch (_) {}
  }

  Future<void> _scanCache() async {
    cachedTrackIds.clear();
    int total = 0;
    if (_cacheDir != null && await _cacheDir!.exists()) {
      await for (final f in _cacheDir!.list()) {
        if (f is File && f.path.endsWith('.mp3')) {
          final id = f.uri.pathSegments.last.replaceAll('.mp3', '');
          cachedTrackIds.add(id);
          total += await f.length();
        }
      }
    }
    cacheSizeBytes = total;
    notifyListeners();
  }

  Future<void> clearAudioCache() async {
    if (_cacheDir != null && await _cacheDir!.exists()) {
      await for (final f in _cacheDir!.list()) {
        try { await f.delete(); } catch (_) {}
      }
    }
    await _scanCache();
      await _loadDiskLyricsCache();
  }

  Future<void> cacheTrackOffline(Track t) async {
    if (_cacheDir == null || cachedTrackIds.contains(t.id)) return;
    try {
      final file = File('${_cacheDir!.path}/${t.id}.mp3');
      if (await file.exists()) { cachedTrackIds.add(t.id); notifyListeners(); return; }
      final res = await http.get(Uri.parse(t.streamUrl)).timeout(const Duration(seconds: 25));
      if (res.statusCode == 200 && res.bodyBytes.length > 8192) {
        await file.writeAsBytes(res.bodyBytes);
        cachedTrackIds.add(t.id);
        cacheSizeBytes += res.bodyBytes.length;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> refreshLibrary() async {
    loading = true;
    errorMsg = null;
    notifyListeners();
    try {
      final res = await Future.wait([
        ElysionApi.fetchTracks(),
        ElysionApi.fetchPlaylists(),
        ElysionApi.fetchPlaylistTracks(),
        ElysionApi.fetchProfiles(),
      ]);
      allTracks = res[0] as List<Track>;
      playlists = res[1] as List<ElysionPlaylist>;
      playlistTrackIds = res[2] as Map<String, List<String>>;
      profiles = res[3] as Map<String, UserProfile>;
      if (queue.isEmpty && allTracks.isNotEmpty) {
        queue = List.from(allTracks);
      }
    } catch (e) {
      errorMsg = 'Не удалось загрузить библиотеку: $e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> completeLogin(String user) async {
    currentUser = user;
    pinVerified = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_user', user);
    await prefs.setBool('elysion_pin_ok', true);
    notifyListeners();
  }

  Future<void> setPinCode(String newPin) async {
    pinCode = newPin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_pin', newPin);
    notifyListeners();
  }

  Future<void> logout() async {
    currentUser = null;
    pinVerified = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('elysion_user');
    await prefs.setBool('elysion_pin_ok', false);
    notifyListeners();
  }

  Future<void> setPalette(String id) async {
    paletteId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_palette', id);
    if (currentTrack == null) {
      coverColors4 = ElysionApi.buildContrasting4(palette.c1, palette.c2, palette.c1);
    }
    notifyListeners();
  }

  Future<void> setPlayerBgMode(String mode) async {
    playerBgMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_player_bg', mode);
    notifyListeners();
  }

  Future<void> setWaveBgStyle(String style) async {
    waveBgStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_wave_bg', style);
    notifyListeners();
  }

  Future<void> setBoolSetting(String key, bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, val);
    switch (key) {
      case 'elysion_swipe_cover': swipeCoverEnabled = val; break;
      case 'elysion_auto_lyrics': autoOpenLyrics = val; break;
      case 'elysion_no_haptics': disableHaptics = val; break;
      case 'elysion_keep_screen': keepScreenOn = val; break;
      case 'elysion_parallax': parallaxEnabled = val; break;
    }
    notifyListeners();
  }

  Future<void> applyEqPreset(String preset, {bool persist = true}) async {
    eqPreset = preset;
    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('elysion_eq', preset);
    }
    try {
      final params = await _equalizer.parameters;
      final bands = params.bands;
      if (bands.isNotEmpty) {
        final mn = params.minDecibels;
        final mx = params.maxDecibels;
        double clampDb(double v) => v.clamp(mn, mx);
        await _equalizer.setEnabled(preset != 'normal');
        final gains = <double>[];
        for (int i = 0; i < bands.length; i++) {
          final frac = bands.length > 1 ? i / (bands.length - 1) : 0.5;
          double gain = 0.0;
          if (preset == 'bass') {
            gain = frac < 0.35 ? 4.5 : (frac < 0.6 ? 1.2 : 0.0);
          } else if (preset == 'vocal') {
            gain = (frac >= 0.3 && frac <= 0.75) ? 3.5 : -1.0;
          } else if (preset == 'night') {
            gain = frac < 0.3 ? -2.0 : (frac > 0.7 ? -2.5 : 1.5);
          }
          await bands[i].setGain(clampDb(gain));
          gains.add(clampDb(gain));
        }
        eqGains = gains;
      }
    } catch (_) {}
    notifyListeners();
  }

  void setSortMode(TrackSortMode mode) {
    sortMode = mode;
    notifyListeners();
  }

  void addRecentSearch(String q) async {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    recentSearches.remove(trimmed);
    recentSearches.insert(0, trimmed);
    if (recentSearches.length > 8) recentSearches = recentSearches.take(8).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('elysion_recent_search', recentSearches);
    notifyListeners();
  }

  void clearRecentSearches() async {
    recentSearches.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('elysion_recent_search');
    notifyListeners();
  }

  List<Track> tracksForPlaylist(ElysionPlaylist p) {
    final ids = playlistTrackIds[p.id] ?? [];
    final byId = {for (final t in allTracks) t.id: t};
    return ids.map((id) => byId[id]).whereType<Track>().toList();
  }

  List<ArtistSummary> get topArtists {
    final counts = <String, int>{};
    final covers = <String, String>{};
    for (final t in allTracks) {
      for (final a in t.artistsList) {
        counts[a] = (counts[a] ?? 0) + 1;
        if (!covers.containsKey(a) && t.coverUrl.isNotEmpty) covers[a] = t.coverUrl;
      }
    }
    final secMap = myProfile?.artistSec ?? {};
    final list = counts.entries
        .map((e) => ArtistSummary(
              name: e.key,
              trackCount: e.value,
              listenSec: secMap[e.key] ?? 0,
              coverUrl: artistPhotoCache[e.key] ?? covers[e.key] ?? '',
            ))
        .toList();
    list.sort((a, b) {
      final c = b.listenSec.compareTo(a.listenSec);
      return c != 0 ? c : b.trackCount.compareTo(a.trackCount);
    });
    return list;
  }

  Future<void> playFromList(List<Track> list, int index, {String source = 'Коллекция', bool broadcastJam = true}) async {
    if (list.isEmpty || index < 0 || index >= list.length) return;
    queue = List.from(list);
    currentIndex = index;
    queueSource = source;
    await _loadAndPlayCurrent(broadcastJam: broadcastJam);
  }

  Future<void> _loadAndPlayCurrent({bool broadcastJam = true}) async {
    _cfFadeTimer?.cancel();
    _flushCloudListeningStats();
    final t = currentTrack;
    if (t == null) return;
    _statsActiveTrack = t;
    _heard.reset();
    _crossfadeTriggered = false;
    _trackStartedAt = DateTime.now();
    _recentPlayedIds.add(t.id);
    if (_recentPlayedIds.length > 25) _recentPlayedIds.remove(_recentPlayedIds.first);

    // Record history & repeat count
    playHistoryIds.remove(t.id);
    playHistoryIds.insert(0, t.id);
    if (playHistoryIds.length > 60) playHistoryIds.removeRange(60, playHistoryIds.length);
    playCounts[t.id] = (playCounts[t.id] ?? 0) + 1;
    SharedPreferences.getInstance().then((prefs) {
      prefs.setStringList('elysion_history', playHistoryIds);
      prefs.setString('elysion_last_track_id', t.id);
      prefs.setString('elysion_play_counts', jsonEncode(playCounts));
    });

    lyricsLoading = false;
    currentLyrics = _lyricsCache[t.id];
    audioHandler.setCurrentMediaItem(t);
    _syncWidget();
    notifyListeners();

    // Extract calibrated 4-color cover palette asynchronously
    ElysionApi.extractCover4Colors(t.coverUrl, palette.c1, palette.c2).then((cols) {
      if (currentTrack?.id == t.id) {
        coverColors4 = cols;
        notifyListeners();
      }
    });

    try {
      await player.setVolume(1.0);
      final cachedFile = _cacheDir != null ? File('${_cacheDir!.path}/${t.id}.mp3') : null;
      if (cachedFile != null && await cachedFile.exists()) {
        await player.setFilePath(cachedFile.path);
      } else {
        await player.setUrl(t.streamUrl);
        cacheTrackOffline(t);
      }
      await player.setSpeed(playbackSpeed);
      if (crossfadeSec > 0) {
        await player.setVolume(0.05);
        unawaited(player.play().catchError((Object e) { debugPrint('Playback error: $e'); }));
        _runFadeIn();
      } else {
        await player.setVolume(1.0);
        unawaited(player.play().catchError((Object e) { debugPrint('Playback error: $e'); }));
      }
      _syncWidget();
      _prefetchNextTwo();
      if (broadcastJam && jamConnected && !_applyingRemoteJam) {
        _broadcastJamState();
      }
    } catch (e) {
      debugPrint('Audio load error: $e');
    }
    notifyListeners();
  }

  Future<void> togglePlay() async {
    haptic();
    if (currentTrack == null && allTracks.isNotEmpty) {
      await playFromList(allTracks, 0, source: 'Вся коллекция');
      return;
    }
    if (player.playing) {
      await player.pause();
    } else {
      unawaited(player.play().catchError((Object e) { debugPrint('Playback error: $e'); }));
    }
    _syncWidget();
    if (jamConnected && !_applyingRemoteJam) _broadcastJamState();
    notifyListeners();
  }

  Future<void> nextTrack({bool manualSkip = false}) async {
    if (queue.isEmpty) return;
    if (manualSkip && currentTrack != null && _trackStartedAt != null) {
      final elapsed = DateTime.now().difference(_trackStartedAt!).inSeconds;
      if (elapsed < 12) {
        for (final a in currentTrack!.artistsList) {
          _sessionArtistPenalty[a] = (_sessionArtistPenalty[a] ?? 0) + 1;
        }
        _adaptWaveTailPreservingNext();
      }
    }
    if (repeatMode == 2 && !manualSkip) {
      await player.setVolume(1.0);
      await player.seek(Duration.zero);
      unawaited(player.play().catchError((Object e) { debugPrint('Playback error: $e'); }));
      return;
    }
    if (shuffle && queue.length > 1) {
      currentIndex = Random().nextInt(queue.length);
    } else if (currentIndex + 1 < queue.length) {
      currentIndex++;
    } else if (repeatMode == 1) {
      currentIndex = 0;
    } else if (infiniteWave && allTracks.isNotEmpty) {
      final pool = allTracks.where((x) => !_recentPlayedIds.contains(x.id)).toList();
      final pick = (pool.isNotEmpty ? pool : allTracks)[Random().nextInt((pool.isNotEmpty ? pool : allTracks).length)];
      queue.add(pick);
      currentIndex = queue.length - 1;
    } else {
      return;
    }
    await _loadAndPlayCurrent();
  }

  Future<void> prevTrack() async {
    if (queue.isEmpty) return;
    if (player.position.inSeconds > 3) {
      await player.seek(Duration.zero);
      return;
    }
    if (currentIndex > 0) {
      currentIndex--;
    } else {
      currentIndex = queue.length - 1;
    }
    await _loadAndPlayCurrent();
  }

  Future<void> seek(Duration d) async {
    await player.seek(d);
    if (jamConnected && !_applyingRemoteJam) _broadcastJamState();
  }

  void toggleShuffle() { haptic(); shuffle = !shuffle; notifyListeners(); }
  void cycleRepeat() { haptic(); repeatMode = (repeatMode + 1) % 3; notifyListeners(); }

  Future<void> setSpeed(double s) async {
    playbackSpeed = s;
    if ((s - 0.85).abs() < 0.05 && !usedSlowed) {
      usedSlowed = true;
      SharedPreferences.getInstance().then((p) => p.setBool('elysion_used_slowed', true));
    }
    await player.setSpeed(s);
    if (jamConnected && !_applyingRemoteJam) _broadcastJamState();
    notifyListeners();
  }

  void setSleepMode(String mode) {
    _sleepTimer?.cancel();
    _fadeTimer?.cancel();
    sleepMode = mode;
    sleepEndTime = null;
    player.setVolume(1.0);
    if (mode == '15' || mode == '30' || mode == '60') {
      final mins = int.parse(mode);
      sleepEndTime = DateTime.now().add(Duration(minutes: mins));
      final fadeStart = Duration(seconds: mins * 60 - 10);
      _fadeTimer = Timer(fadeStart, () {
        double v = 1.0;
        Timer.periodic(const Duration(seconds: 1), (t) {
          v = (v - 0.1).clamp(0.0, 1.0);
          player.setVolume(v);
          if (v <= 0.01) t.cancel();
        });
      });
      _sleepTimer = Timer(Duration(minutes: mins), () {
        player.pause();
        player.setVolume(1.0);
        sleepMode = 'off';
        sleepEndTime = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> toggleLike(Track t) async {
    haptic();
    final u = currentUser ?? 'he';
    final nextVal = !t.isLikedBy(u);
    if (u == 'he') { t.likedHe = nextVal; } else { t.likedShe = nextVal; }
    notifyListeners();
    try { await ElysionApi.updateTrackLike(t.id, u, nextVal); } catch (_) {}
  }

  Future<void> pinTrack(Track t) async {
    final u = currentUser ?? 'he';
    profiles[u]?.pinnedTrackId = t.id;
    notifyListeners();
    try { await ElysionApi.updateProfileFields(u, {'pinned_track_id': t.id}); } catch (_) {}
  }

  Future<void> updateStatus(String text) async {
    final u = currentUser ?? 'he';
    profiles[u]?.statusText = text;
    notifyListeners();
    try { await ElysionApi.updateProfileFields(u, {'status_text': text}); } catch (_) {}
  }

  Future<void> updateProfileImage({required bool isBanner}) async {
    final b64 = await NativeBridge.pickImageBase64();
    if (b64 == null || b64.isEmpty) return;
    final u = currentUser ?? 'he';
    if (isBanner) {
      profiles[u]?.bannerUrl = b64;
      notifyListeners();
      await ElysionApi.updateProfileFields(u, {'banner_url': b64});
    } else {
      profiles[u]?.avatarUrl = b64;
      notifyListeners();
      await ElysionApi.updateProfileFields(u, {'avatar_url': b64});
    }
  }

  Future<void> updateTrackNote(Track t, String note) async {
    final u = currentUser ?? 'he';
    t.noteText = note.trim().isEmpty ? null : note.trim();
    t.noteAuthor = t.noteText != null ? u : null;
    notifyListeners();
    try {
      await ElysionApi.updateTrackFields(t.id, {'note_text': t.noteText, 'note_author': t.noteAuthor});
    } catch (_) {}
  }

  Future<void> deleteTrackFromLibrary(Track t) async {
    allTracks.removeWhere((x) => x.id == t.id);
    queue.removeWhere((x) => x.id == t.id);
    notifyListeners();
    try { await ElysionApi.deleteTrack(t.id); } catch (_) {}
  }

  Future<ElysionPlaylist?> createNewPlaylist(String name, String desc, {String? coverBase64}) async {
    final pl = await ElysionApi.createPlaylist(
      name: name,
      description: desc,
      createdBy: currentUser ?? 'he',
      coverUrl: coverBase64,
    );
    if (pl != null) {
      playlists.add(pl);
      playlistTrackIds[pl.id] = [];
      notifyListeners();
    }
    return pl;
  }

  Future<void> addTracksToExistingPlaylist(String playlistId, List<String> trackIds) async {
    final existing = playlistTrackIds[playlistId] ?? [];
    final toAdd = trackIds.where((id) => !existing.contains(id)).toList();
    if (toAdd.isEmpty) return;
    playlistTrackIds[playlistId] = [...existing, ...toAdd];
    notifyListeners();
    await ElysionApi.addTracksToPlaylist(playlistId, toAdd, existing.length);
  }

  Future<void> batchRefreshCovers({required bool onlyEmpty}) async {
    if (refreshingCovers) return;
    refreshingCovers = true;
    coverRefreshStatus = 'Подбираем HD-обложки...';
    notifyListeners();
    int updated = 0;
    final targets = onlyEmpty
        ? allTracks.where((t) => (t.rawCoverUrl ?? '').trim().isEmpty).toList()
        : List<Track>.from(allTracks);
    for (int i = 0; i < targets.length; i++) {
      final t = targets[i];
      coverRefreshStatus = 'Обложка ${i + 1} из ${targets.length}...';
      notifyListeners();
      final url = await ElysionApi.searchHdCover(t.artist, t.title);
      if (url != null && url.isNotEmpty) {
        t.rawCoverUrl = url;
        updated++;
        await ElysionApi.updateTrackFields(t.id, {'cover_url': url});
      }
    }
    refreshingCovers = false;
    coverRefreshStatus = 'Обновлено обложек: $updated';
    notifyListeners();
  }

  // WAVE 4.0 ENGINE
  void startWave({String? scenario, String? balance, String? charMode, String? vibeMode, Track? seedTrack}) {
    if (allTracks.isEmpty) return;
    if (scenario != null) waveScenario = scenario;
    if (balance != null) waveBalance = balance;
    if (charMode != null) waveChar = charMode;
    if (vibeMode != null) waveVibe = vibeMode;
    waveSeedTrackId = seedTrack?.id;
    waveSeedTitle = seedTrack?.title;

    final me = currentUser ?? 'he';
    final partner = me == 'he' ? 'she' : 'he';
    final rng = Random();

    Set<String> coOccurred = {};
    if (seedTrack != null) {
      for (final ids in playlistTrackIds.values) {
        if (ids.contains(seedTrack.id)) coOccurred.addAll(ids);
      }
    }

    final scored = <MapEntry<Track, double>>[];
    for (final t in allTracks) {
      if (seedTrack != null && t.id == seedTrack.id) continue;
      double s = 1.0 + rng.nextDouble() * 1.4;
      final myLike = t.isLikedBy(me);
      final pLike = t.isLikedBy(partner);

      if (waveBalance == 'mine' && myLike) s += 3.2;
      if (waveBalance == 'partner' && pLike) s += 3.2;
      if (waveBalance == '50-50' && (myLike || pLike)) s += 2.2;
      if (waveBalance == 'matches') { s += t.isMatch ? 6.0 : -3.0; }
      if (waveChar == 'liked' && myLike) s += 3.0;
      if (waveChar == 'forgotten' && !_recentPlayedIds.contains(t.id)) s += 3.2;
      if (waveChar == 'discovery' && pLike && !myLike) s += 4.2;
      if (waveVibe != 'any' && t.mood == waveVibe) s += 3.5;
      if (t.isMatch) s += 1.6;

      if (waveScenario == 'couple') {
        if (t.isMatch) s += 4.0;
        if (t.mood == 'night' || t.mood == 'chill') s += 1.8;
      } else if (waveScenario == 'drive') {
        if (t.mood == 'drive' || t.mood == 'hype') s += 3.5;
        if (myLike) s += 1.5;
      } else if (waveScenario == 'partner') {
        if (pLike && !myLike) s += 5.5;
      } else if (waveScenario == 'forgotten') {
        if (!_recentPlayedIds.contains(t.id)) s += 3.0;
      }

      if (seedTrack != null) {
        final seedArtists = seedTrack.artistsList.map((a) => a.toLowerCase()).toSet();
        if (t.artistsList.any((a) => seedArtists.contains(a.toLowerCase()))) s += 6.0;
        if (coOccurred.contains(t.id)) s += 3.5;
        if (seedTrack.mood != null && t.mood == seedTrack.mood) s += 1.8;
      }

      if (_recentPlayedIds.contains(t.id)) s -= 4.5;
      for (final a in t.artistsList) {
        final pen = _sessionArtistPenalty[a] ?? 0;
        if (pen > 0) s -= pen * 3.0;
      }
      scored.add(MapEntry(t, s));
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    final list = <Track>[];
    if (seedTrack != null) list.add(seedTrack);
    list.addAll(scored.take(40).map((e) => e.key));

    final label = seedTrack != null
        ? 'Волна по треку · ${seedTrack.title}'
        : 'Наша волна · ${waveScenario == 'partner' ? 'Вкус $partnerGenitive' : waveBalance}';
    playFromList(list, 0, source: label);
  }

  void _adaptWaveTailPreservingNext() {
    if (!queueSource.contains('Волна') && !queueSource.contains('волна')) return;
    if (currentIndex + 2 >= queue.length) return;
    final tail = queue.sublist(currentIndex + 2);
    tail.sort((a, b) {
      final pa = a.artistsList.fold<int>(0, (s, x) => s + (_sessionArtistPenalty[x] ?? 0));
      final pb = b.artistsList.fold<int>(0, (s, x) => s + (_sessionArtistPenalty[x] ?? 0));
      return pa.compareTo(pb);
    });
    queue = [...queue.sublist(0, currentIndex + 2), ...tail];
  }

  // LIVE JAM 2.0
  Future<void> toggleJam() async {
    haptic();
    if (jamConnected) {
      await jam.disconnect();
    } else {
      if (!usedJam) {
        usedJam = true;
        SharedPreferences.getInstance().then((p) => p.setBool('elysion_used_jam', true));
      }
      await jam.connect(presenceKey: currentUser ?? 'he');
    }
  }

  void _broadcastJamState({String action = 'sync'}) {
    final t = currentTrack;
    if (t == null) return;
    jam.broadcast({
      'action': action,
      'queueIds': queue.skip(currentIndex < 30 ? 0 : currentIndex).take(30).map((t) => t.id).toList(),
      'speed': playbackSpeed,
      'from': currentUser ?? 'he',
      'trackId': t.id,
      'title': t.title,
      'artist': t.artist,
      'isPlaying': player.playing,
      'position': player.position.inMilliseconds / 1000.0,
    });
  }

  void sendJamChat(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final who = (currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';
    jamMessages.add(JamMessage(who, clean, DateTime.now()));
    if (jamConnected) {
      jam.broadcast({'action': 'chat', 'from': currentUser, 'text': clean});
    }
    notifyListeners();
  }

  void sendJamReaction(String kind) {
    haptic();
    _spawnReaction(kind);
    if (jamConnected) {
      jam.broadcast({'action': 'react', 'from': currentUser, 'reactKey': kind});
    }
  }

  void _spawnReaction(String kind) {
    final r = FloatingReaction(++_reactionSeq, kind, 0.18 + Random().nextDouble() * 0.64);
    floatingReactions.add(r);
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 2200), () {
      floatingReactions.removeWhere((x) => x.id == r.id);
      notifyListeners();
    });
  }

  void joinPartnerTrack() {
    if (partnerTrackId == null) return;
    final idx = allTracks.indexWhere((t) => t.id == partnerTrackId);
    if (idx >= 0) {
      playFromList(allTracks, idx, source: 'Live Jam', broadcastJam: false);
    }
  }

  void _handleJamEvent(Map<String, dynamic> p) async {
    if (p['from'] == currentUser) return;
    final type = p['action'] ?? p['type'];
    if (type == 'ping_sync') { _broadcastJamState(action: 'pong_sync'); return; }
    final byId = {for (final track in allTracks) track.id: track};
    final ids = p['queueIds'];
    final incoming = ids is List ? ids.take(30).map((id) => byId[id]).whereType<Track>().toList() : <Track>[];
    final playingId = currentTrack?.id;
    if (incoming.isNotEmpty && (type == 'queue' || p['trackId'] == playingId)) {
      final index = incoming.indexWhere((t) => t.id == playingId);
      if (index >= 0) { queue = incoming; currentIndex = index; notifyListeners(); }
    }
    if (type == 'chat') {
      final who = partnerName;
      final txt = (p['text'] ?? '').toString();
      jamMessages.add(JamMessage(who, txt, DateTime.now()));
      onJamBanner?.call('Live Jam · $who', txt);
      partnerOnline = true;
      notifyListeners();
    } else if (type == 'reaction' || type == 'react') {
      partnerOnline = true;
      _spawnReaction((p['reactKey'] ?? p['kind'] ?? 'heart').toString());
    } else if (['sync','pong_sync','heartbeat_sync'].contains(type)) {
      final wasOffline = !partnerOnline;
      partnerOnline = true;
      final tid = p['trackId']?.toString();
      partnerTrackId = tid;
      partnerTrackTitle = p['title']?.toString();
      partnerTrackArtist = p['artist']?.toString();
      if (wasOffline && partnerTrackTitle != null) {
        onJamBanner?.call('$partnerName в эфире Live Jam', 'Слушает «$partnerTrackTitle»');
      }
      if (tid == null) { notifyListeners(); return; }
      _applyingRemoteJam = true;
      try {
        if (currentTrack?.id != tid) {
          final list = incoming.any((t) => t.id == tid) ? incoming : allTracks;
          final idx = list.indexWhere((t) => t.id == tid);
          if (idx >= 0) {
            await playFromList(list, idx, source: 'Live Jam', broadcastJam: false);
          }
        }
        final speed = p['speed'];
        if (speed is num && speed >= 0.5 && speed <= 2 && speed != playbackSpeed) {
          await setSpeed(speed.toDouble());
        }
        final stamp = p['ts'];
        final delay = stamp is num && p['isPlaying'] == true
            ? ((DateTime.now().millisecondsSinceEpoch - stamp) / 1000).clamp(0.0, 10.0) * playbackSpeed : 0.0;
        final base = (p['position'] is num) ? (p['position'] as num).toDouble() : 0.0;
        final pos = base + delay;
        if ((player.position.inMilliseconds / 1000.0 - pos).abs() > 1.8) {
          await player.seek(Duration(milliseconds: (pos * 1000).round()));
        }
        final playing = (p['isPlaying'] ?? p['playing']) == true;
        if (playing && !player.playing) {
          unawaited(player.play().catchError((Object e) { debugPrint('Playback error: $e'); }));
        } else if (!playing && player.playing) {
          await player.pause();
        }
      } finally {
        _applyingRemoteJam = false;
      }
      notifyListeners();
    }
  }

  Future<void> loadLyricsForCurrent() async {
    final t = currentTrack;
    if (t == null) return;
    if (_lyricsCache.containsKey(t.id)) {
      currentLyrics = _lyricsCache[t.id];
      notifyListeners();
      return;
    }
    lyricsLoading = true;
    notifyListeners();
    final data = await ElysionApi.fetchLyrics(t);
    _lyricsCache[t.id] = data;
    _saveDiskLyricsCache();
    if (currentTrack?.id != t.id) return;
    currentLyrics = data;
    lyricsLoading = false;
    notifyListeners();
  }


  void _prefetchTopArtistPhotos() async {
    final names = topArtists.take(12).map((a) => a.name).toList();
    bool changed = false;
    for (final name in names) {
      if (artistPhotoCache.containsKey(name)) continue;
      final url = await ElysionApi.fetchArtistPhoto(name);
      if (url != null && url.isNotEmpty) {
        artistPhotoCache[name] = url;
        changed = true;
      }
    }
    if (changed) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('elysion_artist_photos', jsonEncode(artistPhotoCache));
      notifyListeners();
    }
  }

  Future<String?> ensureArtistPhoto(String name) async {
    if (artistPhotoCache.containsKey(name)) return artistPhotoCache[name];
    final url = await ElysionApi.fetchArtistPhoto(name);
    if (url != null && url.isNotEmpty) {
      artistPhotoCache[name] = url;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('elysion_artist_photos', jsonEncode(artistPhotoCache));
      notifyListeners();
    }
    return url;
  }

  Future<void> setProfileImageDirect({required bool isBanner, required String base64Uri}) async {
    final u = currentUser ?? 'he';
    if (isBanner) {
      profiles[u]?.bannerUrl = base64Uri;
      notifyListeners();
      await ElysionApi.updateProfileFields(u, {'banner_url': base64Uri});
    } else {
      profiles[u]?.avatarUrl = base64Uri;
      notifyListeners();
      await ElysionApi.updateProfileFields(u, {'avatar_url': base64Uri});
    }
  }

  void queuePlayNext(Track t) {
    haptic();
    if (queue.isEmpty || currentIndex < 0) {
      playFromList([t], 0, source: 'Очередь');
      return;
    }
    queue.insert((currentIndex + 1).clamp(0, queue.length), t);
    if (jamConnected) _broadcastJamState();
    notifyListeners();
  }

  void queueAddEnd(Track t) {
    haptic();
    if (queue.isEmpty) {
      playFromList([t], 0, source: 'Очередь');
      return;
    }
    queue.add(t);
    if (jamConnected) _broadcastJamState();
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    newIndex = newIndex.clamp(0, queue.length - 1);
    final curId = currentTrack?.id;
    final item = queue.removeAt(oldIndex);
    queue.insert(newIndex, item);
    if (curId != null) {
      final ni = queue.indexWhere((x) => x.id == curId);
      if (ni >= 0) currentIndex = ni;
    }
    if (jamConnected) _broadcastJamState();
    notifyListeners();
  }

  Future<void> setInfiniteWave(bool val) async {
    infiniteWave = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('elysion_infinite_wave', val);
    notifyListeners();
  }

  Future<void> nudgeLyricOffset(double deltaSec) async {
    final t = currentTrack;
    if (t == null) return;
    haptic();
    t.lyricOffset = ((t.lyricOffset + deltaSec) * 10).round() / 10.0;
    notifyListeners();
    try {
      await ElysionApi.updateTrackFields(t.id, {'lyric_offset': t.lyricOffset});
    } catch (_) {}
  }

  Future<void> renameTrack(Track t, String newTitle, String newArtist) async {
    t.title = newTitle.trim().isEmpty ? t.title : newTitle.trim();
    t.artist = newArtist.trim().isEmpty ? t.artist : newArtist.trim();
    if (currentTrack?.id == t.id) audioHandler.setCurrentMediaItem(t);
    notifyListeners();
    try {
      await ElysionApi.updateTrackFields(t.id, {'title': t.title, 'artist': t.artist});
    } catch (_) {}
  }

  Future<void> setTrackCoverUrl(Track t, String url) async {
    t.rawCoverUrl = url;
    if (currentTrack?.id == t.id) {
      audioHandler.setCurrentMediaItem(t);
      ElysionApi.extractCover4Colors(t.coverUrl, palette.c1, palette.c2).then((cols) {
        if (currentTrack?.id == t.id) { coverColors4 = cols; notifyListeners(); }
      });
    }
    notifyListeners();
    try {
      await ElysionApi.updateTrackFields(t.id, {'cover_url': url});
    } catch (_) {}
  }

  Future<void> batchLikeTracks(List<String> trackIds) async {
    final u = currentUser ?? 'he';
    final byId = {for (final t in allTracks) t.id: t};
    for (final id in trackIds) {
      final t = byId[id];
      if (t == null) continue;
      if (u == 'he') { t.likedHe = true; } else { t.likedShe = true; }
      ElysionApi.updateTrackLike(id, u, true);
    }
    notifyListeners();
  }

  Future<void> batchDeleteTracks(List<String> trackIds) async {
    final set = trackIds.toSet();
    allTracks.removeWhere((t) => set.contains(t.id));
    queue.removeWhere((t) => set.contains(t.id));
    notifyListeners();
    for (final id in trackIds) {
      try { await ElysionApi.deleteTrack(id); } catch (_) {}
    }
  }

  Future<void> updatePlaylistInfo(ElysionPlaylist pl, {String? name, String? description, String? coverBase64}) async {
    final fields = <String, dynamic>{};
    if (name != null && name.trim().isNotEmpty) { pl.name = name.trim(); fields['name'] = pl.name; }
    if (description != null) { pl.description = description.trim(); fields['description'] = pl.description; }
    if (coverBase64 != null) { pl.coverUrl = coverBase64; fields['cover_url'] = coverBase64; }
    notifyListeners();
    if (fields.isNotEmpty) await ElysionApi.updatePlaylistMeta(pl.id, fields);
  }

  Future<void> removeTrackFromPlaylist(ElysionPlaylist pl, String trackId) async {
    playlistTrackIds[pl.id]?.remove(trackId);
    notifyListeners();
    await ElysionApi.removeTrackFromPlaylist(pl.id, trackId);
  }


  Future<void> setCrossfadeSec(int sec) async {
    crossfadeSec = sec;
    _cfFadeTimer?.cancel();
    _crossfadeTriggered = false;
    await player.setVolume(1.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('elysion_crossfade', sec);
    notifyListeners();
  }

  void _runFadeIn() {
    _cfFadeTimer?.cancel();
    int step = 0;
    const steps = 16;
    _cfFadeTimer = Timer.periodic(const Duration(milliseconds: 80), (tm) {
      step++;
      player.setVolume((step / steps).clamp(0.05, 1.0));
      if (step >= steps) tm.cancel();
    });
  }

  void _prefetchNextTwo() {
    if (queue.isEmpty || currentIndex < 0) return;
    for (int offset = 1; offset <= 2; offset++) {
      final idx = currentIndex + offset;
      if (idx < queue.length) {
        cacheTrackOffline(queue[idx]);
      }
    }
  }

  Future<void> cachePlaylistOffline(List<Track> list) async {
    if (list.isEmpty) return;
    for (int i = 0; i < list.length; i++) {
      offlineBatchStatus = 'Скачиваем ${i + 1} из ${list.length}...';
      notifyListeners();
      await cacheTrackOffline(list[i]);
    }
    offlineBatchStatus = 'Плейлист сохранён офлайн (${list.length} тр.)';
    notifyListeners();
    Future.delayed(const Duration(seconds: 3), () {
      offlineBatchStatus = '';
      notifyListeners();
    });
  }

  Future<void> deletePlaylistFromLibrary(ElysionPlaylist pl) async {
    playlists.removeWhere((x) => x.id == pl.id);
    playlistTrackIds.remove(pl.id);
    notifyListeners();
    try { await ElysionApi.deletePlaylist(pl.id); } catch (_) {}
  }

  // Real cloud listening stats writer (keeps total_plays & artist_sec synced with iPhone!)
  void _flushCloudListeningStats() {
    final t = _statsActiveTrack;
    if (t == null) return;
    _heard.stop();
    final elapsed = _heard.elapsed.inSeconds;
    _statsActiveTrack = null;
    _heard.reset();
    if (elapsed < 15) return;

    final u = currentUser ?? 'he';
    final prof = profiles[u];
    if (prof == null) return;
    final clampedSec = elapsed.clamp(15, 600);
    final newArtistSec = Map<String, int>.from(prof.artistSec);
    for (final a in t.artistsList) {
      newArtistSec[a] = (newArtistSec[a] ?? 0) + clampedSec;
    }
    final newPlays = prof.totalPlays + 1;
    profiles[u] = UserProfile(
      id: prof.id,
      name: prof.name,
      avatarUrl: prof.avatarUrl,
      bannerUrl: prof.bannerUrl,
      statusText: prof.statusText,
      pinnedTrackId: prof.pinnedTrackId,
      totalPlays: newPlays,
      artistSec: newArtistSec,
    );
    ElysionApi.updateProfileFields(u, {
      'total_plays': newPlays,
      'artist_sec': newArtistSec,
    });
  }

  Future<void> _loadDiskLyricsCache() async {
    if (_cacheDir == null) return;
    try {
      final f = File('${_cacheDir!.path}/lyrics_cache.json');
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      raw.forEach((tid, val) {
        if (val is Map<String, dynamic>) {
          final plain = (val['plain'] ?? '').toString();
          final syncedRaw = (val['synced'] as List<dynamic>? ?? []);
          final synced = syncedRaw.map((e) => LyricLine(Duration(milliseconds: (e['ms'] as num).toInt()), e['t'].toString())).toList();
          _lyricsCache[tid] = LyricsData(synced: synced, plain: plain);
        }
      });
    } catch (_) {}
  }

  Future<void> _saveDiskLyricsCache() async {
    if (_cacheDir == null) return;
    try {
      final out = <String, dynamic>{};
      final keys = _lyricsCache.keys.toList();
      final recentKeys = keys.length > 80 ? keys.sublist(keys.length - 80) : keys;
      for (final k in recentKeys) {
        final d = _lyricsCache[k]!;
        out[k] = {
          'plain': d.plain,
          'synced': d.synced.map((l) => {'ms': l.time.inMilliseconds, 't': l.text}).toList(),
        };
      }
      final f = File('${_cacheDir!.path}/lyrics_cache.json');
      await f.writeAsString(jsonEncode(out));
    } catch (_) {}
  }

  List<ElysionPlaylist> playlistsContainingArtist(String artistName) {
    final lower = artistName.toLowerCase();
    final artistTrackIds = allTracks
        .where((t) => t.artistsList.any((a) => a.toLowerCase() == lower))
        .map((t) => t.id)
        .toSet();
    return playlists.where((pl) {
      final ids = playlistTrackIds[pl.id] ?? [];
      return ids.any((id) => artistTrackIds.contains(id));
    }).toList();
  }

  @override
  void dispose() {
    _flushCloudListeningStats();
    _cfFadeTimer?.cancel();
    _sleepTimer?.cancel();
    _fadeTimer?.cancel();
    jam.disconnect();
    _configureBass(false);
    player.dispose();
    super.dispose();
  }
}
