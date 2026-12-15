// 我的-浏览历史：仅记录手机端真正打开过的帖子。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/history_service.dart';
import '../thread/thread_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _service = HistoryService.instance;
  List<HistoryItem> _items = [];

  @override
  void initState() {
    super.initState();
    _service.init().then((_) {
      if (mounted) setState(() => _items = _service.items);
    });
  }

  Future<void> _reload() async {
    await _service.init();
    if (mounted) setState(() => _items = _service.items);
  }

  void _open(HistoryItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ThreadDetailScreen(
          repo: widget.repo,
          url: item.url,
          title: item.title.isEmpty ? '帖子详情' : item.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('浏览历史'),
        centerTitle: true,
        actions: [
          if (_items.isNotEmpty)
            TextButton.icon(
              onPressed: () async {
                await _service.clear();
                await _reload();
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('清空'),
            ),
        ],
      ),
      body: _items.isEmpty
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.history, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('还没有浏览记录', style: TextStyle(fontSize: 18)),
                SizedBox(height: 8),
                Text('打开过的帖子会记录在这里',
                    style: TextStyle(color: Colors.grey, fontSize: 13)),
              ]),
            )
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 1),
                itemBuilder: (_, i) {
                  final item = _items[i];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.history, size: 20),
                      title: Text(item.title,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: item.forumName.isNotEmpty
                          ? Text(item.forumName,
                              style: const TextStyle(fontSize: 12))
                          : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: '删除记录',
                        onPressed: () async {
                          await _service.remove(item.tid);
                          await _reload();
                        },
                      ),
                      onTap: () => _open(item),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
