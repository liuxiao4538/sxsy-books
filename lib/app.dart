import 'package:flutter/material.dart';

import 'services/download_dir_service.dart';
import 'services/forum_repository.dart';
import 'services/search_history_service.dart';
import 'services/settings_prefs_service.dart';
import 'services/theme_service.dart';
import 'features/login/login_screen.dart';
import 'features/home/main_shell.dart';

class SxsyApp extends StatefulWidget {
  const SxsyApp({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<SxsyApp> createState() => _SxsyAppState();
}

class _SxsyAppState extends State<SxsyApp> {
  bool _loggedIn = false;
  bool _guest = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    await Future.wait([
      widget.repo.init(),
      ThemeService.instance.init(),
      SearchHistoryService.instance.init(),
      DownloadDirService.instance.init(),
    ]);
    if (mounted) {
      setState(() {
        _loggedIn = widget.repo.client.isLoggedIn;
        _checking = false;
      });
    }
  }

  void _enterGuest() => setState(() {
        _guest = true;
        _loggedIn = false;
      });

  void _onLoggedIn() => setState(() {
        _loggedIn = true;
        _guest = false;
      });

  void _exitToLogin() {
    widget.repo.logout();
    setState(() {
      _loggedIn = false;
      _guest = false;
    });
  }

  ThemeData _buildTheme(Brightness brightness) {
    final scheme =
        ColorScheme.fromSeed(seedColor: Colors.teal, brightness: brightness);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.instance.mode,
      builder: (context, themeMode, _) {
        return ValueListenableBuilder<double>(
          valueListenable: SettingsPrefsService.instance.fontScale,
          builder: (context, scale, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: '尚香书苑',
              theme: _buildTheme(Brightness.light),
              darkTheme: _buildTheme(Brightness.dark),
              themeMode: themeMode,
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                    textScaler: TextScaler.linear(scale)),
                child: child ?? const SizedBox.shrink(),
              ),
              home: _checking
                ? const Scaffold(body: Center(child: CircularProgressIndicator()))
                : (_loggedIn || _guest)
                    ? MainShell(
                        repo: widget.repo,
                        guest: _guest,
                        onExit: _exitToLogin,
                      )
                    : LoginScreen(
                        repo: widget.repo,
                        onLoggedIn: _onLoggedIn,
                        onGuest: _enterGuest,
                      ),
            );
          },
        );
      },
    );
  }
}
