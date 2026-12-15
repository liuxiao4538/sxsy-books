import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';

/// 版块主题列表
class ThreadListScreen extends StatefulWidget {
  const ThreadListScreen({
    super.key,
    required this.repo,
    required this.fid,
    required this.title,
  });
  final ForumRepository repo;
  final String fid;
  final String title;

  @override
  State<ThreadListScreen> createState() => _ThreadListScreenState();
}

class _ThreadListScreenState extends State<ThreadListScreen> {
  List<ForumThread> _threads = [];
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int page = 1}) async {
    setState(() {
      _loading = true;
      _error = null;
      _page = page;
    });
    try {
      final r = await widget.repo.fetchThreads(widget.fid, page: page);
      setState(() => _threads = r);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), centerTitle: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _load, child: const Text('重试')),
                  ]))
              : _threads.isEmpty
                  ? const Center(child: Text('暂无主题'))
                  : ListView.separated(
                      itemCount: _threads.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        if (i == _threads.length) return _pager();
                        final t = _threads[i];
                        return ListTile(
                          title: Text(t.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          subtitle: Text('${t.author} · 回复 ${t.replies}'),
                          trailing: t.isNew
                              ? const Icon(Icons.fiber_new, color: Colors.red)
                              : null,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ThreadDetailScreen(
                                  repo: widget.repo,
                                  url: t.url,
                                  title: t.title),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }

  Widget _pager() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: _page > 1 ? () => _load(page: _page - 1) : null,
              child: const Text('上一页'),
            ),
            const SizedBox(width: 16),
            Text('第 $_page 页'),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: () => _load(page: _page + 1),
              child: const Text('下一页'),
            ),
          ],
        ),
      );
}

/// 帖子详情
class ThreadDetailScreen extends StatefulWidget {
  const ThreadDetailScreen({
    super.key,
    required this.repo,
    required this.url,
    required this.title,
  });
  final ForumRepository repo;
  final String url;
  final String title;

  @override
  State<ThreadDetailScreen> createState() => _ThreadDetailScreenState();
}

class _ThreadDetailScreenState extends State<ThreadDetailScreen> {
  ThreadDetail? _detail;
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
      final d = await widget.repo.fetchThread(widget.url);
      setState(() => _detail = d);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  /// 解析失败时的兜底：显示原因 + 用浏览器打开原帖
  Widget _errorWithBrowserFallback(String message) {
    final uri = Uri.tryParse(widget.repo.urls.absoluteUrl(widget.url));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.article_outlined, size: 52, color: Colors.grey),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          if (uri != null)
            ElevatedButton.icon(
              onPressed: () =>
                  launchUrl(uri, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_browser),
              label: const Text('用浏览器打开原帖'),
            ),
          const SizedBox(height: 8),
          TextButton(onPressed: _load, child: const Text('重试')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorWithBrowserFallback(_error!)
              : _detail == null || _detail!.floors.isEmpty
                  ? _errorWithBrowserFallback('帖子内容解析为空，可能是模板结构不同或登录态失效')
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _detail!.floors.length,
                      separatorBuilder: (_, __) => const Divider(height: 24),
                      itemBuilder: (_, i) {
                        final f = _detail!.floors[i];
                        return _FloorCard(floor: f);
                      },
                    ),
    );
  }
}

class _FloorCard extends StatelessWidget {
  const _FloorCard({required this.floor});
  final ThreadFloor floor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CircleAvatar(
                radius: 14,
                child: Text('${floor.floor}',
                    style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(floor.author,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              Text(floor.time,
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
            const SizedBox(height: 10),
            _buildContent(floor.contentHtml),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(String html) {
    // 正文已由仓储层过滤广告并转为纯文本，这里按换行还原段落。
    final paragraphs = html
        .split(RegExp(r'\n+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (paragraphs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((p) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _SelectableTextWithLinks(p),
      )).toList(),
    );
  }
}

class _SelectableTextWithLinks extends StatelessWidget {
  const _SelectableTextWithLinks(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(text);
    if (uri != null && (uri.hasScheme)) {
      return RichText(
        text: TextSpan(
          text: text,
          style: const TextStyle(color: Colors.blue),
          recognizer: TapGestureRecognizer()
            ..onTap = () => launchUrl(uri, mode: LaunchMode.externalApplication),
        ),
      );
    }
    return SelectableText(text, style: const TextStyle(fontSize: 14, height: 1.5));
  }
}
