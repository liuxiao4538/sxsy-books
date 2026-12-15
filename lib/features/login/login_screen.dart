import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/theme_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.repo,
    required this.onLoggedIn,
    required this.onGuest,
  });
  final ForumRepository repo;
  final VoidCallback onLoggedIn;
  final VoidCallback onGuest;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _captcha = TextEditingController();
  final _answer = TextEditingController();
  LoginChallenge? _challenge;
  SecurityQuestion? _selectedQuestion;
  // 安全提问第一项固定为"未设置"，对应 Discuz questionid=0，此时不显示答案输入框。
  List<SecurityQuestion> _questionOptions = const [];
  Uint8List? _captchaImage;
  String? _error;
  bool _loading = true;
  bool _submitting = false;
  bool _obscure = true;
  bool _captchaRefreshing = false;
  bool _cookieSubmitting = false;
  final _cookie = TextEditingController();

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
      final c = await widget.repo.login.fetchChallenge();
      const unset = SecurityQuestion(id: '0', title: '未设置安全问题答案可直接登录');
      final options = <SecurityQuestion>[unset, ...c.questions];
      setState(() {
        _challenge = c;
        _questionOptions = options;
        _selectedQuestion = unset;
        _answer.clear();
        _captchaImage =
            c.captchaBytes == null ? null : Uint8List.fromList(c.captchaBytes!);
      });
    } catch (e) {
      setState(() => _error = '加载登录页失败：$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  /// 只刷新验证码图片，不清空用户名/密码/安全提问，也不重载整页。
  Future<void> _refreshCaptcha() async {
    final challenge = _challenge;
    if (challenge == null || !challenge.captchaRequired) return;
    setState(() => _captchaRefreshing = true);
    try {
      final bytes = await widget.repo.login.refreshCaptcha(challenge);
      if (mounted) {
        setState(() {
          _captchaImage = bytes == null ? null : Uint8List.fromList(bytes);
          _captcha.clear();
        });
      }
    } catch (_) {
      // 刷新失败保留旧图，用户可再次点击重试
    } finally {
      if (mounted) setState(() => _captchaRefreshing = false);
    }
  }

  Future<void> _submit() async {
    final challenge = _challenge;
    if (challenge == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.repo.login.submit(
        challenge: challenge,
        username: _user.text,
        password: _pass.text,
        captcha: _captcha.text,
        questionId: _selectedQuestion?.id ?? '0',
        answer: _selectedQuestion?.id == '0' ? '' : _answer.text,
      );
      if (result.success && mounted) {
        widget.onLoggedIn();
      } else {
        setState(() => _error = result.message);
        _captcha.clear();
        await _refreshCaptcha(); // 失败后只换验证码，保留用户输入
      }
    } catch (e) {
      setState(() => _error = '登录请求失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// 粘贴浏览器 Cookie 请求头登录：导入会话后抓个人中心验证，成功即进入。
  Future<void> _loginWithCookie() async {
    final raw = _cookie.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = '请先粘贴 Cookie 内容');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _cookieSubmitting = true;
      _error = null;
    });
    try {
      final username = await widget.repo.loginWithCookie(raw);
      if (mounted) {
        Navigator.of(context).pop(); // 关闭对话框
        widget.onLoggedIn();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cookie 验证成功：$username')));
      }
    } on ForumRequestException catch (e) {
      if (mounted) {
        setState(() => _error = 'Cookie 验证失败：${e.message}');
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Cookie 验证失败：$e');
    } finally {
      if (mounted) setState(() => _cookieSubmitting = false);
    }
  }

  void _showCookieDialog() {
    setState(() => _error = null);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('使用 Cookie 登录'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              '在电脑浏览器登录网站后，按 F12 → 网络/Network → 刷新页面 → '
              '任选一个请求 → 请求标头里找到 Cookie，复制整段粘贴到下方。',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cookie,
              maxLines: 4,
              minLines: 2,
              decoration: const InputDecoration(
                labelText: 'Cookie 请求头',
                hintText: 'key1=value1; key2=value2; ...',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
            ],
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: _cookieSubmitting ? null : _loginWithCookie,
            child: _cookieSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('验证并登录'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('尚香书苑 · 登录'),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeService.instance.mode,
            builder: (_, mode, __) => IconButton(
              icon: Icon(mode == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode),
              tooltip: '切换夜间模式',
              onPressed: () => ThemeService.instance.toggle(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              const Icon(Icons.local_library, size: 64, color: Colors.teal),
              const SizedBox(height: 12),
              const Text('尚香书苑',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(widget.repo.site.host,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 28),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null && _challenge == null)
                _errorView()
              else
                _form(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView() => Column(
        children: [
          Icon(Icons.error_outline, size: 40, color: Colors.red[300]),
          const SizedBox(height: 12),
          Text(_error ?? '', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _load, child: const Text('重试')),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: widget.onGuest,
            icon: const Icon(Icons.person_off_outlined),
            label: const Text('游客免登录进入'),
          ),
        ],
      );

  Widget _form() {
    final c = _challenge!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[200]!)),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        TextField(
          controller: _user,
          decoration: const InputDecoration(
              labelText: '用户名', prefixIcon: Icon(Icons.person), border: OutlineInputBorder()),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _pass,
          obscureText: _obscure,
          decoration: InputDecoration(
            labelText: '密码',
            prefixIcon: const Icon(Icons.lock),
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (c.captchaRequired)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: _captcha,
                  decoration: const InputDecoration(
                      labelText: '验证码', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _captchaRefreshing ? null : _refreshCaptcha,
                child: Container(
                  width: 118,
                  height: 56,
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(6)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: _captchaRefreshing
                        ? const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                        : _captchaImage == null
                            ? const Center(
                                child: Icon(Icons.refresh, size: 28, color: Colors.grey))
                            : Image.memory(
                                _captchaImage!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(Icons.refresh, size: 28)),
                              ),
                  ),
                ),
              ),
            ],
          ),
        if (c.captchaRequired)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('提示：不区分大小写，看不清可点击图片刷新。',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ),
        const SizedBox(height: 14),
        DropdownButtonFormField<SecurityQuestion>(
          initialValue: _selectedQuestion,
          decoration: const InputDecoration(
              labelText: '安全提问', border: OutlineInputBorder()),
          items: _questionOptions
              .map((q) => DropdownMenuItem(value: q, child: Text(q.title)))
              .toList(),
          onChanged: (v) => setState(() => _selectedQuestion = v),
        ),
        // 只有真正设置了安全提问时才显示答案输入框
        if (_selectedQuestion != null && _selectedQuestion!.id != '0') ...[
          const SizedBox(height: 14),
          TextField(
            controller: _answer,
            decoration: const InputDecoration(
                labelText: '安全问题答案', border: OutlineInputBorder()),
          ),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14)),
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('登 录', style: TextStyle(fontSize: 16)),
        ),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _showCookieDialog,
          icon: const Icon(Icons.cookie_outlined),
          label: const Text('使用 Cookie 登录'),
          style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: widget.onGuest,
          icon: const Icon(Icons.person_off_outlined),
          label: const Text('游客免登录进入'),
          style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12)),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('游客模式可浏览界面，查看内容需登录账号',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey)),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _captcha.dispose();
    _answer.dispose();
    _cookie.dispose();
    super.dispose();
  }
}
