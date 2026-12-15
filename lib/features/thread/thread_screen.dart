import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;

import '../../models/forum_models.dart';
import '../../services/download_channel.dart';
import '../../services/download_dir_service.dart';
import '../../services/favorite_service.dart';
import '../../services/forum_repository.dart';
import '../../services/settings_prefs_service.dart';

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
  bool _loadingMore = false;
  bool _noMore = false;
  String? _error;
  final _scroll = ScrollController();

  bool get _autoLoad => SettingsPrefsService.instance.autoLoadNext;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_autoLoad || _loading || _loadingMore || _noMore || _error != null) {
      return;
    }
    if (_scroll.position.extentAfter < 200) _loadNext();
  }

  Future<void> _load({int page = 1}) async {
    setState(() {
      _loading = true;
      _error = null;
      _page = page;
      _noMore = false;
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

  Future<void> _loadNext() async {
    if (_loadingMore || _noMore) return;
    setState(() => _loadingMore = true);
    final next = _page + 1;
    try {
      final r = await widget.repo.fetchThreads(widget.fid, page: next);
      if (r.isEmpty) {
        setState(() => _noMore = true);
      } else {
        setState(() {
          _threads = [
            ..._threads,
            ...r.where((t) => !_threads.any((x) => x.url == t.url)),
          ];
          _page = next;
        });
      }
    } catch (_) {
      // 自动加载失败静默处理，用户仍可手动翻页
    } finally {
      setState(() => _loadingMore = false);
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
                      controller: _scroll,
                      itemCount: _threads.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        if (i == _threads.length) {
                          if (_autoLoad) {
                            if (_loadingMore) {
                              return const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(child: CircularProgressIndicator()),
                              );
                            }
                            if (_noMore) {
                              return const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(child: Text('没有更多了')),
                              );
                            }
                            return const SizedBox(height: 24);
                          }
                          return _pager();
                        }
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
  bool _isFavorite = false;
  final _favorites = FavoriteService.instance;
  final _detailScroll = ScrollController();

  /// 当前帖子 tid（从 url 解析）
  String get _tid => widget.repo.urls.tidFromHref(widget.url) ?? '';

  @override
  void initState() {
    super.initState();
    _favorites.init().then((_) {
      if (mounted) setState(() => _isFavorite = _favorites.contains(_tid));
    });
    _load();
  }

  @override
  void dispose() {
    _detailScroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.repo.fetchThread(widget.url);
      // 只有真正打开详情成功才记入浏览历史
      await widget.repo.recordHistory(
        tid: _tid,
        title: d.title.isNotEmpty ? d.title : widget.title,
        url: widget.url,
      );
      if (mounted) setState(() => _detail = d);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final tid = _tid;
    if (tid.isEmpty) return;
    final added = await _favorites.toggle(FavoriteItem(
      tid: tid,
      title: _detail?.title.isNotEmpty == true ? _detail!.title : widget.title,
      url: widget.url,
      addedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    if (mounted) {
      setState(() => _isFavorite = added);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(added ? '已加入收藏' : '已取消收藏')));
    }
  }

  Future<void> _showReplyDialog() async {
    final detail = _detail;
    if (detail == null) return;

    final result = await showDialog<_ReplyResult>(
      context: context,
      builder: (ctx) => _ReplyDialog(
        repo: widget.repo,
        fid: detail.fid,
        tid: _tid,
        threadUrl: widget.url,
      ),
    );
    if (result == null || result.message.trim().isEmpty) return;

    if (result.sent) {
      await widget.repo.reply.add(ReplyItem(
        tid: _tid,
        threadTitle: detail.title.isNotEmpty ? detail.title : widget.title,
        content: result.message.trim(),
        repliedAt: DateTime.now().millisecondsSinceEpoch,
        synced: true,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('回复已发布')));
      }
      // 回复成功后立即重新拉取楼层，让新回复当场显示（无需退出重进）。
      await _load();
      _scrollToLastFloor();
    }
  }

  /// 刷新完成后滚到最后一楼——用户自己的回复通常在最底部。
  void _scrollToLastFloor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_detailScroll.hasClients) {
        _detailScroll.animateTo(
          _detailScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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

  Widget _buildDetailView() {
    final detail = _detail!;
    final hasAtt = detail.attachment != null;
    final children = <Widget>[];
    if (hasAtt) {
      children.add(_AttachmentCard(
          attachment: detail.attachment!,
          repo: widget.repo,
          tid: widget.repo.urls.tidFromHref(widget.url) ?? ''));
    }
    for (final f in detail.floors) {
      children.add(_FloorCard(floor: f));
    }
    return ListView.separated(
      controller: _detailScroll,
      padding: const EdgeInsets.all(12),
      itemCount: children.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => children[i],
    );
  }

  /// 右下角悬浮收藏/回复按钮（参考截图悬浮 FAB）。
  Widget _floatingActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton.small(
          heroTag: 'fav',
          // 格子固定为主题色，收藏前后不变化；只有星标颜色随状态变化。
          backgroundColor: Theme.of(context).colorScheme.primary,
          onPressed: _toggleFavorite,
          tooltip: _isFavorite ? '取消收藏' : '收藏',
          child: Icon(Icons.star,
              color: _isFavorite ? Colors.amber : Colors.grey),
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          heroTag: 'reply',
          backgroundColor: Theme.of(context).colorScheme.primary,
          onPressed: _showReplyDialog,
          tooltip: '回复',
          child: const Icon(Icons.edit),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        centerTitle: true,
        // 收藏只保留正文下方的操作栏，标题栏不再放星标
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorWithBrowserFallback(_error!)
              : _detail == null || _detail!.floors.isEmpty
                  ? _errorWithBrowserFallback('帖子内容解析为空，可能是模板结构不同或登录态失效')
                  : _buildDetailView(),
      // 收藏/回复固定右下角，滚动时始终可见（参考图片二）。
      floatingActionButton: (!_loading && _error == null && _detail != null)
          ? _floatingActions()
          : null,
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
            if (floor.quoteText.isNotEmpty) ...[
              _quoteBlock(context, floor.quoteText),
              const SizedBox(height: 10),
            ],
            _buildContent(floor.contentHtml),
          ],
        ),
      ),
    );
  }

  /// 引用标注：仿图片三参考样式，只显示"↳ 引用 某人 发表于 时间"，
  /// 不重复整段被引用正文（用户可往上翻看原楼），彻底消除"重复"观感。
  Widget _quoteBlock(BuildContext context, String quote) {
    final parts = quote.split(RegExp(r'\s*\n\s*'));
    // 引用头形如"某人 发表于 时间"，取"发表于"之前作为引用者
    final head = parts.isNotEmpty ? parts.first : '';
    final who = head.contains('发表于')
        ? head.substring(0, head.indexOf('发表于')).trim()
        : head;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '↳ 引用 ${who.isEmpty ? '上层' : who}',
        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildContent(String html) {
    final doc = html_parser.parseFragment(html);
    final spans = <Widget>[];
    final buf = StringBuffer();

    void flush() {
      final text = buf.toString();
      buf.clear();
      if (text.trim().isNotEmpty) spans.add(_InlineText(text));
    }

    void walk(dom.Node node, {bool bold = false}) {
      if (node is dom.Text) {
        buf.write(node.text);
        return;
      }
      if (node is dom.Element) {
        final local = node.localName;
        if (local == 'br') {
          flush();
          spans.add(const SizedBox(height: 6));
          return;
        }
        if (local == 'img') {
          flush();
          final src = node.attributes['src'] ?? '';
          if (src.isNotEmpty) spans.add(_ContentImage(src: src));
          return;
        }
        final isBold = bold || local == 'b' || local == 'strong';
        for (final child in node.nodes) {
          if (isBold && child is dom.Text) {
            buf.write(child.text);
          } else {
            walk(child, bold: isBold);
          }
        }
        return;
      }
      for (final child in node.nodes) {
        walk(child, bold: bold);
      }
    }

    for (final node in doc.nodes) {
      walk(node);
    }
    flush();
    if (spans.isEmpty) return const SizedBox.shrink();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: spans);
  }
}

/// 正文内联文本（自动识别 URL 为可点击链接，支持加粗由外部包裹）
class _InlineText extends StatelessWidget {
  const _InlineText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return SelectableText(
      text,
      style: const TextStyle(fontSize: 14, height: 1.6),
    );
  }
}

/// 正文内图片（用网络图片，失败显示占位）
class _ContentImage extends StatefulWidget {
  const _ContentImage({required this.src});
  final String src;

  @override
  State<_ContentImage> createState() => _ContentImageState();
}

class _ContentImageState extends State<_ContentImage> {
  final _prefs = SettingsPrefsService.instance;
  bool _revealed = false;

  bool get _isGif => widget.src.toLowerCase().contains('.gif');

  void _openViewer(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(8),
        child: InteractiveViewer(
          child: Image.network(url, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _image(String url) => Image.network(
        url,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : const SizedBox(
                height: 120, child: Center(child: CircularProgressIndicator())),
        errorBuilder: (_, __, ___) => Container(
          height: 80,
          color: Colors.grey.withValues(alpha: 0.1),
          child: const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(widget.src);
    final url = (uri != null && uri.hasScheme)
        ? widget.src
        : 'https://sxsy33.com/${widget.src.replaceFirst(RegExp(r'^\./|^/'), '')}';
    final manual = _prefs.imageLoadMode == 'manual';
    final viewerOnlyGif = _isGif && _prefs.gifMode == 'viewer';

    Widget body;
    if (viewerOnlyGif && !_revealed) {
      // 仅在查看器播放：正文里显示占位，点击进入全屏查看器才加载动图。
      body = GestureDetector(
        onTap: () => _openViewer(url),
        child: Container(
          height: 120,
          color: Colors.grey.withValues(alpha: 0.15),
          child: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.gif, size: 32, color: Colors.grey),
              SizedBox(height: 6),
              Text('动图 · 点击查看', style: TextStyle(color: Colors.grey)),
            ]),
          ),
        ),
      );
    } else if (manual && !_revealed) {
      body = GestureDetector(
        onTap: () => setState(() => _revealed = true),
        child: Container(
          height: 120,
          color: Colors.grey.withValues(alpha: 0.15),
          child: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.image_outlined, size: 32, color: Colors.grey),
              SizedBox(height: 6),
              Text('点击查看图片', style: TextStyle(color: Colors.grey)),
            ]),
          ),
        ),
      );
    } else {
      body = GestureDetector(
        onTap: viewerOnlyGif ? () => _openViewer(url) : null,
        child: _image(url),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ClipRRect(borderRadius: BorderRadius.circular(6), child: body),
    );
  }
}

/// 附件下载卡片
class _AttachmentCard extends StatefulWidget {
  const _AttachmentCard(
      {required this.attachment, required this.repo, this.tid = ''});
  final ThreadAttachment attachment;
  final ForumRepository repo;
  final String tid;

  @override
  State<_AttachmentCard> createState() => _AttachmentCardState();
}

class _AttachmentCardState extends State<_AttachmentCard> {
  bool _downloading = false;
  // 站点直链已判定已购，或本地已购记录命中，则视为已购买。
  late bool _purchased =
      widget.attachment.purchased || widget.repo.isAttachmentPurchased(widget.attachment);

  @override
  void initState() {
    super.initState();
    // 本地已购记录在 APP 启动时异步加载，这里再次刷新以免时序导致漏判。
    widget.repo.purchased.init().then((_) {
      if (!mounted) return;
      final now = widget.repo.isAttachmentPurchased(widget.attachment);
      if (now != _purchased) setState(() => _purchased = now);
    });
  }

  /// 把字节写入用户在设置里配置的下载目录，返回文件路径。
  /// 公共 Download 目录走原生 MediaStore（分区存储下 File 直写会被拒且文件管理器不可见）；
  /// 用户自定义的其它目录走 File 直写兜底。
  Future<String> _saveBytes(List<int> bytes, String name) async {
    final svc = DownloadDirService.instance;
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (svc.isPublicDownload) {
      final path = await DownloadChannel.instance.saveBytes(
        fileName: safe,
        bytes: Uint8List.fromList(bytes),
        subDir: svc.relativeSubDir,
      );
      if (path.isNotEmpty) return path;
    }
    final dir = await svc.resolved();
    final file = File('${dir.path}/$safe');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 5)));
  }

  /// 免费附件：APP 内直接下载到配置的下载目录，不跳浏览器。
  Future<void> _download() async {
    setState(() => _downloading = true);
    try {
      final (bytes, _, name) =
          await widget.repo.downloadAttachment(widget.attachment);
      final path = await _saveBytes(bytes, name);
      _toast('已下载到：$path');
    } catch (e) {
      _toast('下载失败：$e');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  /// 已购付费附件：不再走购买页，直接凭站点直链下载（stale 由 repo 重抓兜底）。
  Future<void> _downloadPurchased() async {
    setState(() => _downloading = true);
    try {
      final (bytes, _, name) = await widget.repo.downloadAttachment(
          widget.attachment, tid: widget.tid);
      final path = await _saveBytes(bytes, name);
      _toast('已下载到：$path');
    } catch (e) {
      _toast('下载失败：$e');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  /// 付费附件：APP 内读取购买信息 → 二次确认 → 提交购买 → 下载。会真实扣费。
  Future<void> _purchase() async {
    setState(() => _downloading = true);
    Map<String, String>? info;
    try {
      info = await widget.repo.fetchAttachPayInfo(widget.attachment,
          tid: widget.tid);
    } catch (e) {
      setState(() => _downloading = false);
      _toast('读取购买信息失败：$e');
      return;
    }
    setState(() => _downloading = false);

    final price = (info['price'] ?? widget.attachment.price).trim();
    final balance = (info['balance'] ?? '').trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('购买并下载附件'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('附件：${widget.attachment.name}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Text('售价：$price　购买后余额：$balance', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          const Text('确认后将扣除账户金钱，购买成功后自动下载到本机。',
              style: TextStyle(fontSize: 12, color: Colors.red)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认购买')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _downloading = true);
    try {
      final (bytes, _, name) = await widget.repo.purchaseAndDownload(
          widget.attachment, info,
          tid: widget.tid);
      if (mounted) setState(() => _purchased = true);
      final path = await _saveBytes(bytes, name);
      _toast('购买成功，已下载到：$path');
    } catch (e) {
      _toast('购买/下载失败：$e');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final att = widget.attachment;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.attach_file, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(att.name,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            '${att.size}${att.downloads.isNotEmpty ? ' · 下载 ${att.downloads} 次' : ''}'
            '${att.paid ? ' · 售价 ${att.price}' : ''}'
            '${att.paid && _purchased ? ' · 已购买' : ''}',
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: att.paid && !_purchased
                ? ElevatedButton.icon(
                    onPressed: _downloading ? null : _purchase,
                    icon: _downloading
                        ? const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.shopping_cart_outlined, size: 18),
                    label: Text(_downloading ? '购买下载中…' : '购买并下载附件（${att.price}）'),
                  )
                : ElevatedButton.icon(
                    onPressed: _downloading ? null
                        : (att.paid ? _downloadPurchased : _download),
                    icon: _downloading
                        ? const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.download, size: 18),
                    label: Text(_downloading
                        ? '下载中…'
                        : (att.paid ? '下载该附件' : '查看/下载附件')),
                  ),
          ),
          if (att.downloads.isNotEmpty && (!att.paid || _purchased))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('下载到：${DownloadDirService.instance.dir}',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ]),
      ),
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

/// 回复对话框的返回结果：message 为输入内容；sent 表示是否成功发布到站点。
class _ReplyResult {
  const _ReplyResult({required this.message, required this.sent});
  final String message;
  final bool sent;
}

/// 回复对话框：加载表单+验证码，草稿回填，发送/取消妥善保存草稿。
class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog({
    required this.repo,
    required this.fid,
    required this.tid,
    required this.threadUrl,
  });
  final ForumRepository repo;
  final String fid;
  final String tid;
  final String threadUrl;

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  final _controller = TextEditingController();
  final _captchaController = TextEditingController();
  ReplyChallenge? _challenge;
  Uint8List? _captchaImage;
  bool _preparing = true;
  bool _sending = false;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 草稿回填：打开对话框时带出上次未发完的内容。
    _controller.text = widget.repo.replyDrafts.get(widget.tid);
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() {
      _preparing = true;
      _error = null;
    });
    try {
      final ch = await widget.repo.reply.prepareReply(
        fid: widget.fid,
        tid: widget.tid,
        threadUrl: widget.threadUrl,
      );
      if (!mounted) return;
      setState(() {
        _challenge = ch;
        _captchaImage =
            ch.captchaBytes == null ? null : Uint8List.fromList(ch.captchaBytes!);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _refreshCaptcha() async {
    final ch = _challenge;
    if (ch == null || _refreshing) return;
    setState(() => _refreshing = true);
    try {
      final bytes = await widget.repo.reply.refreshCaptcha(ch, widget.fid, widget.tid);
      if (!mounted) return;
      setState(() {
        if (bytes != null) _captchaImage = Uint8List.fromList(bytes);
        _captchaController.clear();
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _send() async {
    final ch = _challenge;
    final message = _controller.text.trim();
    if (message.isEmpty || ch == null || _sending) return;
    setState(() => _sending = true);
    final (sent, msg) = await widget.repo.reply.submitToSite(
      challenge: ch,
      message: message,
      captcha: _captchaController.text,
    );
    if (!mounted) return;
    if (sent) {
      await widget.repo.replyDrafts.remove(widget.tid); // 发布成功清除草稿
      Navigator.pop(context, _ReplyResult(message: message, sent: true));
    } else {
      setState(() {
        _sending = false;
        _error = msg; // 如"抱歉，验证码填写错误"
      });
      await widget.repo.replyDrafts.save(widget.tid, _controller.text); // 失败保留草稿
      if (ch.captchaRequired) await _refreshCaptcha();
    }
  }

  void _cancel() {
    // 未发出：保存草稿后返回。
    widget.repo.replyDrafts.save(widget.tid, _controller.text);
    Navigator.pop(context, null);
  }

  @override
  void dispose() {
    _controller.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ch = _challenge;
    return AlertDialog(
      title: const Text('回复帖子'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              maxLines: 5,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '输入回复内容',
                border: OutlineInputBorder(),
              ),
            ),
            if (_preparing)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
            if (!_preparing && ch != null && ch.captchaRequired) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(width: 64, child: Text('验证码', style: TextStyle(fontSize: 13))),
                  Expanded(
                    child: TextField(
                      controller: _captchaController,
                      decoration: const InputDecoration(
                        hintText: '请输入验证码',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _refreshing ? null : _refreshCaptcha,
                    child: Container(
                      width: 100,
                      height: 36,
                      decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400)),
                      child: _refreshing || _captchaImage == null
                          ? const Icon(Icons.refresh, color: Colors.grey)
                          : Image.memory(_captchaImage!, fit: BoxFit.cover),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('看不清可点击图片刷新，不区分大小写',
                  style: TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _cancel, child: const Text('取消')),
        ElevatedButton(
          onPressed: _preparing || _sending ? null : _send,
          child: Text(_sending ? '发送中…' : '发送'),
        ),
      ],
    );
  }
}
