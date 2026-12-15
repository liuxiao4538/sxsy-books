// 个人资料详情页：点击"我的"页账号卡片进入，展示网站真实资料字段。
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';

class ProfileDetailScreen extends StatefulWidget {
  const ProfileDetailScreen({super.key, required this.repo, required this.guest});
  final ForumRepository repo;
  final bool guest;

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  UserProfile? _profile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _profile = widget.repo.profileCache.cached;
    if (!widget.guest) _load();
    else setState(() => _loading = false);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.repo.fetchProfile();
      if (mounted) setState(() => _profile = p);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('个人资料'), centerTitle: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : widget.guest
              ? const Center(child: Text('登录后查看个人资料'))
              : _error != null && _profile == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                              onPressed: _load, child: const Text('重试')),
                        ]),
                      ),
                    )
                  : _buildProfile(),
    );
  }

  Widget _buildProfile() {
    final p = _profile!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(Icons.person,
                      size: 44,
                      color: Theme.of(context).colorScheme.onPrimaryContainer),
                ),
                const SizedBox(height: 12),
                Text(p.username.isNotEmpty ? p.username : '未登录',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('用户组：${p.group.isNotEmpty ? p.group : '-'}',
                    style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _stat('${p.credits}', '积分'),
                _stat('${p.money}', '金钱'),
                _stat('${p.contribution}', '贡献'),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              _info('UID', p.uid.replaceFirst(RegExp(r'^UID'), '')),
              const Divider(height: 1, indent: 16),
              _info('注册时间', p.registered.isEmpty ? '-' : p.registered),
              const Divider(height: 1, indent: 16),
              _info('最后访问', p.lastVisit.isEmpty ? '-' : p.lastVisit),
            ]),
          ),
          const SizedBox(height: 12),
          // 站点资料页有"修改头像/个人资料/密码安全"等设置入口，引导浏览器打开
          Card(
            child: ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('在网站编辑个人资料'),
              subtitle: const Text('修改头像 / 密码安全 / 隐私筛选'),
              trailing: const Icon(Icons.open_in_browser, size: 18),
              onTap: () {
                final uri = Uri.parse(
                    'https://${widget.repo.site.host}/home.php?mod=spacecp&mobile=2');
                launchUrl(uri, mode: LaunchMode.externalApplication);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Column(children: [
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ]);

  Widget _info(String label, String value) => ListTile(
        title: Text(label),
        trailing: Text(value, style: const TextStyle(color: Colors.grey)),
      );
}
