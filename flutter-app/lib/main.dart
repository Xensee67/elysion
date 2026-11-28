import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/home_shell.dart';
import 'screens/splash_and_auth.dart';
import 'services/audio_controller.dart';
import 'theme/elysion_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final ctrl = ElysionController();
  ctrl.init();
  runApp(ElysionApp(ctrl: ctrl));
}

class ElysionApp extends StatefulWidget {
  final ElysionController ctrl;
  const ElysionApp({super.key, required this.ctrl});

  @override
  State<ElysionApp> createState() => _ElysionAppState();
}

class _ElysionAppState extends State<ElysionApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ctrl,
      builder: (_, __) {
        final p = widget.ctrl.palette;
        return MaterialApp(
          title: 'Elysion',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: kBgDark,
            colorScheme: ColorScheme.dark(primary: p.c1, secondary: p.c2, surface: kBgDark),
            textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
            useMaterial3: true,
          ),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            child: _showSplash
                ? ElysionSplash(key: const ValueKey('splash'), onDone: () => setState(() => _showSplash = false))
                : ((widget.ctrl.currentUser == null || !widget.ctrl.pinVerified)
                    ? ProfileSelectScreen(key: const ValueKey('auth'), ctrl: widget.ctrl)
                    : HomeShell(key: const ValueKey('home'), ctrl: widget.ctrl)),
          ),
        );
      },
    );
  }
}
