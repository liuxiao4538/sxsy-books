import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/blocked_forums_service.dart';
import '../../services/forum_repository.dart';
import '../../services/quick_view_settings_service.dart';
import '../../services/search_history_service.dart';
import '../signin/sign_in_screen.dart';
import '../thread/thread_screen.dart';
import '../thread/post_screen.dart';

// 速览设置页与本文件同目录，直接 import
import 'quick_view_settings_screen.dart';

/// 首页 tab：顶部四栏可滑动（最新主题/最新回复/论坛热帖/精华帖子）+ 下部分区版块
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<HomeFeed> _feeds = [];
  List<ForumGroup> _groups = [];
  bool _loading = true;
  String? _error;
  bool _signedIn = false;
  final Set<String> _collapsedGroups = {};
  final _blocked = BlockedForumsService.instance;
  final _quick = QuickViewSettingsService.instance;

  List<HomeFeed> get _visibleFeeds =>
      _feeds.where((f) => _quick.isVisible(f.title)).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repo.fetchHomeFeeds(),
        widget.repo.fetchGroups(),
        _blocked.init(),
        _quick.init(),
      ]);
      if (mounted) {
        setState(() {
          _feeds = results[0] as List<HomeFeed>;
          _groups = results[1] as List<ForumGroup>;
        });
      }
      // 签到状态失败不影响首页主体
      try {
        final sign = await widget.repo.fetchSignInfo();
        final status = sign['status'] ?? '';
        final signed = status.contains('已签到') && !status.contains('未签到');
        if (mounted) setState(() => _signedIn = signed);
      } catch (_) {}
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _visible(ForumCategory c) => !_blocked.isBlocked(c.fid);

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (_feeds.isNotEmpty) _feedSection(),
          _groupsSection(),
        ],
      ),
    );
  }

  Widget _feedSection() {
    final feeds = _visibleFeeds;
    if (feeds.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const Icon(Icons.view_column_outlined, color: Colors.grey),
              const SizedBox(width: 12),
              const Expanded(
                  child: Text('速览栏目已全部关闭',
                      style: TextStyle(color: Colors.grey))),
              TextButton(
                onPressed: _openQuickSettings,
                child: const Text('去开启'),
              ),
            ]),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('速览',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Row(children: [
                IconButton(
                  icon: const Icon(Icons.tune, size: 20),
                  tooltip: '速览设置',
                  onPressed: _openQuickSettings,
                ),
                _signinButton(),
              ]),
            ],
          ),
        ),
        SizedBox(
          height: (_quick.lines * 34 + 56).toDouble(),
          child: DefaultTabController(
            length: feeds.length,
            child: Column(
              children: [
                TabBar(
                  // 固定四栏均分宽度，避免"精华帖子"被挤出屏幕截字；列表仍可左右滑动
                  isScrollable: false,
                  labelPadding: EdgeInsets.zero,
                  tabs: feeds
                      .map((f) => Tab(
                            child: Text(
                              f.title,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                ),
                Expanded(
                  child: TabBarView(
                    children: feeds.map((f) => _feedList(f)).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openQuickSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const QuickViewSettingsScreen()),
    );
    await _quick.init();
    if (mounted) setState(() {});
  }

  Widget _signinButton() {
    return TextButton.icon(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SignInScreen(repo: widget.repo)),
        );
        await _load();
      },
      icon: Icon(_signedIn ? Icons.check_circle : Icons.calendar_today,
          size: 18, color: _signedIn ? Colors.green : null),
      label: Text(_signedIn ? '已领取' : '签到',
          style: TextStyle(color: _signedIn ? Colors.green : null)),
    );
  }

  Widget _feedList(HomeFeed feed) {
    if (feed.threads.isEmpty) {
      return const Center(child: Text('暂无内容'));
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: feed.threads.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final t = feed.threads[i];
        return ListTile(
          dense: true,
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: t.time.isNotEmpty
              ? Text(t.time,
                  style: const TextStyle(fontSize: 11, color: Colors.grey))
              : null,
          onTap: () => _openThread(t),
        );
      },
    );
  }

  Widget _groupsSection() {
    final visibleGroups = _groups
        .map((g) => ForumGroup(
              name: g.name,
              categories: g.categories.where(_visible).toList(),
            ))
        .where((g) => g.categories.isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text('热门版块',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
        for (final g in visibleGroups)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    child: Row(children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() {
                            if (_collapsedGroups.contains(g.name)) {
                              _collapsedGroups.remove(g.name);
                            } else {
                              _collapsedGroups.add(g.name);
                            }
                          }),
                          child: Row(children: [
                            Text(g.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 6),
                            Icon(
                              _collapsedGroups.contains(g.name)
                                  ? Icons.expand_more
                                  : Icons.expand_less,
                              size: 20,
                              color: Colors.grey,
                            ),
                          ]),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _openPostBoardPicker(g),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('发帖'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ]),
                  ),
                  if (!_collapsedGroups.contains(g.name))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: g.categories
                            .map((c) => ActionChip(
                                  label: Text(c.name),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ThreadListScreen(
                                          repo: widget.repo,
                                          fid: c.fid,
                                          title: c.name),
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _openThread(ForumThread t) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ThreadDetailScreen(
            repo: widget.repo, url: t.url, title: t.title),
      ),
    );
  }

  /// 分区「发帖」：弹出该分区下的版块供选择，再进入发帖页。
  void _openPostBoardPicker(ForumGroup group) {
    if (!widget.repo.client.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('发帖需要先登录账号')));
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('在「${group.name}」的哪个版块发帖？',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: group.categories
                    .where(_visible)
                    .map((c) => ListTile(
                          leading: const Icon(Icons.edit_outlined, size: 18),
                          title: Text(c.name),
                          trailing: const Icon(Icons.chevron_right, size: 16),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openPost(c);
                          },
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openPost(ForumCategory c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PostScreen(
          repo: widget.repo,
          fid: c.fid,
          forumName: c.name,
        ),
      ),
    );
  }
}

/// 搜索 tab：搜索框 + 搜索历史 + 结果（板块/用户/时间/回复/总数）
class SearchTab extends StatefulWidget {
  const SearchTab({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final _controller = TextEditingController();
  List<ForumThread> _results = [];
  int _total = 0;
  String _keyword = '';
  int _page = 1;
  int _totalPages = 1;
  String _searchId = '';
  bool _loading = false;
  bool _searched = false;
  String? _error;

  final _history = SearchHistoryService.instance;

  @override
  void initState() {
    super.initState();
    _history.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// 新搜索（第1页）。
  Future<void> _search([String? keyword]) async {
    final key = (keyword ?? _controller.text).trim();
    if (key.isEmpty) return;
    _controller.text = key;
    FocusScope.of(context).unfocus();
    await _history.add(key);
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
      _page = 1;
      _searchId = '';
    });
    await _fetchPage(key, 1, '');
  }

  /// 翻页：复用 searchid。
  Future<void> _goPage(int page) async {
    if (page < 1 || page > _totalPages || _loading || _keyword.isEmpty) return;
    setState(() => _loading = true);
    await _fetchPage(_keyword, page, _searchId);
  }

  Future<void> _fetchPage(String key, int page, String sid) async {
    try {
      final r = await widget.repo.searchWithTotal(key, page: page, searchId: sid);
      if (mounted) setState(() {
        _results = r.threads;
        _total = r.total;
        _keyword = key;
        _page = r.currentPage;
        _totalPages = r.totalPages;
        _searchId = r.searchId;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openThread(ForumThread t) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ThreadDetailScreen(
            repo: widget.repo, url: t.url, title: t.title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            const Icon(Icons.search, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  hintText: '搜索书名 / 关键词',
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _search(),
              ),
            ),
            IconButton(
              icon: _loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.search),
              onPressed: () => _search(),
            ),
          ]),
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(_error!, style: const TextStyle(color: Colors.red)),
        ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _searched
                ? _resultView()
                : _historyView(),
      ),
    ]);
  }

  Widget _resultView() {
    if (_results.isEmpty) {
      return const Center(child: Text('没有找到相关结果'));
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            _total > 0
                ? '共 $_total 条结果 · 第 $_page/$_totalPages 页'
                : '找到 ${_results.length} 条结果',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ),
      ),
      Expanded(
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _results.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) => _resultTile(_results[i]),
        ),
      ),
      // 翻页控件：位于结果列表底部，即底部 5 个功能键上方。
      if (_totalPages > 1)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: Colors.grey.shade300)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: (_page > 1 && !_loading) ? () => _goPage(_page - 1) : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('上一页'),
              ),
              Text('第 $_page / $_totalPages 页',
                  style: const TextStyle(fontSize: 13)),
              TextButton.icon(
                onPressed: (_page < _totalPages && !_loading)
                    ? () => _goPage(_page + 1)
                    : null,
                icon: const Icon(Icons.chevron_right),
                label: const Text('下一页'),
              ),
            ],
          ),
        ),
    ]);
  }

  Widget _resultTile(ForumThread t) {
    final meta = <String>[
      if (t.forumName.isNotEmpty) t.forumName,
      if (t.author.isNotEmpty) t.author,
      if (t.time.isNotEmpty) t.time,
      '${t.replies} 回复',
    ].join(' · ');
    return ListTile(
      title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(meta, style: const TextStyle(fontSize: 12)),
      onTap: () => _openThread(t),
    );
  }

  Widget _historyView() {
    final items = _history.items;
    if (items.isEmpty) {
      return const Center(child: Text('输入关键词开始搜索'));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('搜索历史',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            TextButton.icon(
              onPressed: () async {
                await _history.clear();
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('清空'),
            ),
          ],
        ),
        ...items.map((k) => ListTile(
              leading: const Icon(Icons.history, size: 18),
              title: Text(k),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () async {
                  await _history.remove(k);
                  if (mounted) setState(() {});
                },
              ),
              onTap: () => _search(k),
            )),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
