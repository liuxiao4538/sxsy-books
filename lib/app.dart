import 'package:flutter/material.dart';

import 'services/forum_repository.dart';
import 'services/theme_service.dart';
import 'features/login/login_screen.dart';
import 'features/home/home_screen.dart';

class SxsyApp extends StatefulWidget {
  const SxsyApp({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<SxsyApp> createState() => _SxsyAppState();
}

class _SxsyAppState extends State<SxsyApp> {
  bool _loggedIn = false;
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
    ]);
    if (mounted) {
      setState(() {
        _loggedIn = widget.repo.client.isLoggedIn;
        _checking = false;
      });
    }
  }

  ThemeData _buildTheme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.teal, brightness: brightness);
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
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: '尚香书苑',
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          themeMode: themeMode,
          home: _checking
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : _loggedIn
                  ? HomeScreen(
                      repo: widget.repo,
                      onLogout: () => setState(() => _loggedIn = false),
                    )
                  : LoginScreen(
                      repo: widget.repo,
                      onLoggedIn: () => setState(() => _loggedIn = true),
                    ),
        );
      },
    );
  }
}
