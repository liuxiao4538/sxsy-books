// 消息中心：底部 tab 之一，含「积分记录 / 消息 / 提醒」三个子页。
// 数据来源均为网站用户中心真实页面，按 sxsy33.com 登录态 DOM 解析。
import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';

class MessageTab extends StatelessWidget {
  const MessageTab({super.key, required this.repo, required this.guest});
  final ForumRepository repo;
  final bool guest;

  @override
  Widget build(BuildContext context) {
    if (guest) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.mail_outline, size: 56, color: Colors.grey),
            SizedBox(height: 16),
            Text('登录后查看消息',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('积分记录、站内私信、系统提醒需登录账号后查看',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 13)),
          ]),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: TabBar(
          labelColor: Theme.of(context).colorScheme.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: Theme.of(context).colorScheme.primary,
          tabs: const [
            Tab(text: '积分记录'),
            Tab(text: '消息'),
            Tab(text: '提醒'),
          ],
        ),
        body: TabBarView(children: [
          _CreditLogPage(repo: repo),
          _PmPage(repo: repo),
          _NoticePage(repo: repo),
        ]),
      ),
    );
  }
}

/// 通用加载/错误/空态骨架
abstract class _BaseListState<T extends StatefulWidget> extends State<T> {
  bool loading = true;
  String? error;
  List<Widget> rows = const [];

  Future<List<Widget>> loadRows();

  Future<void> reload() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await loadRows();
      if (mounted) setState(() => rows = r);
    } catch (e) {
      if (mounted) setState(() => error = e is String ? e : e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    reload();
  }

  Widget buildBody() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 40, color: Colors.red[300]),
            const SizedBox(height: 12),
            Text(error!, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red, fontSize: 13)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: reload, child: const Text('重试')),
          ]),
        ),
      );
    }
    if (rows.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Center(child: Text('暂无记录', style: TextStyle(color: Colors.grey))),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => rows[i],
      ),
    );
  }
}

class _CreditLogPage extends StatefulWidget {
  const _CreditLogPage({required this.repo});
  final ForumRepository repo;
  @override
  State<_CreditLogPage> createState() => _CreditLogPageState();
}

class _CreditLogPageState extends _BaseListState<_CreditLogPage> {
  @override
  Future<List<Widget>> loadRows() async {
    final items = await widget.repo.fetchCreditLog();
    return items.map((e) => _creditCard(e)).toList();
  }

  Widget _creditCard(CreditLogItem e) {
    final isGain = e.change.contains('+');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(isGain ? Icons.arrow_upward : Icons.arrow_downward,
                size: 16, color: isGain ? Colors.green : Colors.red),
            const SizedBox(width: 6),
            Text(e.action.isEmpty ? '积分变动' : e.action,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(e.change,
                style: TextStyle(
                    color: isGain ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold)),
          ]),
          if (e.detail.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(e.detail, style: const TextStyle(fontSize: 13, height: 1.5)),
          ],
          if (e.time.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(e.time, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => buildBody();
}

class _PmPage extends StatefulWidget {
  const _PmPage({required this.repo});
  final ForumRepository repo;
  @override
  State<_PmPage> createState() => _PmPageState();
}

class _PmPageState extends _BaseListState<_PmPage> {
  @override
  Future<List<Widget>> loadRows() async {
    final items = await widget.repo.fetchPmList();
    return items.map((e) => _pmTile(e)).toList();
  }

  Widget _pmTile(PmItem e) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
            child: Text(e.who.isNotEmpty ? e.who.substring(0, 1) : '?')),
        title: Text(e.who.isEmpty ? '私信' : e.who),
        subtitle: Text(e.summary.isEmpty ? '点击查看对话' : e.summary,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: e.time.isEmpty
            ? const Icon(Icons.chevron_right, size: 18)
            : Text(e.time, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => buildBody();
}

class _NoticePage extends StatefulWidget {
  const _NoticePage({required this.repo});
  final ForumRepository repo;
  @override
  State<_NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends _BaseListState<_NoticePage> {
  @override
  Future<List<Widget>> loadRows() async {
    final items = await widget.repo.fetchNoticeList();
    return items.map((e) => _noticeCard(e)).toList();
  }

  Widget _noticeCard(NoticeItem e) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.notifications_none, size: 16, color: Colors.amber),
            const SizedBox(width: 6),
            Text(e.type.isEmpty ? '系统提醒' : e.type,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const Spacer(),
            if (e.time.isNotEmpty)
              Text(e.time, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ]),
          const SizedBox(height: 8),
          Text(e.body, style: const TextStyle(fontSize: 13, height: 1.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => buildBody();
}
