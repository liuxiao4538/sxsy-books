// 登录 challenge 流程（复用 south-plus-pro 的 challenge→submit 模式）。
import 'dart:math';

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

  static const _loginPath = 'member.php?mod=logging&action=login&mobile=2';

  /// 拉取登录页（移动端），解析动态 loginhash / formhash / 验证码 / 安全提问。
  Future<LoginChallenge> fetchChallenge() async {
    final html = await client.get(_loginPath);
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

    // 验证码：Discuz 移动端用 JS updateseccode('idhash', tpl, 'modid') 动态注入，
    // 而非直接的 <img src=...>。需从脚本里提取 idhash 与 modid。
    String? idhash;
    String? modid;
    for (final s in doc.querySelectorAll('script')) {
      final text = s.text ?? '';
      final m = RegExp(r"updateseccode\('([^']+)'").firstMatch(text);
      if (m != null) {
        idhash = m.group(1);
        final mm = RegExp(
                r"updateseccode\('[^']+'\s*,\s*'[^']*'\s*,\s*'([^']+)'")
            .firstMatch(text);
        modid = mm?.group(1);
        break;
      }
    }
    modid ??= 'member::logging'; // Discuz 登录模块的默认 modid

    // 兼容直接 img 的模板（少数站点/PC 模板）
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

    // 验证码字节：两步法
    //   ① GET misc.php?mod=seccode&action=update&mobile=2&idhash=X&<rand>&modid=Y → JS
    //   ② 从 JS 里抠出 src="misc.php?mod=seccode&mobile=2&update=N&idhash=X" → PNG
    List<int>? captchaBytes;
    if (idhash != null && idhash.isNotEmpty) {
      captchaBytes = await _loadCaptcha(idhash, modid!);
    } else if (captchaSrc != null) {
      final referer = client.uri(_loginPath).toString();
      try {
        captchaBytes = await client.getBytes(urls.relativePath(captchaSrc),
            referer: referer);
      } catch (_) {
        captchaBytes = null;
      }
    }

    final required = (idhash != null && idhash.isNotEmpty) || captchaSrc != null;
    return LoginChallenge(
      fields: fields,
      captchaBytes: captchaBytes,
      loginPath: urls.relativePath(action),
      captchaRequired: required,
      questions: questions,
      captchaHash: idhash,
      captchaModid: required ? modid : null,
    );
  }

  /// 只刷新验证码图片（不动用户名/密码/安全提问）。
  Future<List<int>?> refreshCaptcha(LoginChallenge challenge) async {
    final idhash = challenge.captchaHash;
    if (idhash == null || idhash.isEmpty) return null;
    return _loadCaptcha(idhash, challenge.captchaModid ?? 'member::logging');
  }

  /// 两步加载验证码图片字节。
  Future<List<int>?> _loadCaptcha(String idhash, String modid) async {
    final referer = client.uri(_loginPath).toString();
    try {
      // ① action=update 返回一段 JS（必须用移动端 mobile=2 + modid）
      final rand = Random().nextDouble().toString().substring(2);
      final updatePath = 'misc.php?mod=seccode&action=update&mobile=2'
          '&idhash=$idhash&$rand&modid=$modid';
      final js = await client.get(updatePath, referer: referer);

      // ② 抠出图片 src
      final m = RegExp(
              r'''src=["'](misc\.php\?mod=seccode[^"']+)["']''')
          .firstMatch(js);
      if (m == null) return null;
      final imgPath = m.group(1)!.replaceAll('&amp;', '&');
      return await client.getBytes(imgPath, referer: referer);
    } catch (_) {
      return null;
    }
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
      // Discuz 提交验证码时必须同时带上 seccodehash（idhash）
      if (challenge.captchaHash != null)
        'seccodehash': challenge.captchaHash!,
      if (questionId != null && questionId.isNotEmpty) 'questionid': questionId,
      if (answer != null && answer.isNotEmpty) 'answer': answer.trim(),
      'cookietime': '2592000',
    };

    final response = await client.post(
      challenge.loginPath,
      fields,
      referer: client.uri(_loginPath).toString(),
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
