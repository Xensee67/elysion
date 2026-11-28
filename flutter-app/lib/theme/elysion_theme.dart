import 'package:flutter/material.dart';

const String elysionNativeVersion = 'v1.3';
const String elysionNativeVersionName = 'В погоне за эталоном';

class NativeChangelogItem {
  final String version;
  final String name;
  final String description;
  const NativeChangelogItem(this.version, this.name, this.description);
}

const List<NativeChangelogItem> elysionNativeChangelog = [
  NativeChangelogItem(
    'v1.3',
    'В погоне за эталоном',
    'Починены все анимации Волны (Шёлк, Сияние, Пульсар) и живого фона плеера (Облачный Mesh, Шёлковый Mesh, настоящий OLED-гало); добавлена защита от случайного выхода свайпом, горизонтальный режим плеера, запоминание последнего трека, двойной тап по обложке для лайка, свайп по строке трека, интерактивный редактор кадрирования фото (аватар, баннер, обложка плейлиста), обновлённый нижний бар и шапка Библиотеки, бесшовный фон Профиля, Карточка артиста 2.0 с реальными портретами, полноценный экран «Мы вдвоём» с бейджами и моментами, расширенное меню трека с ручным подбором обложки и переименованием, компактная панель мультивыбора, полная настройка Волны, Очередь 2.0 с перетаскиванием и подстройка текста песни.',
  ),
  NativeChangelogItem(
    'v1.2',
    'Истинный облик',
    'Логотип «Коралловое стекло», живая интерактивная заставка без белого квадрата, возврат тёплой палитры и стеклянных карточек, Waveform-прогрессбар, мозаики 2×2, вход с PIN-кодом, аппаратный эквалайзер, Live Alerts, 3 виджета, App Shortcuts и 3D-параллакс обложки.',
  ),
  NativeChangelogItem(
    'v1.1',
    'Полный спектр',
    'Живой фон плеера по цветам обложки, вкладка «Волна», Live Jam, умный офлайн-кэш, таймер сна и скорость воспроизведения.',
  ),
  NativeChangelogItem(
    'v1.0',
    'Нативный рассвет',
    'Первый нативный релиз Elysion: аппаратный фоновый звук, общая облачная база, 8 палитр, Библиотека, Поиск и Карточка артиста.',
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
