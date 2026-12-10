import 'package:flutter/material.dart';

const String elysionNativeVersion = 'v1.5';
const String elysionNativeVersionName = 'В такт';

class NativeChangelogItem {
  final String version;
  final String name;
  final String description;
  const NativeChangelogItem(this.version, this.name, this.description);
}

const List<NativeChangelogItem> elysionNativeChangelog = [
  NativeChangelogItem('v1.5', 'В такт', 'Общая очередь, карточки цитат и движение фона под музыку.'),
  NativeChangelogItem(
    'v1.4',
    'Импульс перемен',
    'Полностью переработан экран текста песни (компактная шапка, безупречный авто-скролл по центру, дисковый офлайн-кэш и Карточки-цитаты); добавлена вложенная навигация — мини-плеер и нижняя панель всегда остаются на месте; Карточка артиста 2.0 с защитой статус-бара, блоками Топ-5, Все треки и «Встречается в плейлистах»; идеальный альбомный режим плеера и чистый переход открытия/закрытия; живые карусели обложек, наклон карточки на Волне, показ заметки «Наш момент» в плеере; реальная запись статистики прослушиваний в облако; выбор закреплённого трека из Профиля, расширенный Профиль Маши, добавление треков и удаление плейлиста, поиск по плейлистам, уведомления Live Jam поверх вкладок, Crossfade, офлайн-загрузка плейлистов и реальные обложки на виджетах.',
  ),
  NativeChangelogItem(
    'v1.3',
    'В погоне за эталоном',
    'Починены все анимации Волны и живого фона плеера, добавлена защита от случайного выхода, редактор кадрирования фото, обновлённый нижний бар, экран «Мы вдвоём» с бейджами, расширенное меню трека, компактный мультивыбор, полная настройка Волны и Очередь 2.0.',
  ),
  NativeChangelogItem(
    'v1.2',
    'Истинный облик',
    'Логотип «Коралловое стекло», живая интерактивная заставка без белого квадрата, тёплая палитра, Waveform-прогрессбар, вход с PIN-кодом, аппаратный эквалайзер, Live Alerts, 3 виджета, App Shortcuts и 3D-параллакс обложки.',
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
