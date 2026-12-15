// 备注与标签：给帖子加本地备注与自定义标签，列表可搜索/删除/进入原帖。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/thread_note_service.dart';

class ThreadNotesScreen extends StatefulWidget {
  const ThreadNotesScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<ThreadNotesScreen> createState() => _ThreadNotesScreenState();
}

class _ThreadNotesScreenState extends State<ThreadNotesScreen> {
  final ThreadNoteService _store = ThreadNoteService.instance;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _store.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  List<ThreadNote> get _filtered {
    final all = _store.items;
    if (_query.trim().isEmpty) return all;
    final q = _query.trim().toLowerCase();
    return all
        .where((n) =>
            n.title.toLowerCase().contains(q) ||
            n.note.toLowerCase().contains(q) ||
            n.tags.any((t) => t.toLowerCase().contains(q)))
        .toList();
  }

  Future<void> _addOrEdit({ThreadNote? existing}) async {
    final titleCtl = TextEditingController(text: existing?.title ?? '');
    final tagsCtl =
        TextEditingController(text: existing?.tags.join(' ') ?? '');
    final noteCtl = TextEditingController(text: existing?.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? '添加备注' : '编辑备注'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: titleCtl,
                decoration: const InputDecoration(
                    labelText: '帖子标题', hintText: '选填，便于识别')),
            const SizedBox(height: 8),
            TextField(
                controller: tagsCtl,
                decoration: const InputDecoration(
                    labelText: '标签', hintText: '空格分隔，如：玄幻 完结')),
            const SizedBox(height: 8),
            TextField(
                controller: noteCtl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: '备注')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true), child: const Text('保存')),
        ],
      ),
    );
    if (ok != true) return;
    final tid = existing?.tid ??
        'local_${DateTime.now().millisecondsSinceEpoch}';
    final note = ThreadNote(
      tid: tid,
      title: titleCtl.text.trim(),
      tags: tagsCtl.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList(),
      note: noteCtl.text.trim(),
      addedAt: existing?.addedAt ?? DateTime.now().millisecondsSinceEpoch,
    );
    await _store.add(note);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      appBar: AppBar(title: const Text('备注与标签'), centerTitle: true),
      floatingActionButton: FloatingActionButton(
        onPressed: _addOrEdit,
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: '搜索标题 / 备注 / 标签',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('暂无备注，点右下角添加'))
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = list[i];
                    return ListTile(
                      title: Text(
                          n.title.isEmpty ? '（无标题）' : n.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (n.note.isNotEmpty)
                            Text(n.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                          if (n.tags.isNotEmpty)
                            Wrap(
                              spacing: 4,
                              children: n.tags
                                  .map((t) => Chip(
                                      label: Text(t,
                                          style: const TextStyle(fontSize: 11)),
                                      padding: EdgeInsets.zero,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap))
                                  .toList(),
                            ),
                        ],
                      ),
                      isThreeLine: true,
                      onTap: () => _addOrEdit(existing: n),
                      onLongPress: () async {
                        await _store.remove(n.tid);
                        if (mounted) setState(() {});
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
