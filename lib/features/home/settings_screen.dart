// 设置页：板块屏蔽（隐藏/显示）+ 主题切换 + 附件下载目录
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../models/forum_models.dart';
import '../../services/blocked_forums_service.dart';
import '../../services/download_dir_service.dart';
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
  final _dirController = TextEditingController();
  List<ForumCategory> _categories = [];
  bool _loading = true;
  final Set<String> _collapsed = {};

  @override
  void initState() {
    super.initState();
    _dirController.text = DownloadDirService.instance.dir;
    _load();
  }

  @override
  void dispose() {
    _dirController.dispose();
    super.dispose();
  }

  Map<String, List<ForumCategory>> get _grouped {
    final result = <String, List<ForumCategory>>{};
    for (final c in _categories) {
      final key = c.groupName.isNotEmpty ? c.groupName : '其他';
      result.putIfAbsent(key, () => <ForumCategory>[]).add(c);
    }
    return result;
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

  /// 打开系统目录选择器（file_picker），选中的目录写入配置。
  Future<void> _pickDir() async {
    final picked = await FilePicker.getDirectoryPath();
    if (picked == null || picked.isEmpty) return;
    await DownloadDirService.instance.setDir(picked);
    if (mounted) setState(() => _dirController.text = picked);
  }

  Future<void> _saveDir() async {
    final value = _dirController.text.trim();
    if (value.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('路径不能为空')));
      }
      return;
    }
    await DownloadDirService.instance.setDir(value);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存目录：$value')));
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
          // 附件下载目录
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.folder_open_outlined),
                  SizedBox(width: 8),
                  Text('附件下载目录',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ]),
                const SizedBox(height: 6),
                const Text('附件将保存到此目录，默认本机 Download 文件夹',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 12),
                TextField(
                  controller: _dirController,
                  decoration: const InputDecoration(
                    labelText: '保存路径',
                    hintText: '/storage/emulated/0/Download',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDir,
                      icon: const Icon(Icons.folder_special_outlined, size: 18),
                      label: const Text('选择目录'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await DownloadDirService.instance.reset();
                        if (mounted) {
                          setState(() =>
                              _dirController.text = DownloadDirService.instance.dir);
                        }
                      },
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('恢复默认'),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saveDir,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('保存路径'),
                  ),
                ),
              ]),
            ),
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
                  ..._grouped.entries.expand((entry) => [
                        InkWell(
                          onTap: () => setState(() {
                            if (_collapsed.contains(entry.key)) {
                              _collapsed.remove(entry.key);
                            } else {
                              _collapsed.add(entry.key);
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                            child: Row(children: [
                              Expanded(
                                child: Text(entry.key,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ),
                              Icon(
                                _collapsed.contains(entry.key)
                                    ? Icons.expand_more
                                    : Icons.expand_less,
                                size: 20,
                                color: Colors.grey,
                              ),
                            ]),
                          ),
                        ),
                        if (!_collapsed.contains(entry.key))
                          ...entry.value.map((c) => SwitchListTile(
                                title: Text(c.name),
                                value: !_blocked.isBlocked(c.fid),
                                onChanged: (value) async {
                                  await _blocked.setBlocked(c.fid, !value);
                                  if (mounted) setState(() {});
                                },
                              )),
                      ]),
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
