import 'dart:typed_data';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ElysionApi {
  static Map<String, String> get _headers => {
        'apikey': kSupabaseKey,
        'Authorization': 'Bearer $kSupabaseKey',
        'Content-Type': 'application/json',
      };

  static final Map<String, List<Color>> _coverColorCache = {};

  static Future<List<Track>> fetchTracks() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/tracks?select=*&order=id.desc');
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode != 200) throw Exception('Tracks HTTP ${res.statusCode}');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => Track.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<List<ElysionPlaylist>> fetchPlaylists() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlists?select=*&order=id.asc');
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode != 200) return [];
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => ElysionPlaylist.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<Map<String, List<String>>> fetchPlaylistTracks() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlist_tracks?select=playlist_id,track_id,position&order=position.asc');
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode != 200) return {};
    final list = jsonDecode(res.body) as List<dynamic>;
    final map = <String, List<String>>{};
    for (final item in list) {
      map.putIfAbsent(item['playlist_id'].toString(), () => []).add(item['track_id'].toString());
    }
    return map;
  }

  static Future<Map<String, UserProfile>> fetchProfiles() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/profiles?select=*');
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode != 200) return {};
    final list = jsonDecode(res.body) as List<dynamic>;
    final map = <String, UserProfile>{};
    for (final item in list) {
      final p = UserProfile.fromJson(item as Map<String, dynamic>);
      map[p.id] = p;
    }
    return map;
  }

  static Future<void> updateTrackFields(String trackId, Map<String, dynamic> fields) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/tracks?id=eq.$trackId');
    await http.patch(uri, headers: _headers, body: jsonEncode(fields));
  }

  static Future<void> updateTrackLike(String trackId, String user, bool liked) =>
      updateTrackFields(trackId, {user == 'he' ? 'like_he' : 'like_she': liked});

  static Future<void> deleteTrack(String trackId) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/tracks?id=eq.$trackId');
    await http.delete(uri, headers: _headers);
  }

  static Future<void> updateProfileFields(String userId, Map<String, dynamic> fields) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/profiles?id=eq.$userId');
    await http.patch(uri, headers: _headers, body: jsonEncode(fields));
  }

  static Future<ElysionPlaylist?> createPlaylist({
    required String name,
    required String description,
    required String createdBy,
    String? coverUrl,
  }) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlists');
    final hdrs = {..._headers, 'Prefer': 'return=representation'};
    final body = {
      'name': name,
      'description': description,
      'created_by': createdBy,
      if (coverUrl != null && coverUrl.isNotEmpty) 'cover_url': coverUrl,
    };
    final res = await http.post(uri, headers: hdrs, body: jsonEncode(body));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final list = jsonDecode(res.body) as List<dynamic>;
      if (list.isNotEmpty) return ElysionPlaylist.fromJson(list.first as Map<String, dynamic>);
    }
    return null;
  }

  static Future<void> updatePlaylistCover(String playlistId, String coverUrl) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlists?id=eq.$playlistId');
    await http.patch(uri, headers: _headers, body: jsonEncode({'cover_url': coverUrl}));
  }

  static Future<void> addTracksToPlaylist(String playlistId, List<String> trackIds, int startPos) async {
    if (trackIds.isEmpty) return;
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlist_tracks');
    final rows = <Map<String, dynamic>>[];
    for (int i = 0; i < trackIds.length; i++) {
      rows.add({'playlist_id': playlistId, 'track_id': trackIds[i], 'position': startPos + i});
    }
    await http.post(uri, headers: _headers, body: jsonEncode(rows));
  }

  static Future<String?> searchHdCover(String artist, String title) async {
    final cleanA = artist.split(RegExp(r',|&|feat\.?|ft\.?', caseSensitive: false)).first.trim();
    final q = Uri.encodeQueryComponent('$cleanA $title');
    // 1. Try Deezer first (cleanest HD album art)
    try {
      final res = await http.get(Uri.parse('https://api.deezer.com/search?q=$q&limit=1')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final data = j['data'] as List<dynamic>?;
        if (data != null && data.isNotEmpty) {
          final alb = data.first['album'];
          final url = (alb?['cover_xl'] ?? alb?['cover_big'] ?? '').toString();
          if (url.startsWith('http')) return url;
        }
      }
    } catch (_) {}
    // 2. Fallback to iTunes
    try {
      final res = await http.get(Uri.parse('https://itunes.apple.com/search?term=$q&entity=song&limit=1')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final results = j['results'] as List<dynamic>?;
        if (results != null && results.isNotEmpty) {
          final art = (results.first['artworkUrl100'] ?? '').toString();
          if (art.startsWith('http')) return art.replaceAll('100x100bb', '600x600bb');
        }
      }
    } catch (_) {}
    return null;
  }

  // Calibrated weighted-average 4-color extraction (no single-pixel neon outliers!)
  static Color _refineColor(Color c, Color accentFallback) {
    final hsl = HSLColor.fromColor(c);
    final fb = HSLColor.fromColor(accentFallback);
    // Keep neutral/warm greys refined instead of injecting unrelated neon
    final bool lowSat = hsl.saturation < 0.11;
    final double useH = lowSat ? fb.hue : hsl.hue;
    final double useS = lowSat ? 0.34 : (hsl.saturation * 1.12).clamp(0.28, 0.72);
    final double useL = hsl.lightness.clamp(0.20, 0.44);
    return HSLColor.fromAHSL(1.0, useH, useS, useL).toColor();
  }

  static List<Color> buildContrasting4(Color raw0, Color raw1, Color accentFallback) {
    final b0 = HSLColor.fromColor(_refineColor(raw0, accentFallback));
    final b1 = HSLColor.fromColor(_refineColor(raw1, accentFallback));
    final c0 = HSLColor.fromAHSL(1.0, b0.hue, (b0.saturation * 1.05).clamp(0.26, 0.74), (b0.lightness * 1.06).clamp(0.26, 0.44)).toColor();
    final diff = (b1.hue - b0.hue).abs();
    final hShift = (diff < 24 || diff > 336) ? (b0.hue + 28) % 360 : b1.hue;
    final c1 = HSLColor.fromAHSL(1.0, hShift, b1.saturation.clamp(0.24, 0.68), b1.lightness.clamp(0.22, 0.38)).toColor();
    final c2 = HSLColor.fromAHSL(1.0, (b0.hue - 24 + 360) % 360, (b0.saturation * 0.85).clamp(0.18, 0.58), 0.14).toColor();
    final c3 = HSLColor.fromAHSL(1.0, (hShift + 18) % 360, (b0.saturation * 1.05).clamp(0.28, 0.72), 0.36).toColor();
    return [c0, c1, c2, c3];
  }

  static Future<List<Color>> extractCover4Colors(String url, Color fallback1, Color fallback2) async {
    if (url.isEmpty) return buildContrasting4(fallback1, fallback2, fallback1);
    if (_coverColorCache.containsKey(url)) return _coverColorCache[url]!;
    try {
      Uint8List? imgBytes;
      if (url.startsWith('data:image')) {
        final comma = url.indexOf(',');
        if (comma > 0) imgBytes = base64Decode(url.substring(comma + 1));
      } else {
        final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) imgBytes = res.bodyBytes;
      }
      if (imgBytes != null) {
        final codec = await ui.instantiateImageCodec(imgBytes, targetWidth: 20, targetHeight: 20);
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        frame.image.dispose();
        if (data != null) {
          final bytes = data.buffer.asUint8List();
          Color weightedZone(int y0, int y1) {
            double wr = 0, wg = 0, wb = 0, wSum = 0;
            int sr = 0, sg = 0, sb = 0, n = 0;
            for (int y = y0; y < y1; y++) {
              for (int x = 0; x < 20; x++) {
                final i = (y * 20 + x) * 4;
                if (i + 2 >= bytes.length) continue;
                final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
                sr += r; sg += g; sb += b; n++;
                final mx = max(r, max(g, b)), mn = min(r, min(g, b));
                final lum = 0.299 * r + 0.587 * g + 0.114 * b;
                if (lum < 22 || lum > 238) continue;
                final sat = mx > 0 ? (mx - mn) / mx : 0.0;
                // Gentle weight so tiny 2-pixel artifacts (like license plate flags) cannot hijack the whole palette
                final w = 0.35 + sat * 1.15;
                wr += r * w; wg += g * w; wb += b * w; wSum += w;
              }
            }
            if (wSum > 4.0) {
              return Color.fromARGB(255, (wr / wSum).round().clamp(0, 255), (wg / wSum).round().clamp(0, 255), (wb / wSum).round().clamp(0, 255));
            }
            return n > 0 ? Color.fromARGB(255, sr ~/ n, sg ~/ n, sb ~/ n) : fallback1;
          }
          final cols = buildContrasting4(weightedZone(0, 10), weightedZone(10, 20), fallback1);
          _coverColorCache[url] = cols;
          return cols;
        }
      }
    } catch (_) {}
    return buildContrasting4(fallback1, fallback2, fallback1);
  }

  static List<LyricLine> _parseLrc(String lrc) {
    final lines = <LyricLine>[];
    final rx = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\](.*)');
    for (final raw in lrc.split('\n')) {
      final m = rx.firstMatch(raw.trim());
      if (m != null) {
        final mins = int.tryParse(m.group(1) ?? '0') ?? 0;
        final secs = double.tryParse(m.group(2) ?? '0') ?? 0.0;
        final txt = (m.group(3) ?? '').trim();
        if (txt.isNotEmpty) {
          lines.add(LyricLine(Duration(milliseconds: ((mins * 60 + secs) * 1000).round()), txt));
        }
      }
    }
    lines.sort((a, b) => a.time.compareTo(b.time));
    return lines;
  }

  static Future<LyricsData> fetchLyrics(Track track) async {
    try {
      final cleanArtist = track.artistsList.isNotEmpty ? track.artistsList.first : track.artist;
      final q = Uri.encodeQueryComponent('$cleanArtist ${track.title}');
      final uri = Uri.parse('https://lrclib.net/api/search?q=$q');
      final res = await http.get(uri).timeout(const Duration(seconds: 7));
      if (res.statusCode == 200) {
        final arr = jsonDecode(res.body) as List<dynamic>;
        if (arr.isNotEmpty) {
          final best = arr.firstWhere(
            (e) => (e['syncedLyrics'] ?? '').toString().trim().isNotEmpty,
            orElse: () => arr.first,
          );
          final syncedStr = (best['syncedLyrics'] ?? '').toString();
          final plainStr = (best['plainLyrics'] ?? '').toString();
          return LyricsData(synced: syncedStr.isNotEmpty ? _parseLrc(syncedStr) : [], plain: plainStr);
        }
      }
    } catch (_) {}
    return const LyricsData(synced: [], plain: '');
  }

  static Future<void> updatePlaylistMeta(String playlistId, Map<String, dynamic> fields) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlists?id=eq.$playlistId');
    await http.patch(uri, headers: _headers, body: jsonEncode(fields));
  }

  static Future<void> removeTrackFromPlaylist(String playlistId, String trackId) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/playlist_tracks?playlist_id=eq.$playlistId&track_id=eq.$trackId');
    await http.delete(uri, headers: _headers);
  }

  static Future<List<String>> searchCoverCandidates(String artist, String title) async {
    final cleanA = artist.split(RegExp(r',|&|feat\.?|ft\.?', caseSensitive: false)).first.trim();
    final q = Uri.encodeQueryComponent('$cleanA $title');
    final out = <String>[];
    try {
      final res = await http.get(Uri.parse('https://api.deezer.com/search?q=$q&limit=6')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        for (final item in (j['data'] as List<dynamic>? ?? [])) {
          final u = (item['album']?['cover_xl'] ?? item['album']?['cover_big'] ?? '').toString();
          if (u.startsWith('http') && !out.contains(u)) out.add(u);
        }
      }
    } catch (_) {}
    try {
      final res = await http.get(Uri.parse('https://itunes.apple.com/search?term=$q&entity=song&limit=6')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        for (final item in (j['results'] as List<dynamic>? ?? [])) {
          final art = (item['artworkUrl100'] ?? '').toString();
          if (art.startsWith('http')) {
            final hd = art.replaceAll('100x100bb', '600x600bb');
            if (!out.contains(hd)) out.add(hd);
          }
        }
      }
    } catch (_) {}
    return out.take(9).toList();
  }

  static Future<String?> fetchArtistPhoto(String artistName) async {
    final q = Uri.encodeQueryComponent(artistName.trim());
    try {
      final res = await http.get(Uri.parse('https://api.deezer.com/search/artist?q=$q&limit=1')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final data = j['data'] as List<dynamic>?;
        if (data != null && data.isNotEmpty) {
          final pic = (data.first['picture_xl'] ?? data.first['picture_big'] ?? data.first['picture_medium'] ?? '').toString();
          if (pic.startsWith('http')) return pic;
        }
      }
    } catch (_) {}
    return null;
  }


  static Future<void> deletePlaylist(String playlistId) async {
    await http.delete(Uri.parse('$kSupabaseUrl/rest/v1/playlist_tracks?playlist_id=eq.$playlistId'), headers: _headers);
    await http.delete(Uri.parse('$kSupabaseUrl/rest/v1/playlists?id=eq.$playlistId'), headers: _headers);
  }

}
