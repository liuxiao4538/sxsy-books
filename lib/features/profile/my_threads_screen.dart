// 我的主题：按网站真实数据展示当前账号发过的主题，没发过则显示空态。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../thread/thread_screen.dart';

class MyThreadsScreen extends StatefulWidget {
  const MyThreadsScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<MyThreadsScreen> createState() => _MyThreadsScreenState();
}

class _MyThreadsScreenState extends State<MyThreadsScreen> {
  List<ForumThread> _items = [];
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
      final items = await widget.repo.fetchMyThreads();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(ForumThread t) {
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
    return Scaffold(
      appBar: AppBar(title: const Text('我的主题'), centerTitle: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.error_outline, size: 40, color: Colors.red[300]),
                      const SizedBox(height: 12),
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red, fontSize: 13)),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _load, child: const Text('重试')),
                    ]),
                  ),
                )
              : _items.isEmpty
                  ? RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 120),
                          Icon(Icons.article_outlined, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Center(
                              child: Text('没有发过帖子',
                                  style: TextStyle(fontSize: 18))),
                          SizedBox(height: 8),
                          Center(
                              child: Text('你发布的主题会显示在这里',
                                  style: TextStyle(
                                      color: Colors.grey, fontSize: 13))),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 1),
                        itemBuilder: (_, i) {
                          final t = _items[i];
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.article_outlined, size: 20),
                              title: Text(t.title,
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                [
                                  if (t.forumName.isNotEmpty) t.forumName,
                                  if (t.time.isNotEmpty) t.time,
                                  '${t.replies} 回复 · ${t.views} 浏览',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap: () => _open(t),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
