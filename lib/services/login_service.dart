// 登录 challenge 流程（复用 south-plus-pro 的 challenge→submit 模式）。
import 'package:html/parser.dart' as html_parser;

import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'parsers/forum_form_parser.dart';

class LoginService {
  LoginService(this.client, this.urls);
  final ForumClient client;
  final ForumUrlResolver urls;
  final ForumFormParser _form = const ForumFormParser();

  /// 拉取登录页，解析动态 loginhash / formhash / 验证码 / 安全提问。
  Future<LoginChallenge> fetchChallenge() async {
    final html = await client.get(
        'member.php?mod=logging&action=login');
    final doc = html_parser.parse(html);

    final form = doc.querySelector('form#loginform') ??
        doc.querySelector('form[name="login"]') ??
        doc.querySelector('form[action*="logging"]');
    if (form == null) {
      throw const ForumRequestException(
          ForumRequestKind.unknown, '无法解析登录表单，站点结构可能已变化');
    }

    final action = form.attributes['action'] ?? '';
    final fields = _form.defaults(form);

    // 验证码：Discuz 用 JS updateseccode('idhash',...) 动态注入，
    // 而非直接的 <img src=...>。需从脚本里提取 idhash。
    String? idhash;
    final scripts = doc.querySelectorAll('script');
    for (final s in scripts) {
      final m = RegExp(r"updateseccode\('([^']+)'").firstMatch(s.text ?? '');
      if (m != null) {
        idhash = m.group(1);
        break;
      }
    }
    // 兼容直接 img 的模板
    final img = doc.querySelector('img[src*="seccode"]');
    final captchaSrc = img?.attributes['src'];

    // 安全提问选项
    final questions = <SecurityQuestion>[];
    final select = form.querySelector('select[name="questionid"]');
    if (select != null) {
      for (final opt in select.querySelectorAll('option')) {
        final id = opt.attributes['value'] ?? '';
        if (id.isEmpty || id == '0') continue;
        questions.add(SecurityQuestion(id: id, title: opt.text.trim()));
      }
    }

    // 验证码字节：优先用 idhash 构造 URL（必须带 Referer，否则 Access Denied）
    List<int>? captchaBytes;
    String? captchaPath;
    if (idhash != null && idhash.isNotEmpty) {
      captchaPath = 'misc.php?mod=seccode&update=1&idhash=$idhash';
    } else if (captchaSrc != null) {
      captchaPath = urls.relativePath(captchaSrc);
    }
    if (captchaPath != null) {
      final referer = client.uri('member.php?mod=logging&action=login').toString();
      try {
        captchaBytes = await client.getBytes(captchaPath, referer: referer);
      } catch (_) {
        captchaBytes = null;
      }
    }

    return LoginChallenge(
      fields: fields,
      captchaBytes: captchaBytes,
      loginPath: urls.relativePath(action),
      captchaRequired: captchaPath != null,
      questions: questions,
    );
  }

  /// 提交登录。
  Future<LoginResult> submit({
    required LoginChallenge challenge,
    required String username,
    required String password,
    required String captcha,
    String? questionId,
    String? answer,
  }) async {
    if (username.trim().isEmpty) {
      return const LoginResult(success: false, message: '用户名不能为空');
    }
    if (password.isEmpty) {
      return const LoginResult(success: false, message: '密码不能为空');
    }

    final fields = <String, String>{
      ...challenge.fields,
      'loginfield': 'username',
      'username': username.trim(),
      'password': password,
      'loginsubmit': 'true',
      if (challenge.captchaRequired) 'seccodeverify': captcha.trim(),
      if (questionId != null && questionId.isNotEmpty) 'questionid': questionId,
      if (answer != null && answer.isNotEmpty) 'answer': answer.trim(),
      'cookietime': '2592000',
    };

    final response = await client.post(
      challenge.loginPath,
      fields,
      referer: client.uri('member.php?mod=logging&action=login').toString(),
    );

    final loggedIn = client.isLoggedIn;
    if (loggedIn || response.contains('登录成功') || response.contains('欢迎您回来')) {
      return const LoginResult(success: true, message: '登录成功');
    }
    final message = _extractMessage(response);
    return LoginResult(success: false, message: message);
  }

  String _extractMessage(String html) {
    final doc = html_parser.parse(html);
    final alert = doc.querySelector('.alert_error, .f_c.alertw, #loginmsg');
    if (alert != null) {
      final t = alert.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.isNotEmpty) return t;
    }
    return '登录失败，请检查用户名、密码或验证码';
  }
}
