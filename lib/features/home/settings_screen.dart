// 设置页：按参考图分组（外观/阅读/个性化/账号/网络/关于）。
// 板块显示已移到「我的」tab，此处仅保留"首页版块"入口（共用同一组件）。
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_version.dart';
import '../../models/forum_models.dart';
import '../../services/download_dir_service.dart';
import '../../services/forum_repository.dart';
import '../../services/quick_view_settings_service.dart';
import '../../services/settings_prefs_service.dart';
import '../../services/site_settings_service.dart';
import '../../services/theme_service.dart';
import 'forum_display_screen.dart';
import 'quick_view_settings_screen.dart';
import 'thread_notes_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.repo, required this.guest});
  final ForumRepository repo;
  final bool guest;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _dirController = TextEditingController();
  final _prefs = SettingsPrefsService.instance;
  final _site = SiteSettingsService.instance;
  final _quick = QuickViewSettingsService.instance;
  final String _version = '$appVersion+$appBuildNumber';

  @override
  void initState() {
    super.initState();
    _dirController.text = DownloadDirService.instance.dir;
  }

  @override
  void dispose() {
    _dirController.dispose();
    super.dispose();
  }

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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('路径不能为空')));
      }
      return;
    }
    await DownloadDirService.instance.setDir(value);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存目录：$value')));
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickFontScale() async {
    final picked = await showDialog<double>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('字体大小'),
        children: [
          ...{'小': 0.85, '标准': 1.0, '大': 1.15, '特大': 1.3, '超大': 1.45}
              .entries
              .map((e) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, e.value),
                    child: Row(children: [
                      Text(e.key),
                      if ((_prefs.fontScale.value - e.value).abs() < 0.01)
                        const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(Icons.check, size: 18)),
                    ]),
                  ))
              .toList(),
        ],
      ),
    );
    if (picked != null) {
      await _prefs.setFontScale(picked);
      setState(() {});
    }
  }

  String _fontScaleLabel() {
    final v = _prefs.fontScale.value;
    if (v < 0.93) return '小';
    if (v < 1.08) return '标准';
    if (v < 1.22) return '大';
    if (v < 1.38) return '特大';
    return '超大';
  }

  Future<void> _pickImageLoadMode() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('图片加载'),
        children: [
          ...{'自动加载': 'auto', '点击查看': 'manual'}.entries
              .map((e) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, e.value),
                    child: Row(children: [
                      Text(e.key),
                      if (_prefs.imageLoadMode == e.value)
                        const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(Icons.check, size: 18)),
                    ]),
                  ))
              .toList(),
        ],
      ),
    );
    if (picked != null) {
      await _prefs.setImageLoadMode(picked);
      setState(() {});
    }
  }

  Future<void> _pickGifMode() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('帖子动图'),
        children: [
          ...{'直接播放': 'inline', '仅在查看器播放': 'viewer'}.entries
              .map((e) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, e.value),
                    child: Row(children: [
                      Text(e.key),
                      if (_prefs.gifMode == e.value)
                        const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(Icons.check, size: 18)),
                    ]),
                  ))
              .toList(),
        ],
      ),
    );
    if (picked != null) {
      await _prefs.setGifMode(picked);
      setState(() {});
    }
  }

  Future<void> _clearImageCache() async {
    imageCache.clear();
    imageCache.clearLiveImages();
    _toast('图片缓存已清理');
  }

  Future<void> _pickSite() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('连接设置'),
        children: [
          ...ForumSite.candidates.map((s) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, s.host),
                child: Row(children: [
                  Text(s.label),
                  if (_site.host == s.host)
                    const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.check, size: 18)),
                ]),
              )),
        ],
      ),
    );
    if (picked != null && picked != _site.host) {
      await _site.setHost(picked);
      setState(() {});
      _toast('站点已切换，重启 APP 生效');
    }
  }

  Future<void> _checkUpdate() async {
    try {
      if (await canLaunchUrl(Uri.parse(releaseUrl))) {
        await launchUrl(Uri.parse(releaseUrl),
            mode: LaunchMode.externalApplication);
      } else {
        _toast('无法打开更新页面');
      }
    } catch (_) {
      _toast('检查更新失败');
    }
  }

  Widget _group(String title, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(title,
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
          ),
          Card(child: Column(children: children)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 外观
          _group('外观', [
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeService.instance.mode,
              builder: (_, mode, __) => Column(children: [
                _tile(Icons.palette_outlined, '主题',
                    trailing: _themeLabel(mode), onTap: () => _pickTheme(mode)),
                const Divider(height: 1, indent: 56),
              ]),
            ),
            _tile(Icons.text_fields, '字体大小',
                trailing: _fontScaleLabel(), onTap: _pickFontScale),
          ]),
          // 阅读
          _group('阅读', [
            _tile(Icons.view_list_outlined, '加载与分页',
                trailing: _prefs.autoLoadNext ? '自动加载' : '手动翻页',
                onTap: () async {
                  await _prefs.setAutoLoadNext(!_prefs.autoLoadNext);
                  setState(() {});
                }),
            _tile(Icons.image_outlined, '图片加载',
                trailing: _prefs.imageLoadMode == 'auto' ? '自动加载' : '点击查看',
                onTap: _pickImageLoadMode),
            _tile(Icons.gif_box_outlined, '帖子动图',
                trailing: _prefs.gifMode == 'viewer' ? '仅在查看器播放' : '直接播放',
                onTap: _pickGifMode),
            _tile(Icons.format_list_bulleted, '速览',
                trailing: '${_quick.lines} 行',
                onTap: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const QuickViewSettingsScreen()));
                  await _quick.init();
                  setState(() {});
                }),
            _tile(Icons.cleaning_services_outlined, '清理图片缓存',
                onTap: _clearImageCache),
            const Divider(height: 1, indent: 56),
            _attachmentDirTile(),
          ]),
          // 个性化
          _group('个性化', [
            _tile(Icons.dashboard_outlined, '首页版块',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ForumDisplayScreen(repo: widget.repo)))),
            _tile(Icons.label_outline, '备注与标签',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ThreadNotesScreen(repo: widget.repo)))),
          ]),
          // 账号
          _group('账号', [
            _tile(Icons.tune, '论坛偏好',
                onTap: () => _pickForumPrefs()),
          ]),
          // 网络
          _group('网络', [
            _tile(Icons.language, '连接设置',
                trailing: _site.host, onTap: _pickSite),
          ]),
          // 关于
          _group('关于', [
            _tile(Icons.info_outline, '版本',
                trailing: _version, onTap: () {}),
            _tile(Icons.system_update_alt_outlined, '检查更新',
                onTap: _checkUpdate),
          ]),
        ],
      ),
    );
  }

  Widget _attachmentDirTile() => ListTile(
        leading: const Icon(Icons.folder_open_outlined),
        title: const Text('附件下载目录'),
        subtitle: Text(DownloadDirService.instance.dir,
            style: const TextStyle(fontSize: 11)),
        onTap: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => _DirSettingsScreen(
                      controller: _dirController,
                      onPick: _pickDir,
                      onSave: _saveDir)));
          setState(() {});
        },
      );

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };

  Future<void> _pickTheme(ThemeMode current) async {
    final picked = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('主题'),
        children: ThemeMode.values
            .map((m) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, m),
                  child: Row(children: [
                    Text(_themeLabel(m)),
                    if (m == current)
                      const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(Icons.check, size: 18)),
                  ]),
                ))
            .toList(),
      ),
    );
    if (picked != null) await ThemeService.instance.setMode(picked);
  }

  Future<void> _pickForumPrefs() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => const ForumPrefsScreen()));
    if (mounted) setState(() {});
  }

  Widget _tile(IconData icon, String title,
          {String? trailing, required VoidCallback onTap}) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing != null)
              Text(trailing,
                  style: const TextStyle(fontSize: 13, color: Colors.grey)),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
        onTap: onTap,
      );
}

// 附件目录子页：复用原有输入/选择/恢复默认逻辑。
class _DirSettingsScreen extends StatelessWidget {
  const _DirSettingsScreen(
      {required this.controller, required this.onPick, required this.onSave});
  final TextEditingController controller;
  final VoidCallback onPick;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('附件下载目录'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('附件将保存到此目录，默认本机 Download 文件夹',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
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
                    onPressed: onPick,
                    icon: const Icon(Icons.folder_special_outlined, size: 18),
                    label: const Text('选择目录'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () async {
                      await DownloadDirService.instance.reset();
                      controller.text = DownloadDirService.instance.dir;
                    },
                    icon: const Icon(Icons.restore, size: 18),
                    label: const Text('恢复默认'))),
          ]),
          const SizedBox(height: 10),
          SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                  onPressed: onSave,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('保存路径'))),
        ],
      ),
    );
  }
}

// 论坛偏好：与论坛浏览体验相关的开关。
class ForumPrefsScreen extends StatefulWidget {
  const ForumPrefsScreen({super.key});
  @override
  State<ForumPrefsScreen> createState() => _ForumPrefsScreenState();
}

class _ForumPrefsScreenState extends State<ForumPrefsScreen> {
  final _prefs = SettingsPrefsService.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('论坛偏好'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(children: [
              SwitchListTile(
                title: const Text('我的页隐藏积分卡'),
                subtitle: const Text('关闭后「我的」页不再显示积分/金钱/贡献'),
                value: _prefs.hideCredit,
                onChanged: (v) async {
                  await _prefs.setHideCredit(v);
                  setState(() {});
                },
              ),
              const Divider(height: 1, indent: 56),
              SwitchListTile(
                title: const Text('列表滚动到底自动加载下一页'),
                subtitle: const Text('关闭时用"下一页"按钮手动翻页'),
                value: _prefs.autoLoadNext,
                onChanged: (v) async {
                  await _prefs.setAutoLoadNext(v);
                  setState(() {});
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
