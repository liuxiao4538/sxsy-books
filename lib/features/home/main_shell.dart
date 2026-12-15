import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/forum_models.dart';
import '../../services/blocked_forums_service.dart';
import '../../services/forum_repository.dart';
import '../../services/theme_service.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

/// 主壳：底部 5 个 tab（首页 / 收藏 / 搜索 / 消息 / 我的）
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.repo,
    required this.guest,
    required this.onExit,
  });
  final ForumRepository repo;
  final bool guest;
  final VoidCallback onExit;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  static const _items = [
    BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: '首页'),
    BottomNavigationBarItem(icon: Icon(Icons.star_border), activeIcon: Icon(Icons.star), label: '收藏'),
    BottomNavigationBarItem(icon: Icon(Icons.search), label: '搜索'),
    BottomNavigationBarItem(icon: Icon(Icons.mail_outline), activeIcon: Icon(Icons.mail), label: '消息'),
    BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(repo: widget.repo),
      _PlaceholderTab(
        icon: Icons.star_outline,
        title: '我的收藏',
        desc: '登录后可在网页端管理收藏，\n后续版本将支持在 APP 内查看。',
      ),
      SearchTab(repo: widget.repo),
      _PlaceholderTab(
        icon: Icons.mail_outline,
        title: '消息',
        desc: '站内私信功能开发中。',
      ),
      _ProfileTab(repo: widget.repo, guest: widget.guest, onExit: widget.onExit),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('尚香书苑'),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeService.instance.mode,
            builder: (_, mode, __) => IconButton(
              icon: Icon(mode == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode),
              tooltip: '切换夜间模式',
              onPressed: () => ThemeService.instance.toggle(),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: _items,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
      ),
    );
  }
}

/// 占位页（收藏/消息）
class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab(
      {required this.icon, required this.title, required this.desc});
  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(desc,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, height: 1.6)),
        ]),
      ),
    );
  }
}

/// 我的 tab：真实用户名/用户组/积分 + 签到 + 功能入口
class _ProfileTab extends StatefulWidget {
  const _ProfileTab(
      {required this.repo, required this.guest, required this.onExit});
  final ForumRepository repo;
  final bool guest;
  final VoidCallback onExit;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  UserProfile? _profile;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (!widget.guest) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await widget.repo.fetchProfile();
      // 签到信息从首页取
      final sign = await widget.repo.fetchSignInfo();
      if (mounted) {
        setState(() => _profile = UserProfile(
              username: p.username,
              uid: p.uid,
              group: p.group,
              credits: p.credits,
              money: p.money,
              contribution: p.contribution,
              registered: p.registered,
              lastVisit: p.lastVisit,
              signedIn: (sign['status'] ?? '').contains('已签到') &&
                  !(sign['status'] ?? '').contains('未签到'),
              signInfo: sign['meta'] ?? '',
              signinPath: sign['path'] ?? '',
            ));
      }
    } catch (_) {
      // 静默失败：下方显示占位
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _doSignIn() async {
    final path = _profile?.signinPath;
    if (path == null || path.isEmpty) return;
    final uri = Uri.tryParse(widget.repo.urls.absoluteUrl(path));
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return RefreshIndicator(
      onRefresh: widget.guest ? () async {} : _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(Icons.person,
                      size: 34,
                      color: Theme.of(context).colorScheme.onPrimaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.guest
                            ? '游客'
                            : (p?.username.isNotEmpty == true ? p!.username : '加载中…'),
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        widget.guest
                            ? '免登录浏览模式'
                            : (p?.group.isNotEmpty == true
                                ? '用户组：${p!.group} · UID ${p.uid.replaceFirst(RegExp(r'^UID'), '')}'
                                : widget.repo.site.host),
                        style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    ],
                  ),
                ),
                if (!widget.guest)
                  IconButton(
                    icon: const Icon(Icons.swap_horiz),
                    tooltip: '切换账号',
                    onPressed: widget.onExit,
                  ),
              ]),
            ),
          ),
          if (!widget.guest && p != null) ...[
            const SizedBox(height: 12),
            _creditCard(p),
            const SizedBox(height: 12),
            _signinCard(p),
          ],
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              _tile(Icons.bookmark_outline, '我的主题', context),
              _divider,
              _tile(Icons.forum_outlined, '我的回复', context),
              _divider,
              _tile(Icons.star_outline, '我的收藏', context),
              _divider,
              _tile(Icons.people_outline, '好友', context),
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              _tile(Icons.history, '浏览历史', context),
              _divider,
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('设置'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        SettingsScreen(repo: widget.repo, guest: widget.guest),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          Center(
            child: ElevatedButton.icon(
              onPressed: widget.onExit,
              icon: Icon(widget.guest ? Icons.login : Icons.logout),
              label: Text(widget.guest ? '登录账号' : '退出登录'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _creditCard(UserProfile p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _stat('${p.credits}', '积分'),
            _stat('${p.money}', '金钱'),
            _stat('${p.contribution}', '贡献'),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label) => Column(children: [
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ]);

  Widget _signinCard(UserProfile p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(Icons.calendar_today,
              color: p.signedIn ? Colors.green : Colors.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.signedIn ? '今日已签到' : '今日未签到',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if (p.signInfo.isNotEmpty)
                Text(p.signInfo,
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          ),
          if (!p.signedIn && p.signinPath.isNotEmpty)
            ElevatedButton(
              onPressed: _doSignIn,
              child: const Text('去签到'),
            ),
        ]),
      ),
    );
  }

  static const _divider = Divider(height: 1, indent: 56);

  Widget _tile(IconData icon, String label, BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$label：开发中')));
      },
    );
  }
}
