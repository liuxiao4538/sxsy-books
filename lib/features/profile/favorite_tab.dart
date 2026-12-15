// 底部"收藏"tab：与帖子详情页收藏按钮共用 FavoriteService 同一份数据。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/favorite_service.dart';
import '../../services/forum_repository.dart';
import '../thread/thread_screen.dart';

class FavoriteTab extends StatefulWidget {
  const FavoriteTab({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<FavoriteTab> createState() => _FavoriteTabState();
}

class _FavoriteTabState extends State<FavoriteTab> {
  final _service = FavoriteService.instance;

  @override
  void initState() {
    super.initState();
    // 结果不再缓存到本 State：Service 的 revision 变化会自动重建下方列表。
    // 这样帖子详情页收藏/取消收藏后，回到收藏 tab 立即看到最新数据。
    _service.init();
  }

  Future<void> _remove(FavoriteItem item) async {
    await _service.remove(item.tid);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已取消收藏：${item.title}')));
    }
  }

  void _open(FavoriteItem item) {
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
    return ValueListenableBuilder<int>(
      valueListenable: _service.revision,
      builder: (_, __, ___) {
        final items = _service.items;
        if (items.isEmpty) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star_border, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('还没有收藏', style: TextStyle(fontSize: 18)),
              SizedBox(height: 8),
              Text('在帖子详情页点"收藏"即可加入这里',
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
            ]),
          );
        }
        return RefreshIndicator(
          onRefresh: _service.init,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 1),
            itemBuilder: (_, i) {
              final item = items[i];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.star, color: Colors.amber),
                  title: Text(item.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: item.forumName.isNotEmpty
                      ? Text(item.forumName,
                          style: const TextStyle(fontSize: 12))
                      : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: '取消收藏',
                    onPressed: () => _remove(item),
                  ),
                  onTap: () => _open(item),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
