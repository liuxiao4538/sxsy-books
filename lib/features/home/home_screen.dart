import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/search_history_service.dart';
import '../thread/thread_screen.dart';

/// 首页 tab：版块列表（作为 MainShell 的子页面，不含 AppBar）
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ForumCategory> _categories = [];
  bool _loading = true;
  String? _error;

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
      final cats = await widget.repo.fetchCategories();
      if (mounted) setState(() => _categories = cats);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_outline, size: 48, color: Colors.grey),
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
    if (_categories.isEmpty) {
      return const Center(child: Text('未解析到版块，站点结构可能已变化'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final c = _categories[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(c.name),
              subtitle: Text('fid=${c.fid}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ThreadListScreen(
                      repo: widget.repo, fid: c.fid, title: c.name),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 搜索 tab：搜索框 + 搜索历史 + 结果
class SearchTab extends StatefulWidget {
  const SearchTab({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final _controller = TextEditingController();
  List<ForumThread> _results = [];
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
    });
    try {
      final r = await widget.repo.search(key);
      if (mounted) setState(() => _results = r);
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
          repo: widget.repo,
          url: t.url,
          title: t.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: const InputDecoration(
                  labelText: '搜索书名 / 关键词', border: OutlineInputBorder()),
              onSubmitted: (_) => _search(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () => _search(),
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search),
          ),
        ]),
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
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final t = _results[i];
        return ListTile(
          title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(t.author),
          onTap: () => _openThread(t),
        );
      },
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
