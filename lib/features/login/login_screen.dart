import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';
import '../../services/theme_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.repo, required this.onLoggedIn});
  final ForumRepository repo;
  final VoidCallback onLoggedIn;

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
  String? _error;
  bool _loading = true;
  bool _submitting = false;
  bool _obscure = true;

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
      setState(() {
        _challenge = c;
        _selectedQuestion = c.questions.isEmpty ? null : c.questions.first;
      });
    } catch (e) {
      setState(() => _error = '加载登录页失败：$e');
    } finally {
      setState(() => _loading = false);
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
        questionId: _selectedQuestion?.id,
        answer: _answer.text,
      );
      if (result.success && mounted) {
        widget.onLoggedIn();
      } else {
        setState(() => _error = result.message);
        _captcha.clear();
        await _load(); // 失败后刷新验证码
      }
    } catch (e) {
      setState(() => _error = '登录请求失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
            crossAxisAlignment: CrossAxisAlignment.start,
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
                onTap: _load,
                child: Container(
                  width: 110,
                  height: 56,
                  decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.12),
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(6)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: c.captchaBytes == null
                        ? const Center(
                            child: Icon(Icons.refresh, size: 30, color: Colors.grey))
                        : Image.memory(
                            Uint8List.fromList(c.captchaBytes!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                                child: Icon(Icons.refresh, size: 30)),
                          ),
                  ),
                ),
              ),
            ],
          ),
        if (c.questions.isNotEmpty) ...[
          const SizedBox(height: 14),
          DropdownButtonFormField<SecurityQuestion>(
            initialValue: _selectedQuestion,
            decoration: const InputDecoration(
                labelText: '安全提问', border: OutlineInputBorder()),
            items: c.questions
                .map((q) => DropdownMenuItem(value: q, child: Text(q.title)))
                .toList(),
            onChanged: (v) => setState(() => _selectedQuestion = v),
          ),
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
        const SizedBox(height: 12),
        TextButton(onPressed: _load, child: const Text('换一张验证码')),
      ],
    );
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _captcha.dispose();
    _answer.dispose();
    super.dispose();
  }
}
