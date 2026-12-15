// 发帖页：各分区版块共用。 prepares 真实 newthread 表单，支持主题分类、
// 小说区模板字段、标签、验证码，并展示站点发帖规则提示。
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/forum_models.dart';
import '../../services/forum_repository.dart';

class PostScreen extends StatefulWidget {
  const PostScreen({
    super.key,
    required this.repo,
    required this.fid,
    required this.forumName,
  });
  final ForumRepository repo;
  final String fid;
  final String forumName;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _authorCtrl = TextEditingController();
  final _chaptersCtrl = TextEditingController();
  final _remarkCtrl = TextEditingController();
  final _captchaCtrl = TextEditingController();

  PostChallenge? _challenge;
  String? _typeId;
  String? _status;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  Uint8List? _captchaImage;

  NovelPostConfig? get _novel => _challenge?.novel;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ch = await widget.repo.post.preparePost(widget.fid);
      if (!mounted) return;
      setState(() {
        _challenge = ch;
        _captchaImage = ch.captchaBytes == null
            ? null
            : Uint8List.fromList(ch.captchaBytes!);
        final opts = ch.typeOptions;
        _typeId = opts.isNotEmpty ? opts.first.value : null;
        final cfg = ch.novel;
        _status = (cfg != null && cfg.statusOptions.isNotEmpty)
            ? cfg.statusOptions.first.value
            : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshCaptcha() async {
    final ch = _challenge;
    if (ch == null || !ch.captchaRequired) return;
    setState(() => _captchaImage = null);
    try {
      final bytes = await widget.repo.post.refreshCaptcha(ch, widget.fid);
      if (mounted && bytes != null) {
        setState(() => _captchaImage = Uint8List.fromList(bytes));
      }
      _captchaCtrl.clear();
    } catch (_) {}
  }

  /// 小说区：标题由书名/作者/章节/状态/备注实时拼装（复刻站点 JS）。
  String get _effectiveSubject {
    final cfg = _novel;
    if (cfg == null || !cfg.enabled) return _subjectCtrl.text.trim();
    return widget.repo.post.buildNovelTitle(
      name: _nameCtrl.text,
      author: _authorCtrl.text,
      chapters: _chaptersCtrl.text,
      status: _status ?? '',
      remark: _remarkCtrl.text,
    );
  }

  Future<void> _submit() async {
    final ch = _challenge;
    if (ch == null) return;
    final subject = _effectiveSubject;
    if (subject.isEmpty) {
      _toast('请填写标题');
      return;
    }
    if (_messageCtrl.text.trim().isEmpty) {
      _toast('请填写正文内容');
      return;
    }
    final cfg = _novel;
    if (cfg != null) {
      if (cfg.requireName && _nameCtrl.text.trim().isEmpty) {
        _toast('请填写小说名称');
        return;
      }
      if (cfg.requireAuthor && _authorCtrl.text.trim().isEmpty) {
        _toast('请填写作者');
        return;
      }
      if (cfg.requireChapters && _chaptersCtrl.text.trim().isEmpty) {
        _toast('请填写章节范围');
        return;
      }
      if (cfg.requireStatus && (_status ?? '').isEmpty) {
        _toast('请选择完结状态');
        return;
      }
      final tagCount = _tagsCtrl.text
          .split(RegExp(r'[\s,，、]+'))
          .where((e) => e.trim().isNotEmpty)
          .length;
      if (cfg.forceTags && tagCount < cfg.minTags) {
        _toast('本版发帖至少填写 ${cfg.minTags} 个标签');
        return;
      }
    }
    if (cfg != null && cfg.forceAttachment) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('本版要求上传附件'),
          content: const Text(
              '站点规则要求本版发帖必须上传附件，APP 暂不支持附件上传。'
              '不带附件直接发布可能被版主删除。仍要继续吗？'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('返回')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('仍然发布')),
          ],
        ),
      );
      if (proceed != true) return;
    }
    if (ch.captchaRequired && _captchaCtrl.text.trim().isEmpty) {
      _toast('请填写验证码');
      return;
    }

    setState(() => _submitting = true);
    final novelFields = <String, String>{
      if (cfg != null && cfg.enabled) ...{
        'novel_name': _nameCtrl.text.trim(),
        'novel_author': _authorCtrl.text.trim(),
        'novel_chapters': _chaptersCtrl.text.trim(),
        'novel_status': _status ?? '',
        'novel_remark': _remarkCtrl.text.trim(),
      },
    };
    final (ok, msg) = await widget.repo.post.submitToSite(
      challenge: ch,
      subject: subject,
      message: _messageCtrl.text,
      typeId: _typeId ?? '0',
      tags: _tagsCtrl.text,
      captcha: _captchaCtrl.text,
      novelFields: novelFields,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    _toast(msg);
    if (ok) Navigator.pop(context, true);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    _tagsCtrl.dispose();
    _nameCtrl.dispose();
    _authorCtrl.dispose();
    _chaptersCtrl.dispose();
    _remarkCtrl.dispose();
    _captchaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('发帖 · ${widget.forumName}'),
        actions: [
          if (!_loading && _challenge != null)
            TextButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              label: const Text('发布'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.block_outlined, size: 48, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                          onPressed: _prepare, child: const Text('重试')),
                    ]),
                  ),
                )
              : _buildForm(),
    );
  }

  Widget _buildForm() {
    final ch = _challenge!;
    final cfg = _novel;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          color: Color(0xFFFFF7E6),
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              '发帖须知：禁止出售主题、禁止发布无意义合集；发帖前请先检索有无相同内容，按版块模板发帖，否则不通过，多次违规将封号。',
              style: TextStyle(fontSize: 12, color: Color(0xFF8A6D3B)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (cfg != null && cfg.enabled) ...[
          _field('小说名称', _nameCtrl, required: cfg.requireName),
          _field('作者', _authorCtrl, required: cfg.requireAuthor),
          _field('章节范围', _chaptersCtrl,
              required: cfg.requireChapters, hint: '例如：1-200'),
          _dropdown('完结状态', _status, cfg.statusOptions,
              onChanged: (v) => setState(() => _status = v),
              required: cfg.requireStatus),
          _field('备注', _remarkCtrl, hint: '可留空'),
          if (cfg.forceAttachment)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('本版要求上传附件，APP 暂不支持，请到网页端发帖。',
                  style: TextStyle(fontSize: 12, color: Colors.redAccent)),
            ),
          _preview(_effectiveSubject),
        ] else
          _field('标题', _subjectCtrl, required: true),
        const SizedBox(height: 4),
        if (ch.typeOptions.isNotEmpty)
          _dropdown('主题分类', _typeId, ch.typeOptions,
              onChanged: (v) => setState(() => _typeId = v)),
        const SizedBox(height: 8),
        TextField(
          controller: _messageCtrl,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: '正文内容',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        _field('标签', _tagsCtrl,
            hint: cfg != null && cfg.minTags > 0
                ? '用逗号或空格分隔，至少 ${cfg.minTags} 个'
                : '用逗号或空格分隔，可选'),
        if (ch.captchaRequired) ...[
          const SizedBox(height: 12),
          Row(children: [
            SizedBox(
              width: 120,
              child: TextField(
                controller: _captchaCtrl,
                decoration: const InputDecoration(
                    labelText: '验证码', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _refreshCaptcha,
              child: _captchaImage == null
                  ? const SizedBox(
                      width: 100,
                      height: 44,
                      child: Center(child: Icon(Icons.refresh)),
                    )
                  : Image.memory(_captchaImage!,
                      width: 100, height: 44, fit: BoxFit.contain),
            ),
          ]),
        ],
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _field(String label, TextEditingController ctrl,
      {bool required = false, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<PostTypeOption> options, {
    required ValueChanged<String?> onChanged,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          border: const OutlineInputBorder(),
        ),
        items: options
            .map((o) => DropdownMenuItem(value: o.value, child: Text(o.label)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _preview(String subject) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text('标题预览：$subject',
          style: const TextStyle(fontSize: 12, color: Colors.grey)),
    );
  }
}
