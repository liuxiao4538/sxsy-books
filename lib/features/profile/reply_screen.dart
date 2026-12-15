// 我的-我的回复：显示在帖子内回复过别人的内容（本地留档）。
// 用户说明：时间戳后续再补，当前先占位展示内容。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/reply_service.dart';
import '../thread/thread_screen.dart';

class ReplyScreen extends StatefulWidget {
  const ReplyScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<ReplyScreen> createState() => _ReplyScreenState();
}

class _ReplyScreenState extends State<ReplyScreen> {
  late final ReplyService _service;
  List<ReplyItem> _items = [];

  @override
  void initState() {
    super.initState();
    _service = widget.repo.reply;
    _service.init().then((_) {
      if (mounted) setState(() => _items = _service.items);
    });
  }

  Future<void> _reload() async {
    await _service.init();
    if (mounted) setState(() => _items = _service.items);
  }

  void _open(ReplyItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ThreadDetailScreen(
          repo: widget.repo,
          url: 'forum.php?mod=viewthread&tid=${item.tid}&mobile=2',
          title: item.threadTitle.isEmpty ? '帖子详情' : item.threadTitle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的回复'), centerTitle: true),
      body: _items.isEmpty
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.forum_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('还没有回复记录', style: TextStyle(fontSize: 18)),
                SizedBox(height: 8),
                Text('在帖子内回复后，内容会显示在这里',
                    style: TextStyle(color: Colors.grey, fontSize: 13)),
              ]),
            )
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final item = _items[i];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('回复了：${item.threadTitle.isEmpty ? "帖子" : item.threadTitle}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 6),
                          Text(item.content,
                              style: const TextStyle(fontSize: 14, height: 1.5),
                              maxLines: 6,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                  item.synced ? '已同步到站点' : '本地记录',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: item.synced
                                          ? Colors.green
                                          : Colors.orange)),
                              TextButton(
                                onPressed: () => _open(item),
                                child: const Text('查看原帖'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
