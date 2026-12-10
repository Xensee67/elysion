import '../services/native_bridge.dart';
import 'package:flutter/material.dart';
import '../services/audio_controller.dart';
import '../theme/elysion_theme.dart';
import '../widgets/elysion_brand.dart';

class SettingsScreen extends StatefulWidget {
  final ElysionController ctrl;
  final VoidCallback? onBack;
  const SettingsScreen({super.key, required this.ctrl, this.onBack});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _showChangePinDialog() {
    final tc = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF18121B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Сменить PIN-код', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: tc,
          keyboardType: TextInputType.number,
          maxLength: 4,
          style: const TextStyle(color: Colors.white, letterSpacing: 6, fontSize: 20),
          decoration: InputDecoration(
            hintText: '4 цифры',
            hintStyle: const TextStyle(color: Colors.white38, letterSpacing: 1),
            filled: true,
            fillColor: cAlpha(Colors.white, 0.08),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              final v = tc.text.trim();
              if (v.length == 4 && int.tryParse(v) != null) {
                widget.ctrl.setPinCode(v);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN-код обновлён')));
              }
            },
            child: Text('Сохранить', style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showChangelog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF5140F17),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 16),
            const Text('История обновлений', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            ...elysionNativeChangelog.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GlassCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: cAlpha(widget.ctrl.palette.c2, 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(item.version, style: TextStyle(color: widget.ctrl.palette.c2, fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                            const SizedBox(width: 10),
                            Text('«${item.name}»', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(item.description, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45)),
                      ],
                    ),
                  ),
                )),
          ],
        ),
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
        final mb = (ctrl.cacheSizeBytes / (1024 * 1024)).toStringAsFixed(1);
        final userName = (ctrl.currentUser ?? 'he') == 'he' ? 'Рома' : 'Маша';

        return Scaffold(
          backgroundColor: kBgDark,
          body: AmbientBackdrop(
            c1: p.c1,
            c2: p.c2,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 175),
                children: [
                  // Header matching Web v3.2
                  Row(
                    children: [
                      TapScale(
                        onTap: () => widget.onBack != null ? widget.onBack!() : Navigator.of(context).pop(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cAlpha(Colors.white, 0.08),
                            border: Border.all(color: cAlpha(Colors.white, 0.12)),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Настройки', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                          Text('Персональные настройки · $userName', style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 1. Внешний вид + Живой фон плеера
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader(Icons.palette_outlined, 'Внешний вид', 'Акцентная палитра интерфейса', p),
                        const SizedBox(height: 14),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: elysionPalettes.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 1.85,
                          ),
                          itemBuilder: (_, i) {
                            final pal = elysionPalettes[i];
                            final active = ctrl.paletteId == pal.id;
                            return TapScale(
                              onTap: () { ctrl.haptic(); ctrl.setPalette(pal.id); },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: active ? cAlpha(Colors.white, 0.14) : cAlpha(Colors.white, 0.05),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: active ? cAlpha(Colors.white, 0.45) : cAlpha(Colors.white, 0.09)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: pal.c1)),
                                        const SizedBox(width: 6),
                                        Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: pal.c2)),
                                      ],
                                    ),
                                    Text(
                                      pal.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        const Text('Живой фон плеера', style: TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        const Text('Адаптация под цвета обложки трека', style: TextStyle(color: Colors.white54, fontSize: 12)),
                        const SizedBox(height: 12),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.75,
                          children: [
                            _bgCard('Облачный Mesh', '4 цвета обложки', ctrl.playerBgMode == 'mesh', p, () => ctrl.setPlayerBgMode('mesh')),
                            _bgCard('Шёлковый Mesh', 'Глубокий жидкий шёлк', ctrl.playerBgMode == 'silk', p, () => ctrl.setPlayerBgMode('silk')),
                            _bgCard('OLED-гало', 'Свечение вокруг обложки', ctrl.playerBgMode == 'bloom', p, () => ctrl.setPlayerBgMode('bloom')),
                            _bgCard('Статичный', 'Экономия заряда', ctrl.playerBgMode == 'static', p, () => ctrl.setPlayerBgMode('static')),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. «Сейчас играет»
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader(Icons.monitor_heart_outlined, '«Сейчас играет»', 'Жесты, тактильный отклик и экран', p),
                        const SizedBox(height: 8),
                        _toggleRow('Свайп обложки для смены трека', 'Листай влево/вправо по обложке и мини-плееру', ctrl.swipeCoverEnabled, p, (v) => ctrl.setBoolSetting('elysion_swipe_cover', v)),
                        _toggleRow('Авто-открытие текста песни', 'Сразу загружать текст при смене трека', ctrl.autoOpenLyrics, p, (v) => ctrl.setBoolSetting('elysion_auto_lyrics', v)),
                        _toggleRow('Отключить эффекты вибрации', 'Убрать тактильный отклик на вкладках и жестах', ctrl.disableHaptics, p, (v) => ctrl.setBoolSetting('elysion_no_haptics', v)),
                        _toggleRow('Не гасить экран в плеере', 'Удобно держать текст песни открытым', ctrl.keepScreenOn, p, (v) => ctrl.setBoolSetting('elysion_keep_screen', v)),
                        _toggleRow('3D-параллакс обложки', 'Мягкий наклон обложки от гироскопа', ctrl.parallaxEnabled, p, (v) => ctrl.setBoolSetting('elysion_parallax', v)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Воспроизведение и звук (Эквалайзер + Таймер сна)
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader(Icons.headphones_rounded, 'Воспроизведение и звук', 'Эквалайзер и таймер сна', p),
                        const SizedBox(height: 14),
                        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Движение под музыку'), value: ctrl.bassEnabled, onChanged: (on) async {
                          final ok = await ctrl.enableBass(on);
                          if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Для этого эффекта нужен доступ к звуку')));
                        }),
                        if (ctrl.eqGains.isNotEmpty) SizedBox(width: double.infinity, height: 44, child: CustomPaint(painter: _EqCurve(ctrl.eqGains, p.c2))),
                        const Text('Эквалайзер', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 3.1,
                          children: [
                            _pillBtn('Обычный', ctrl.eqPreset == 'normal', p, () => ctrl.applyEqPreset('normal')),
                            _pillBtn('Мягкий бас', ctrl.eqPreset == 'bass', p, () => ctrl.applyEqPreset('bass')),
                            _pillBtn('Чистый вокал', ctrl.eqPreset == 'vocal', p, () => ctrl.applyEqPreset('vocal')),
                            _pillBtn('Ночной', ctrl.eqPreset == 'night', p, () => ctrl.applyEqPreset('night')),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Таймер сна (плавное затухание)', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                            Text(
                              ctrl.sleepMode == 'off' ? 'Выкл' : (ctrl.sleepMode == 'track' ? 'Трек' : '${ctrl.sleepMode}м'),
                              style: TextStyle(color: p.c2, fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _pillBtn('Выкл', ctrl.sleepMode == 'off', p, () => ctrl.setSleepMode('off'))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('15м', ctrl.sleepMode == '15', p, () => ctrl.setSleepMode('15'))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('30м', ctrl.sleepMode == '30', p, () => ctrl.setSleepMode('30'))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('60м', ctrl.sleepMode == '60', p, () => ctrl.setSleepMode('60'))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('Трек', ctrl.sleepMode == 'track', p, () => ctrl.setSleepMode('track'))),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Плавный переход (Crossfade)', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                            Text(ctrl.crossfadeSec == 0 ? 'Выкл' : '${ctrl.crossfadeSec} с', style: TextStyle(color: p.c2, fontSize: 12.5, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _pillBtn('Выкл', ctrl.crossfadeSec == 0, p, () => ctrl.setCrossfadeSec(0))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('3 с', ctrl.crossfadeSec == 3, p, () => ctrl.setCrossfadeSec(3))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('5 с', ctrl.crossfadeSec == 5, p, () => ctrl.setCrossfadeSec(5))),
                            const SizedBox(width: 6),
                            Expanded(child: _pillBtn('8 с', ctrl.crossfadeSec == 8, p, () => ctrl.setCrossfadeSec(8))),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 4. Библиотека и обложки
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader(Icons.image_outlined, 'Библиотека и обложки', 'Поиск HD-обложек через Deezer и iTunes', p),
                        const SizedBox(height: 12),
                        if (ctrl.coverRefreshStatus.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(ctrl.coverRefreshStatus, style: TextStyle(color: p.c2, fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ),
                        _fullActionBtn('Обновить пустые HD-обложки', () => ctrl.batchRefreshCovers(onlyEmpty: true)),
                        const SizedBox(height: 8),
                        _fullActionBtn('Переподобрать все обложки', () => ctrl.batchRefreshCovers(onlyEmpty: false)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 5. Аккаунт (Аватар, баннер, PIN, смена профиля)
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader(Icons.lock_outline_rounded, 'Аккаунт', 'Аватар, баннер, PIN и смена профиля', p),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(child: _fullActionBtn('Загрузить аватар', () async {
      final raw = await NativeBridge.pickImageBase64();
      if (raw == null || !mounted) return;
      final cropped = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => ImageCropScreen(dataUri: raw, title: 'Кадрирование аватара', aspectRatio: 1.0, circleMask: true),
      ));
      if (cropped != null) await ctrl.setProfileImageDirect(isBanner: false, base64Uri: cropped);
    })),
                            const SizedBox(width: 10),
                            Expanded(child: _fullActionBtn('Обложка профиля', () async {
      final raw = await NativeBridge.pickImageBase64();
      if (raw == null || !mounted) return;
      final cropped = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => ImageCropScreen(dataUri: raw, title: 'Кадрирование обложки профиля', aspectRatio: 1.65, circleMask: false),
      ));
      if (cropped != null) await ctrl.setProfileImageDirect(isBanner: true, base64Uri: cropped);
    })),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _fullActionBtn('Сменить PIN-код', _showChangePinDialog)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TapScale(
                                onTap: () {
                                  if (widget.onBack != null) widget.onBack!();
                                  ctrl.logout();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: cAlpha(p.c2, 0.22),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: cAlpha(p.c2, 0.4)),
                                  ),
                                  child: const Text('Сменить профиль', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 6. Офлайн-кэш треков
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Офлайн-кэш треков', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('Сохранено: ${ctrl.cachedTrackIds.length} тр. · $mb МБ', style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () { ctrl.haptic(); ctrl.clearAudioCache(); },
                          child: Text('Очистить', style: TextStyle(color: p.c2, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 7. История обновлений
                  TapScale(
                    onTap: _showChangelog,
                    child: GlassCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: cAlpha(p.c2, 0.2)),
                            child: const Icon(Icons.history_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('История обновлений', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                                Text('Elysion Native $elysionNativeVersion · «$elysionNativeVersionName»', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(color: cAlpha(Colors.white, 0.1), borderRadius: BorderRadius.circular(14)),
                            child: const Text(elysionNativeVersion, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Elysion Native $elysionNativeVersion', style: TextStyle(color: Colors.white38, fontSize: 12)),
                        Text('Разработано : Xensee Studio', style: TextStyle(color: Colors.white38, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionHeader(IconData icon, String title, String sub, ElysionPalette p) => Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cAlpha(p.c1, 0.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cAlpha(Colors.white, 0.12)),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
        ],
      );

  Widget _bgCard(String title, String sub, bool active, ElysionPalette p, VoidCallback onTap) => TapScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: active ? cAlpha(p.c2, 0.22) : cAlpha(Colors.white, 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: active ? p.c2 : cAlpha(Colors.white, 0.09)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11)),
            ],
          ),
        ),
      );

  Widget _toggleRow(String title, String sub, bool val, ElysionPalette p, ValueChanged<bool> onChanged) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: val,
              activeColor: Colors.white,
              activeTrackColor: p.c2,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: cAlpha(Colors.white, 0.16),
              onChanged: (v) { widget.ctrl.haptic(); onChanged(v); },
            ),
          ],
        ),
      );

  Widget _pillBtn(String label, bool active, ElysionPalette p, VoidCallback onTap) => TapScale(
        onTap: () { widget.ctrl.haptic(); onTap(); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: active ? LinearGradient(colors: [p.c1, p.c2]) : null,
            color: active ? null : cAlpha(Colors.white, 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? Colors.transparent : cAlpha(Colors.white, 0.09)),
          ),
          child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      );

  Widget _fullActionBtn(String label, VoidCallback onTap) => TapScale(
        onTap: () { widget.ctrl.haptic(); onTap(); },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cAlpha(Colors.white, 0.09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cAlpha(Colors.white, 0.1)),
          ),
          child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      );
}

class _EqCurve extends CustomPainter {
  final List<double> gains;
  final Color color;
  _EqCurve(this.gains, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < gains.length; i++) {
      final x = gains.length == 1 ? 0.0 : size.width * i / (gains.length - 1);
      final y = size.height * (0.5 - gains[i].clamp(-6, 6) / 14);
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    canvas.drawPath(path, Paint()..color = color..strokeWidth = 2..style = PaintingStyle.stroke);
  }
  @override
  bool shouldRepaint(_EqCurve old) => old.gains != gains || old.color != color;
}
