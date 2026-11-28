import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../theme/elysion_theme.dart';
import 'api_service.dart';
import 'live_jam_service.dart';

class ElysionAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer();
  VoidCallback? onNextRequested;
  VoidCallback? onPrevRequested;

  ElysionAudioHandler() {
    player.playbackEventStream.listen(_broadcastState);
    player.processingStateStream.listen((st) {
      if (st == ProcessingState.completed) onNextRequested?.call();
    });
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
    ));
  }

  Future<void> loadTrackSource(Track tr, {String? localFilePath}) async {
    mediaItem.add(MediaItem(
      id: tr.id,
      title: tr.title,
      artist: tr.artist,
      duration: tr.duration > 0 ? Duration(seconds: tr.duration) : null,
      artUri: tr.coverUrl.isNotEmpty ? Uri.tryParse(tr.coverUrl) : null,
    ));
    if (localFilePath != null && File(localFilePath).existsSync()) {
      await player.setFilePath(localFilePath);
    } else {
      await player.setUrl(tr.streamUrl);
    }
    await player.play();
  }

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> skipToNext() async => onNextRequested?.call();
  @override
  Future<void> skipToPrevious() async => onPrevRequested?.call();
}

class ElysionAppController extends ChangeNotifier {
  final ElysionAudioHandler audioHandler;
  final LiveJamService jam = LiveJamService();
  AudioPlayer get player => audioHandler.player;

  String? activeUser;
  String paletteId = 'violet-rose';
  String playerBgStyle = 'mesh'; // 'mesh' | 'silk' | 'bloom' | 'static'
  String waveAnimStyle = 'silk'; // 'silk' | 'aurora' | 'pulsar'
  String waveBalance = '50-50'; // '50-50' | 'matches' | 'he' | 'she'
  String waveChar = 'all'; // 'all' | 'fav' | 'forgotten' | 'discover'
  String waveVibe = 'any'; // 'any' | 'night' | 'energy' | 'calm'

  bool shuffle = false;
  bool repeatOne = false;
  double playbackSpeed = 1.0;
  int sleepMinutes = 0;
  DateTime? sleepEndTime;
  Timer? _sleepTimer;

  bool isLoading = false;
  bool jamActive = false;
  bool _suppressJam = false;
  final List<JamMessage> jamChat = [];
  String? lastJamReaction;

  List<Track> tracks = [];
  List<ElysionPlaylist> playlists = [];
  Map<String, List<String>> playlistMap = {};
  Map<String, UserProfile> profiles = {};
  Map<String, Map<String, int>> trackStats = {}; // id -> {plays, skips, lastAt}
  final Map<String, double> _waveArtistBias = {};
  final Map<String, double> _waveMoodBias = {};
  String? _completedLoggedFor;

  List<String> recentSearches = [];
  final Map<String, LyricsData> lyricsCache = {};
  List<Color> coverColors4 = const [Color(0xFFA43E76), Color(0xFF622C98), Color(0xFF2C347E), Color(0xFFC64E86)];
  int cachedTracksCount = 0;

  List<Track> queue = [];
  int currentIndex = -1;
  String playContextLabel = 'Вся коллекция';

  Track? get currentTrack => (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;
  ElysionPalette get palette => paletteById(paletteId);
  String get partnerId => activeUser == 'he' ? 'she' : 'he';

  ElysionAppController(this.audioHandler) {
    audioHandler.onNextRequested = () => nextTrack();
    audioHandler.onPrevRequested = () => prevTrack(forcePrev: false);
    player.playingStream.listen((_) => notifyListeners());
    player.positionStream.listen((pos) {
      final tr = currentTrack;
      final dur = player.duration;
      if (tr != null && _completedLoggedFor != tr.id && (pos.inSeconds >= 35 || (dur != null && dur.inSeconds > 10 && pos.inSeconds / dur.inSeconds >= 0.75))) {
        _completedLoggedFor = tr.id;
        _recordWaveFeedback(tr, 'complete');
      }
    });
    jam.onStatusChanged = (ok) {
      jamActive = ok;
      notifyListeners();
    };
    jam.onEvent = _handleJamEvent;
  }

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    final prefs = await SharedPreferences.getInstance();
    activeUser = prefs.getString('elysion_active_user');
    paletteId = prefs.getString('elysion_palette') ?? 'violet-rose';
    playerBgStyle = prefs.getString('elysion_player_bg') ?? 'mesh';
    waveAnimStyle = prefs.getString('elysion_wave_anim') ?? 'silk';
    waveBalance = prefs.getString('elysion_wave_balance') ?? '50-50';
    recentSearches = prefs.getStringList('elysion_recent_searches') ?? [];
    final rawStats = prefs.getString('elysion_v11_track_stats');
    if (rawStats != null) {
      try {
        final d = jsonDecode(rawStats) as Map<String, dynamic>;
        d.forEach((k, v) {
          if (v is Map) {
            trackStats[k] = {
              'plays': (v['plays'] is num) ? (v['plays'] as num).toInt() : 0,
              'skips': (v['skips'] is num) ? (v['skips'] as num).toInt() : 0,
              'lastAt': (v['lastAt'] is num) ? (v['lastAt'] as num).toInt() : 0,
            };
          }
        });
      } catch (_) {}
    }
    coverColors4 = ElysionApi.buildContrasting4(palette.c1, palette.c2, palette.c1);
    await _refreshCacheCount();
    notifyListeners();
    await refreshCloud();
  }

  Future<Directory> _audioCacheDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final sub = Directory('${dir.path}/elysion_audio_cache');
    if (!sub.existsSync()) sub.createSync(recursive: true);
    return sub;
  }

  Future<void> _refreshCacheCount() async {
    try {
      final d = await _audioCacheDir();
      cachedTracksCount = d.listSync().whereType<File>().length;
    } catch (_) {
      cachedTracksCount = 0;
    }
  }

  Future<void> clearAudioCache() async {
    try {
      final d = await _audioCacheDir();
      for (final f in d.listSync().whereType<File>()) {
        await f.delete();
      }
      cachedTracksCount = 0;
      notifyListeners();
    } catch (_) {}
  }

  void _cacheTrackInBackground(Track tr) async {
    try {
      final d = await _audioCacheDir();
      final f = File('${d.path}/${tr.id}.mp3');
      if (f.existsSync()) return;
      final res = await http.get(Uri.parse(tr.streamUrl)).timeout(const Duration(seconds: 40));
      if (res.statusCode == 200 && res.bodyBytes.length > 32768) {
        await f.writeAsBytes(res.bodyBytes);
        await _refreshCacheCount();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _updateCoverColors(Track tr) async {
    final cols = await ElysionApi.extractCover4Colors(tr.coverUrl, palette.c1, palette.c2);
    if (currentTrack?.id == tr.id) {
      coverColors4 = cols;
      notifyListeners();
    }
  }

  Future<void> selectUser(String userId) async {
    activeUser = userId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_active_user', userId);
    notifyListeners();
  }

  Future<void> logoutUser() async {
    activeUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('elysion_active_user');
    notifyListeners();
  }

  Future<void> setPalette(String id) async {
    paletteId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_palette', id);
    if (currentTrack == null) coverColors4 = ElysionApi.buildContrasting4(palette.c1, palette.c2, palette.c1);
    notifyListeners();
  }

  Future<void> setPlayerBgStyle(String style) async {
    playerBgStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_player_bg', style);
    notifyListeners();
  }

  Future<void> setWaveAnimStyle(String style) async {
    waveAnimStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_wave_anim', style);
    notifyListeners();
  }

  Future<void> setSpeed(double spd) async {
    playbackSpeed = spd;
    await player.setSpeed(spd);
    notifyListeners();
  }

  void setSleepTimer(int mins) {
    _sleepTimer?.cancel();
    sleepMinutes = mins;
    if (mins <= 0) {
      sleepEndTime = null;
    } else {
      sleepEndTime = DateTime.now().add(Duration(minutes: mins));
      _sleepTimer = Timer(Duration(minutes: mins), () async {
        await audioHandler.pause();
        sleepMinutes = 0;
        sleepEndTime = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> addRecentSearch(String term) async {
    final clean = term.trim();
    if (clean.length < 2) return;
    recentSearches.removeWhere((e) => e.toLowerCase() == clean.toLowerCase());
    recentSearches.insert(0, clean);
    if (recentSearches.length > 10) recentSearches = recentSearches.sublist(0, 10);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('elysion_recent_searches', recentSearches);
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    recentSearches.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('elysion_recent_searches');
    notifyListeners();
  }

  Future<void> refreshCloud() async {
    isLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        ElysionApi.fetchTracks(),
        ElysionApi.fetchPlaylists(),
        ElysionApi.fetchPlaylistTracks(),
        ElysionApi.fetchProfiles(),
      ]);
      tracks = results[0] as List<Track>;
      playlists = results[1] as List<ElysionPlaylist>;
      playlistMap = results[2] as Map<String, List<String>>;
      profiles = results[3] as Map<String, UserProfile>;

      if (currentTrack == null && tracks.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final lastId = prefs.getString('elysion_last_track_id');
        if (lastId != null) {
          final idx = tracks.indexWhere((t) => t.id == lastId);
          if (idx >= 0) {
            queue = List<Track>.from(tracks);
            currentIndex = idx;
            _updateCoverColors(queue[currentIndex]);
          }
        }
      }
    } catch (_) {} finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveTrackStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_v11_track_stats', jsonEncode(trackStats));
  }

  void _recordWaveFeedback(Track tr, String type) {
    final st = trackStats.putIfAbsent(tr.id, () => {'plays': 0, 'skips': 0, 'lastAt': 0});
    final arts = tr.artistsList.map((e) => e.toLowerCase()).toList();
    final mood = (tr.mood ?? '').toLowerCase();
    if (type == 'skip') {
      st['skips'] = (st['skips'] ?? 0) + 1;
      for (final a in arts) { _waveArtistBias[a] = max(-24.0, (_waveArtistBias[a] ?? 0) - 9.0); }
      if (mood.isNotEmpty) _waveMoodBias[mood] = max(-16.0, (_waveMoodBias[mood] ?? 0) - 6.0);
      _saveTrackStats();
      // Preserve immediate next track (currentIndex + 1) so cover swipe never desyncs!
      if (playContextLabel.toLowerCase().contains('волна') && currentIndex >= 0 && currentIndex + 2 < queue.length) {
        final head = queue.sublist(0, currentIndex + 2);
        final tailIds = queue.sublist(currentIndex + 2).map((t) => t.id).toSet();
        final fresh = buildSmartWaveQueue().where((t) => tailIds.contains(t.id)).toList();
        if (fresh.isNotEmpty) queue = [...head, ...fresh];
      }
    } else {
      if (type == 'complete') {
        st['plays'] = (st['plays'] ?? 0) + 1;
        st['lastAt'] = DateTime.now().millisecondsSinceEpoch;
      }
      for (final a in arts) { _waveArtistBias[a] = min(20.0, (_waveArtistBias[a] ?? 0) + (type == 'like' ? 8.0 : 5.0)); }
      if (mood.isNotEmpty) _waveMoodBias[mood] = min(14.0, (_waveMoodBias[mood] ?? 0) + 4.0);
      _saveTrackStats();
    }
  }

  List<Track> buildSmartWaveQueue() {
    if (tracks.isEmpty) return [];
    final u = activeUser ?? 'he';
    final p = partnerId;
    final now = DateTime.now().millisecondsSinceEpoch;
    final rnd = Random();
    final myLikedArts = <String>{};
    for (final t in tracks) {
      if (t.isLikedBy(u)) myLikedArts.addAll(t.artistsList.map((e) => e.toLowerCase()));
    }

    double score(Track tr) {
      double s = 12.0 + rnd.nextDouble() * 6.0;
      final st = trackStats[tr.id];
      final plays = st?['plays'] ?? 0;
      final skips = st?['skips'] ?? 0;
      final lastAt = st?['lastAt'] ?? 0;
      final hrs = lastAt > 0 ? (now - lastAt) / 3600000.0 : 9999.0;

      if (hrs < 6) { s -= 28; }
      else if (hrs < 24) { s -= 14; }
      else if (hrs > 336 && plays > 0) { s += 11; }

      s -= min(14.0, skips * 3.5);
      final arts = tr.artistsList.map((e) => e.toLowerCase()).toList();
      for (final a in arts) { s += _waveArtistBias[a] ?? 0; }
      final mood = (tr.mood ?? '').toLowerCase();
      if (mood.isNotEmpty) s += _waveMoodBias[mood] ?? 0;

      final partnerOnly = tr.isLikedBy(p) && !tr.isLikedBy(u);
      if (partnerOnly && arts.any(myLikedArts.contains)) s += 12;

      if (waveChar == 'fav') s += (tr.isMatch ? 13 : (tr.isLikedBy(u) ? 7 : -6)) + min(8, plays);
      if (waveChar == 'forgotten') s += (hrs > 336 ? 14 : -10) - min(6, plays);
      if (waveChar == 'discover') s += partnerOnly ? 17 : -6;
      if (waveVibe == 'night' && (mood.contains('ноч') || mood.contains('calm'))) s += 10;
      if (waveVibe == 'energy' && (mood.contains('драйв') || mood.contains('энерг'))) s += 10;
      return s;
    }

    var base = List<Track>.from(tracks);
    if (waveBalance == 'matches') { final f = base.where((t) => t.isMatch).toList(); if (f.isNotEmpty) base = f; }
    else if (waveBalance == 'he') { final f = base.where((t) => t.likedHe).toList(); if (f.isNotEmpty) base = f; }
    else if (waveBalance == 'she') { final f = base.where((t) => t.likedShe).toList(); if (f.isNotEmpty) base = f; }

    base.sort((a, b) => score(b).compareTo(score(a)));

    // Min-gap 3-4 artist spacing
    final result = <Track>[];
    final rem = List<Track>.from(base);
    while (rem.isNotEmpty) {
      final recent = result.length > 4 ? result.sublist(result.length - 4) : result;
      final recentArts = recent.map((t) => t.artistsList.isNotEmpty ? t.artistsList.first.toLowerCase() : '').toSet();
      var idx = rem.indexWhere((t) => t.artistsList.isNotEmpty && !recentArts.contains(t.artistsList.first.toLowerCase()));
      if (idx < 0) idx = 0;
      result.add(rem.removeAt(idx));
    }
    return result;
  }

  Future<void> launchWave({String? scene}) async {
    if (scene == 'evening') { waveBalance = 'matches'; waveChar = 'all'; waveVibe = 'night'; }
    else if (scene == 'road') { waveBalance = '50-50'; waveChar = 'all'; waveVibe = 'energy'; }
    else if (scene == 'partner') { waveBalance = partnerId; waveChar = 'discover'; waveVibe = 'any'; }
    else if (scene == 'forgotten') { waveBalance = '50-50'; waveChar = 'forgotten'; waveVibe = 'any'; }
    final q = buildSmartWaveQueue();
    if (q.isEmpty) return;
    await playTrack(q.first, customQueue: q, contextLabel: 'Наша волна · $waveBalance');
  }

  Future<void> launchWaveByTrack(Track seed) async {
    final seedArts = seed.artistsList.map((e) => e.toLowerCase()).toSet();
    final coPl = <String, int>{};
    playlistMap.values.forEach((ids) {
      if (ids.contains(seed.id)) {
        for (final id in ids) { if (id != seed.id) coPl[id] = (coPl[id] ?? 0) + 1; }
      }
    });
    final rnd = Random();
    final scored = tracks.where((t) => t.id != seed.id).toList()
      ..sort((a, b) {
        double sc(Track t) {
          double s = rnd.nextDouble() * 4;
          if (t.artistsList.any((x) => seedArts.contains(x.toLowerCase()))) s += 26;
          s += min(18, (coPl[t.id] ?? 0) * 9);
          if (t.isMatch) s += 5;
          return s;
        }
        return sc(b).compareTo(sc(a));
      });
    final q = [seed, ...scored.take(49)];
    await playTrack(seed, customQueue: q, contextLabel: 'Волна · ${seed.title}');
  }

  Future<void> playTrack(Track track, {List<Track>? customQueue, String? contextLabel}) async {
    final list = (customQueue != null && customQueue.isNotEmpty) ? List<Track>.from(customQueue) : List<Track>.from(tracks);
    final idx = list.indexWhere((t) => t.id == track.id);
    queue = list;
    currentIndex = idx >= 0 ? idx : 0;
    if (contextLabel != null) playContextLabel = contextLabel;
    _completedLoggedFor = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('elysion_last_track_id', track.id);
    _updateCoverColors(queue[currentIndex]);

    final d = await _audioCacheDir();
    final local = File('${d.path}/${track.id}.mp3');
    try {
      await audioHandler.loadTrackSource(queue[currentIndex], localFilePath: local.existsSync() ? local.path : null);
      if (playbackSpeed != 1.0) await player.setSpeed(playbackSpeed);
      if (!local.existsSync()) _cacheTrackInBackground(queue[currentIndex]);
    } catch (_) {}

    if (jamActive && !_suppressJam) {
      jam.broadcast({'action': 'play', 'trackId': track.id, 'position': 0, 'isPlaying': true, 'speed': playbackSpeed, 'sender': activeUser ?? 'he'});
    }
    notifyListeners();
  }

  Future<void> togglePlay() async {
    if (currentTrack == null) return;
    if (player.playing) {
      await audioHandler.pause();
    } else {
      if (player.processingState == ProcessingState.idle) {
        await playTrack(currentTrack!, customQueue: queue, contextLabel: playContextLabel);
        return;
      } else {
        await audioHandler.play();
      }
    }
    if (jamActive && !_suppressJam) {
      jam.broadcast({'action': player.playing ? 'play' : 'pause', 'trackId': currentTrack!.id, 'position': player.position.inSeconds, 'isPlaying': player.playing, 'sender': activeUser ?? 'he'});
    }
    notifyListeners();
  }

  Future<void> nextTrack() async {
    if (queue.isEmpty) return;
    final cur = currentTrack;
    if (cur != null && player.position.inSeconds >= 1 && player.position.inSeconds < 15) {
      _recordWaveFeedback(cur, 'skip');
    }
    if (repeatOne && cur != null) {
      await player.seek(Duration.zero);
      await player.play();
      return;
    }
    if (shuffle && queue.length > 1) {
      final rnd = Random();
      int nIdx = currentIndex;
      while (nIdx == currentIndex) { nIdx = rnd.nextInt(queue.length); }
      currentIndex = nIdx;
    } else {
      currentIndex = (currentIndex + 1) % queue.length;
    }
    await playTrack(queue[currentIndex], customQueue: queue, contextLabel: playContextLabel);
  }

  Future<void> prevTrack({bool forcePrev = false}) async {
    if (queue.isEmpty) return;
    if (!forcePrev && player.position.inSeconds > 3) {
      await player.seek(Duration.zero);
      return;
    }
    currentIndex = (currentIndex - 1 + queue.length) % queue.length;
    await playTrack(queue[currentIndex], customQueue: queue, contextLabel: playContextLabel);
  }

  void toggleShuffle() { shuffle = !shuffle; notifyListeners(); }
  void toggleRepeat() { repeatOne = !repeatOne; notifyListeners(); }

  Future<void> toggleLike(Track track) async {
    final u = activeUser ?? 'he';
    final nextVal = !track.isLikedBy(u);
    if (u == 'he') track.likedHe = nextVal; else track.likedShe = nextVal;
    if (nextVal) _recordWaveFeedback(track, 'like');
    notifyListeners();
    try { await ElysionApi.updateTrackLike(track.id, u, nextVal); } catch (_) {}
  }

  Future<void> pinTrackToProfile(Track track) async {
    final u = activeUser ?? 'he';
    profiles[u]?.pinnedTrackId = track.id;
    notifyListeners();
    try { await ElysionApi.updateProfileFields(u, {'pinned_track_id': track.id}); } catch (_) {}
  }

  Future<void> saveTrackNote(Track track, String note) async {
    final u = activeUser ?? 'he';
    track.noteText = note.trim();
    track.noteAuthor = u;
    notifyListeners();
    try { await ElysionApi.updateTrackFields(track.id, {'note_text': note.trim(), 'note_author': u}); } catch (_) {}
  }

  Future<void> updateStatusText(String text) async {
    final u = activeUser ?? 'he';
    profiles[u]?.statusText = text.trim();
    notifyListeners();
    try { await ElysionApi.updateProfileFields(u, {'status_text': text.trim()}); } catch (_) {}
  }

  Future<void> toggleJamRoom() async {
    if (jamActive) {
      await jam.disconnect();
    } else {
      await jam.connect();
    }
  }

  void sendJamChat(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final who = activeUser == 'she' ? 'Маша' : 'Рома';
    jamChat.add(JamMessage(who, clean, DateTime.now()));
    jam.broadcast({'action': 'chat', 'sender': activeUser ?? 'he', 'author': who, 'text': clean});
    notifyListeners();
  }

  void sendJamReaction(String label) {
    lastJamReaction = label;
    jam.broadcast({'action': 'reaction', 'sender': activeUser ?? 'he', 'reaction': label});
    notifyListeners();
  }

  void _handleJamEvent(Map<String, dynamic> p) async {
    if (p['sender'] == activeUser) return;
    final act = (p['action'] ?? '').toString();
    if (act == 'chat') {
      jamChat.add(JamMessage((p['author'] ?? 'Партнёр').toString(), (p['text'] ?? '').toString(), DateTime.now()));
      notifyListeners();
      return;
    }
    if (act == 'reaction') {
      lastJamReaction = (p['reaction'] ?? '').toString();
      notifyListeners();
      return;
    }
    final tid = p['trackId']?.toString();
    final posSec = (p['position'] is num) ? (p['position'] as num).toDouble() : 0.0;
    if (tid != null && (act == 'play' || act == 'heartbeat_sync' || act == 'sync')) {
      final found = tracks.where((t) => t.id == tid).firstOrNull;
      if (found != null) {
        _suppressJam = true;
        if (currentTrack?.id != found.id) {
          await playTrack(found, contextLabel: 'Live Jam');
        }
        if ((player.position.inSeconds - posSec).abs() > 2.5) {
          await player.seek(Duration(milliseconds: (posSec * 1000).round()));
        }
        if (p['isPlaying'] == false && player.playing) await audioHandler.pause();
        if (p['isPlaying'] == true && !player.playing) await audioHandler.play();
        _suppressJam = false;
      }
    } else if (act == 'pause') {
      _suppressJam = true;
      await audioHandler.pause();
      _suppressJam = false;
    }
  }

  Future<LyricsData> getLyrics(Track track) async {
    if (lyricsCache.containsKey(track.id)) return lyricsCache[track.id]!;
    final data = await ElysionApi.fetchLyrics(track);
    lyricsCache[track.id] = data;
    return data;
  }

  List<Track> getSmartPlaylist(String id) {
    final u = activeUser ?? 'he';
    if (id == 'matches') return tracks.where((t) => t.isMatch).toList();
    if (id == 'my-likes') return tracks.where((t) => t.isLikedBy(u)).toList();
    if (id == 'partner-taste') return tracks.where((t) => t.isLikedBy(partnerId) && !t.isLikedBy(u)).toList();
    if (id == 'all') return List<Track>.from(tracks);
    final ids = playlistMap[id] ?? [];
    final byId = {for (final t in tracks) t.id: t};
    return ids.map((tid) => byId[tid]).whereType<Track>().toList();
  }

  List<ArtistSummary> getArtistsSummary([String? forUser]) {
    final u = forUser ?? activeUser ?? 'he';
    final secMap = profiles[u]?.artistSec ?? {};
    final counts = <String, int>{};
    final covers = <String, String>{};
    final canonical = <String, String>{};
    for (final t in tracks) {
      if (forUser != null && !t.isLikedBy(forUser)) continue;
      for (final a in t.artistsList) {
        final k = a.toLowerCase();
        canonical.putIfAbsent(k, () => a);
        counts[k] = (counts[k] ?? 0) + 1;
        if (!covers.containsKey(k) && t.coverUrl.isNotEmpty) covers[k] = t.coverUrl;
      }
    }
    final list = canonical.entries.map((e) => ArtistSummary(
      name: e.value,
      trackCount: counts[e.key] ?? 0,
      listenSec: secMap[e.value] ?? 0,
      coverUrl: covers[e.key] ?? '',
    )).toList();
    list.sort((a, b) => b.listenSec != a.listenSec ? b.listenSec.compareTo(a.listenSec) : b.trackCount.compareTo(a.trackCount));
    return list;
  }

  List<Track> getArtistTracks(String artistName) {
    final nl = artistName.toLowerCase();
    return tracks.where((t) => t.artistsList.any((a) => a.toLowerCase() == nl) || t.artist.toLowerCase().contains(nl)).toList();
  }
}
