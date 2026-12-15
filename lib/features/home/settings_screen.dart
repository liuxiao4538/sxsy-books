// 设置页：板块屏蔽（隐藏/显示）+ 主题切换
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/blocked_forums_service.dart';
import '../../services/forum_repository.dart';
import '../../services/theme_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.repo, required this.guest});
  final ForumRepository repo;
  final bool guest;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _blocked = BlockedForumsService.instance;
  List<ForumCategory> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _blocked.init();
    try {
      final cats = await widget.repo.fetchCategories();
      if (mounted) setState(() => _categories = cats);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 外观
          Card(
            child: Column(children: [
              const ListTile(
                leading: Icon(Icons.palette_outlined),
                title: Text('外观'),
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeService.instance.mode,
                builder: (_, mode, __) => Column(children: [
                  _radio('跟随系统', ThemeMode.system, mode),
                  _radio('浅色', ThemeMode.light, mode),
                  _radio('深色', ThemeMode.dark, mode),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text('板块显示',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('关闭的板块将不在首页显示',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_categories.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('未能加载板块列表')),
                  )
                else
                  ..._categories.map((c) => SwitchListTile(
                        title: Text(c.name),
                        subtitle: c.groupName.isNotEmpty
                            ? Text(c.groupName,
                                style: const TextStyle(fontSize: 11))
                            : null,
                        value: !_blocked.isBlocked(c.fid),
                        onChanged: (value) async {
                          await _blocked.setBlocked(c.fid, !value);
                          if (mounted) setState(() {});
                        },
                      )),
              ],
            ),
          ),
          if (_blocked.blocked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: TextButton.icon(
                  onPressed: () async {
                    await _blocked.clear();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.restore),
                  label: const Text('恢复显示全部板块'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _radio(String label, ThemeMode mode, ThemeMode current) {
    return RadioListTile<ThemeMode>(
      title: Text(label),
      value: mode,
      groupValue: current,
      onChanged: (_) => ThemeService.instance.setMode(mode),
    );
  }
}
