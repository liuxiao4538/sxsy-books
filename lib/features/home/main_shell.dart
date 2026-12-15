import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/settings_prefs_service.dart';
import '../../services/theme_service.dart';
import '../profile/favorite_tab.dart';
import '../profile/profile_detail_screen.dart';
import '../message/message_tab.dart';
import '../signin/sign_in_screen.dart';
import '../profile/history_screen.dart';
import '../profile/my_threads_screen.dart';
import '../profile/reply_screen.dart';
import 'forum_display_card.dart';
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
      FavoriteTab(repo: widget.repo),
      SearchTab(repo: widget.repo),
      MessageTab(repo: widget.repo, guest: widget.guest),
      _ProfileTab(
        repo: widget.repo,
        guest: widget.guest,
        onExit: widget.onExit,
        onOpenFavorites: () => setState(() => _tab = 1),
      ),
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

/// 我的 tab：真实用户名/用户组/积分 + 签到 + 功能入口
class _ProfileTab extends StatefulWidget {
  const _ProfileTab({
    required this.repo,
    required this.guest,
    required this.onExit,
    required this.onOpenFavorites,
  });
  final ForumRepository repo;
  final bool guest;
  final VoidCallback onExit;
  final VoidCallback onOpenFavorites;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  UserProfile? _profile;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 先用缓存渲染真实用户名/积分，避免一进来就是"加载中…"
    _profile = widget.repo.profileCache.cached;
    if (!widget.guest) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.repo.fetchProfile();
      // 资料一拿到就先渲染，签到信息失败不连带清掉账号
      if (mounted) {
        setState(() {
          _profile = p;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '账号信息加载失败：${e is String ? e : e.toString()}');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    // 签到状态独立加载，失败只影响签到卡，不清账号资料
    try {
      final sign = await widget.repo.fetchSignInfo();
      if (mounted && _profile != null) {
        setState(() {
          _profile = _profile!.copyWith(
            signedIn: (sign['status'] ?? '').contains('已签到') &&
                !(sign['status'] ?? '').contains('未签到'),
            signInfo: sign['meta'] ?? '',
            signinPath: sign['path'] ?? '',
          );
        });
      }
    } catch (_) {}
  }

  Future<void> _doSignIn() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SignInScreen(repo: widget.repo)),
    );
    // 签到页返回后刷新"我的"页的签到状态
    await _load();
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
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileDetailScreen(
                    repo: widget.repo,
                    guest: widget.guest,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(Icons.person,
                        size: 34,
                        color: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.guest
                              ? '游客'
                              : (p?.username.isNotEmpty == true
                                  ? p!.username
                                  : (_error != null
                                      ? '点击重试加载账号'
                                      : '正在获取账号…')),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          widget.guest
                              ? '免登录浏览模式'
                              : (p?.group.isNotEmpty == true
                                  ? '用户组：${p!.group} · UID ${p.uid.replaceFirst(RegExp(r'^UID'), '')}'
                                  : (_error ?? widget.repo.site.host)),
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                ]),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(_error!, textAlign: TextAlign.left),
              ),
            ),
          if (!widget.guest && p != null) ...[
            if (!SettingsPrefsService.instance.hideCredit) ...[
              const SizedBox(height: 12),
              _creditCard(p),
            ],
            const SizedBox(height: 12),
            _signinCard(p),
          ],
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              _tile(Icons.bookmark_outline, '我的主题',
                  onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MyThreadsScreen(repo: widget.repo),
                        ),
                      )),
              _divider,
              _tile(Icons.forum_outlined, '我的回复',
                  onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReplyScreen(repo: widget.repo),
                        ),
                      )),
              _divider,
              _tile(Icons.star_outline, '我的收藏',
                  onTap: widget.onOpenFavorites),
              _divider,
              _tile(Icons.people_outline, '好友',
                  onTap: () => _notReady('好友')),
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              _tile(Icons.history, '浏览历史',
                  onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryScreen(repo: widget.repo),
                        ),
                      )),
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
          const SizedBox(height: 12),
          ForumDisplayCard(repo: widget.repo),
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

  Widget _tile(IconData icon, String label, {required VoidCallback onTap}) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }

  void _notReady(String label) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label：开发中')));
  }
}
