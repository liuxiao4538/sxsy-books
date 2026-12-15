// 完整签到页：对应站点 plugin.php?id=sx_signin:index。
// 真实验证码 / 签到日历 / 今日是否签到 / 连续与累计 / 补签 / 排行榜。
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  SignInInfo? _info;
  Uint8List? _captcha;
  final _seccode = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  bool _captchaLoading = false;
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
      final info = await widget.repo.fetchSignInInfo();
      Uint8List? bytes;
      if (!info.isSignedToday && info.captchaRequired) {
        bytes = Uint8List.fromList(await widget.repo.fetchSignInCaptcha(info));
      }
      if (mounted) {
        setState(() {
          _info = info;
          _captcha = bytes;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '签到信息加载失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshCaptcha() async {
    final info = _info;
    if (info == null || _captchaLoading) return;
    setState(() => _captchaLoading = true);
    try {
      final bytes = await widget.repo.fetchSignInCaptcha(info);
      if (mounted) {
        setState(() {
          _captcha = Uint8List.fromList(bytes);
          _seccode.clear();
        });
      }
    } catch (_) {
      // 保留旧图，用户可再次点击重试
    } finally {
      if (mounted) setState(() => _captchaLoading = false);
    }
  }

  Future<void> _submit() async {
    final info = _info;
    if (info == null || _submitting) return;
    if (info.captchaRequired && _seccode.text.trim().isEmpty) {
      setState(() => _error = '请输入验证码');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.repo.submitSignIn(info, _seccode.text);
      if (!mounted) return;
      if (result.success) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
        // 站点成功响应里已带 streak/total，直接合并避免二次请求
        setState(() {
          _info = info.copyWith(
            signed: true,
            streak: result.streak ?? info.streak,
            total: result.total ?? info.total,
            statusText: '今日已签到',
            creditMsg: result.credit != null
                ? '本次奖励：${result.credit} ${info.creditTitle}'
                : info.creditMsg,
          );
          _captcha = null;
        });
      } else {
        setState(() => _error = result.message);
        _seccode.clear();
        await _refreshCaptcha();
      }
    } catch (e) {
      setState(() => _error = '签到请求失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _makeup(SignInDay day) async {
    final info = _info;
    if (info == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('补签确认'),
        content: Text('补签 ${day.ymd} 将消耗 ${info.makeupCost} ${info.creditTitle}，'
            '本月已补签 ${info.makeupUsed}/${info.makeupLimit} 次，确定继续吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('确定')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _submitting = true);
    try {
      final result = await widget.repo.makeupSignIn(info, day.ymd);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
      }
      if (result.success) await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '补签失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('每日签到'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '重新加载',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _info == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _load, child: const Text('重试')),
                    ]),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      _statusCard(_info!),
                      const SizedBox(height: 12),
                      if (!_info!.isSignedToday) _captchaCard(_info!),
                      if (!_info!.isSignedToday) const SizedBox(height: 12),
                      _calendarCard(_info!),
                      const SizedBox(height: 12),
                      _rankCard(_info!),
                      const SizedBox(height: 12),
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('签到规则',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold, fontSize: 15)),
                              SizedBox(height: 8),
                              Text('随机奖励 1~2 金钱；签到需要输入图形验证码；'
                                  '当日最早签到的前 3 名可获得排名奖励。',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                      height: 1.6)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _statusCard(SignInInfo info) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(info.isSignedToday ? '今日已签到' : '今日未签到',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: info.isSignedToday ? Colors.green : Colors.orange)),
          if (info.creditMsg.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(info.creditMsg,
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
          ],
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _stat('${info.streak}', '连续签到'),
            _stat('${info.total}', '累计签到'),
            _stat(info.todayCount, '今日签到人数'),
          ]),
        ]),
      ),
    );
  }

  Widget _stat(String value, String label) => Column(children: [
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ]);

  Widget _captchaCard(SignInInfo info) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _seccode,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: '验证码',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _captchaLoading ? null : _refreshCaptcha,
              child: Container(
                width: 116,
                height: 52,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: _captchaLoading
                      ? const Center(
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                      : _captcha == null
                          ? const Center(
                              child:
                                  Icon(Icons.refresh, color: Colors.grey))
                          : Image.memory(_captcha!, fit: BoxFit.contain),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('看不清可点击图片刷新',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13)),
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('立即签到'),
          ),
        ]),
      ),
    );
  }

  Widget _calendarCard(SignInInfo info) {
    Color colorOf(String status) {
      switch (status) {
        case 'signed':
          return Colors.green;
        case 'makeup':
          return Colors.blue;
        case 'today':
          return Colors.orange;
        case 'missed':
          return Colors.redAccent;
        default:
          return Colors.grey;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('签到日历',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _legend(Colors.green, '已签到'),
              _legend(Colors.blue, '补签'),
              _legend(Colors.redAccent, '漏签'),
              _legend(Colors.grey, '未到'),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: info.days.map((d) {
              final canMakeup = d.status == 'missed' && d.canMakeup;
              return GestureDetector(
                onTap: canMakeup && info.makeup ? () => _makeup(d) : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: colorOf(d.status).withValues(alpha: 0.14),
                    border: Border.all(color: colorOf(d.status)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text('${d.day}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: d.status == 'today'
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: colorOf(d.status))),
                  ),
                ),
              );
            }).toList(),
          ),
        ]),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, color: color),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      );

  Widget _rankCard(SignInInfo info) {
    return DefaultTabController(
      length: 2,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const TabBar(
              tabs: [Tab(text: '连续榜'), Tab(text: '累计榜')],
            ),
            SizedBox(
              height: 260,
              child: TabBarView(children: [
                _rankList(info.streakRanks),
                _rankList(info.totalRanks),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _rankList(List<SignInRank> ranks) {
    if (ranks.isEmpty) return const Center(child: Text('暂无数据'));
    return ListView.separated(
      itemCount: ranks.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => ListTile(
        dense: true,
        leading: SizedBox(
            width: 24,
            child: Text('${i + 1}',
                style: const TextStyle(fontWeight: FontWeight.bold))),
        title: Text(ranks[i].name),
        trailing: Text(ranks[i].value,
            style: const TextStyle(color: Colors.green, fontSize: 13)),
      ),
    );
  }

  @override
  void dispose() {
    _seccode.dispose();
    super.dispose();
  }
}
