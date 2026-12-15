// 板块显示卡片：从设置页抽离的可复用组件（分组折叠 + 板块开关 + 恢复全部）。
// 「我的」tab 与设置页"首页版块"入口共用这一份，功能保持一致。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/blocked_forums_service.dart';
import '../../services/forum_repository.dart';

class ForumDisplayCard extends StatefulWidget {
  const ForumDisplayCard({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<ForumDisplayCard> createState() => _ForumDisplayCardState();
}

class _ForumDisplayCardState extends State<ForumDisplayCard> {
  final _blocked = BlockedForumsService.instance;
  List<ForumCategory> _categories = [];
  bool _loading = true;
  final Set<String> _collapsed = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, List<ForumCategory>> get _grouped {
    final result = <String, List<ForumCategory>>{};
    for (final c in _categories) {
      final key = c.groupName.isNotEmpty ? c.groupName : '其他';
      result.putIfAbsent(key, () => <ForumCategory>[]).add(c);
    }
    return result;
  }

  Future<void> _load() async {
    await _blocked.init();
    try {
      final cats = await widget.repo.fetchCategories();
      if (mounted) setState(() => _categories = cats);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('板块显示',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('关闭的板块将不在首页显示',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_categories.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('未能加载板块列表')),
            )
          else
            ..._grouped.entries.expand((entry) => [
                  InkWell(
                    onTap: () => setState(() {
                      if (_collapsed.contains(entry.key)) {
                        _collapsed.remove(entry.key);
                      } else {
                        _collapsed.add(entry.key);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Row(children: [
                        Expanded(
                          child: Text(entry.key,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        Icon(
                          _collapsed.contains(entry.key)
                              ? Icons.expand_more
                              : Icons.expand_less,
                          size: 20,
                          color: Colors.grey,
                        ),
                      ]),
                    ),
                  ),
                  if (!_collapsed.contains(entry.key))
                    ...entry.value.map((c) => SwitchListTile(
                          title: Text(c.name),
                          value: !_blocked.isBlocked(c.fid),
                          onChanged: (value) async {
                            await _blocked.setBlocked(c.fid, !value);
                            if (mounted) setState(() {});
                          },
                        )),
                ]),
          if (_blocked.blocked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    await _blocked.clear();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.restore, size: 16),
                  label: const Text('恢复显示全部板块'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
