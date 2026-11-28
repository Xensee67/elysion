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

  static Future<void> updateProfileFields(String userId, Map<String, dynamic> fields) async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/profiles?id=eq.$userId');
    await http.patch(uri, headers: _headers, body: jsonEncode(fields));
  }

  // Exact port of Web v3.1 buildContrasting4Palette() using pure dart:ui
  static Color _boostColor(Color c, Color accentFallback) {
    final hsl = HSLColor.fromColor(c);
    final fb = HSLColor.fromColor(accentFallback);
    final useH = hsl.saturation < 0.08 ? fb.hue : hsl.hue;
    final useS = (hsl.saturation * 1.45).clamp(0.42, 0.88);
    final useL = hsl.lightness.clamp(0.24, 0.46);
    return HSLColor.fromAHSL(1.0, useH, useS, useL).toColor();
  }

  static List<Color> buildContrasting4(Color raw0, Color raw1, Color accentFallback) {
    final b0 = HSLColor.fromColor(_boostColor(raw0, accentFallback));
    final b1 = HSLColor.fromColor(_boostColor(raw1, accentFallback));
    final c0 = HSLColor.fromAHSL(1.0, b0.hue, (b0.saturation * 1.12).clamp(0.0, 0.90), (b0.lightness * 1.12).clamp(0.32, 0.48)).toColor();
    final diff = (b1.hue - b0.hue).abs();
    final hShift = (diff < 32 || diff > 328) ? (b0.hue + 50) % 360 : b1.hue;
    final c1 = HSLColor.fromAHSL(1.0, hShift, max(0.50, b1.saturation).clamp(0.0, 0.88), b1.lightness.clamp(0.26, 0.44)).toColor();
    final c2 = HSLColor.fromAHSL(1.0, (b0.hue - 36 + 360) % 360, (b0.saturation * 0.9).clamp(0.0, 0.75), 0.16).toColor();
    final c3 = HSLColor.fromAHSL(1.0, (hShift + 28) % 360, (b0.saturation * 1.15).clamp(0.0, 0.92), 0.42).toColor();
    return [c0, c1, c2, c3];
  }

  static Future<List<Color>> extractCover4Colors(String url, Color fallback1, Color fallback2) async {
    if (url.isEmpty) return buildContrasting4(fallback1, fallback2, fallback1);
    if (_coverColorCache.containsKey(url)) return _coverColorCache[url]!;
    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final codec = await ui.instantiateImageCodec(res.bodyBytes, targetWidth: 16, targetHeight: 16);
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        frame.image.dispose();
        if (data != null) {
          final bytes = data.buffer.asUint8List();
          Color pickBest(int y0, int y1) {
            Color best = fallback1;
            double bestScore = -1;
            int sr = 0, sg = 0, sb = 0, n = 0;
            for (int y = y0; y < y1; y++) {
              for (int x = 0; x < 16; x++) {
                final i = (y * 16 + x) * 4;
                if (i + 2 >= bytes.length) continue;
                final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
                sr += r; sg += g; sb += b; n++;
                final mx = max(r, max(g, b)), mn = min(r, min(g, b));
                final lum = 0.299 * r + 0.587 * g + 0.114 * b;
                final score = (mx - mn) * (lum > 28 && lum < 235 ? 1.5 : 0.4);
                if (score > bestScore) { bestScore = score; best = Color.fromARGB(255, r, g, b); }
              }
            }
            if (bestScore > 22) return best;
            return n > 0 ? Color.fromARGB(255, sr ~/ n, sg ~/ n, sb ~/ n) : fallback1;
          }
          final cols = buildContrasting4(pickBest(0, 8), pickBest(8, 16), fallback1);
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
}
