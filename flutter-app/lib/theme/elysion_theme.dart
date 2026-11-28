import 'package:flutter/material.dart';

const String elysionNativeVersion = 'v1.2';
const String elysionNativeVersionName = 'Истинный облик';

class NativeChangelogItem {
  final String version;
  final String name;
  final String description;
  const NativeChangelogItem(this.version, this.name, this.description);
}

const List<NativeChangelogItem> elysionNativeChangelog = [
  NativeChangelogItem(
    'v1.2',
    'Истинный облик',
    'Новый логотип «Коралловое стекло» и живая 120 FPS интерактивная заставка без белого квадрата Android 15; полный возврат фирменного стиля Web v3.2 (атмосферное свечение, тёплая палитра «Закат × Коралл», стеклянные карточки, Waveform-прогрессбар, мозаики 2×2 в Библиотеке, баннер и реальные base64-аватарки, Любимые исполнители и профиль Маши, Live Jam с реакциями поверх экрана); свайп-закрытие плеера, свайпы по обложке и мини-плееру, кроссфейд обложек, экран входа с PIN-кодом, все 6 блоков Настроек с аппаратным эквалайзером, Live Alerts, 3 виджета (4×1, 4×2, 2×2), App Shortcuts и 3D-параллакс обложки.',
  ),
  NativeChangelogItem(
    'v1.1',
    'Полный спектр',
    '120 FPS GLSL-шейдеры плеера и Волны 4.0, 5 вкладок, Live Jam 2.0, умный офлайн-кэш, Hero-перелёт обложки, таймер сна, скорость воспроизведения и «Мы вдвоём» с Итогами 2.0.',
  ),
  NativeChangelogItem(
    'v1.0',
    'Нативный рассвет',
    'Первый нативный релиз Elysion на Flutter (120 FPS Impeller): аппаратный звук ExoPlayer, общая облачная база с iPhone PWA, 8 палитр, Библиотека, Поиск и Карточка артиста.',
  ),
];

Color cAlpha(Color c, double a) => c.withAlpha((a.clamp(0.0, 1.0) * 255).round());

class ElysionPalette {
  final String id;
  final String name;
  final Color c1;
  final Color c2;
  final Color c3;
  const ElysionPalette(this.id, this.name, this.c1, this.c2, this.c3);
}

const List<ElysionPalette> elysionPalettes = [
  ElysionPalette('violet-rose', 'Фиолетовый × Розовый', Color(0xFF9333EA), Color(0xFFEC4899), Color(0xFF6366F1)),
  ElysionPalette('violet-cyan', 'Фиолетовый × Циан', Color(0xFF7C3AED), Color(0xFF06B6D4), Color(0xFF3B82F6)),
  ElysionPalette('violet-gold', 'Фиолетовый × Шампань', Color(0xFF8B5CF6), Color(0xFFF59E0B), Color(0xFFEC4899)),
  ElysionPalette('emerald-silver', 'Изумруд × Серебро', Color(0xFF10B981), Color(0xFF94A3B8), Color(0xFF06B6D4)),
  ElysionPalette('ruby-neon', 'Рубин × Неон', Color(0xFFE11D48), Color(0xFFF43F5E), Color(0xFFA855F7)),
  ElysionPalette('sunset-coral', 'Закат × Коралл', Color(0xFFF97316), Color(0xFFFB5A68), Color(0xFFE11D48)),
  ElysionPalette('midnight-ice', 'Полуночный Лёд', Color(0xFF2563EB), Color(0xFF38BDF8), Color(0xFF6366F1)),
  ElysionPalette('obsidian-silver', 'Обсидиан × Серебро', Color(0xFF475569), Color(0xFF94A3B8), Color(0xFF334155)),
];

const String kDefaultPaletteId = 'sunset-coral';

ElysionPalette paletteById(String id) => elysionPalettes.firstWhere(
      (p) => p.id == id,
      orElse: () => elysionPalettes.firstWhere((p) => p.id == kDefaultPaletteId),
    );

const Color kBgDark = Color(0xFF08070B);
const Color kCardGlass = Color(0x14FFFFFF);
const Color kCardBorder = Color(0x1EFFFFFF);
