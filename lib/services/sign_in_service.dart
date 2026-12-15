// 签到插件服务：真实站点 plugin.php?id=sx_signin:index 的解析 / 验证码 / 提交 / 补签。
// 逆向依据：站点 signin.js —— POST plugin.php?id=sx_signin:ajax
//   op=signin&formhash=X&seccode=Y → {code,msg,data:{credit,streak,total,today_count}}
import 'dart:convert';

import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'parsers/forum_parsers.dart';

class SignInService {
  SignInService(this.client, this.urls) : _parsers = ForumParsers(urls);

  final ForumClient client;
  final ForumUrlResolver urls;
  final ForumParsers _parsers;

  static const _indexPath = 'plugin.php?id=sx_signin:index&mobile=2';

  Future<SignInInfo> fetchInfo() async {
    final html = await client.get(_indexPath);
    final info = _parsers.parseSignInPage(html, urls);
    if (info.formhash.isEmpty) {
      throw const ForumRequestException(
          ForumRequestKind.unknown, '签到页结构异常，未取到 formhash');
    }
    return info;
  }

  /// 验证码 PNG（站点真实接口 plugin.php?id=sx_signin:captcha）。
  Future<List<int>> fetchCaptcha(SignInInfo info, {String? nonce}) async {
    final t = nonce ?? DateTime.now().millisecondsSinceEpoch.toString();
    final sep = info.captchaPath.contains('?') ? '&' : '?';
    return client.getBytes('${info.captchaPath}$sep$t=$t',
        referer: client.uri(_indexPath).toString());
  }

  Future<SignInResult> submit(SignInInfo info, String seccode) async {
    try {
      final body = await client.post(
        info.ajaxPath,
        {
          'op': 'signin',
          'formhash': info.formhash,
          'seccode': seccode.trim(),
        },
        referer: client.uri(_indexPath).toString(),
      );
      return _parseResult(body, '签到失败');
    } on ForumRequestException catch (e) {
      return SignInResult(success: false, message: e.message);
    }
  }

  Future<SignInResult> makeup(SignInInfo info, String ymd) async {
    try {
      final body = await client.post(
        info.ajaxPath,
        {
          'op': 'makeup',
          'formhash': info.formhash,
          'ymd': ymd,
        },
        referer: client.uri(_indexPath).toString(),
      );
      return _parseResult(body, '补签失败');
    } on ForumRequestException catch (e) {
      return SignInResult(success: false, message: e.message);
    }
  }

  SignInResult _parseResult(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return SignInResult(success: false, message: fallback);
      }
      final code = decoded['code'];
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : <String, dynamic>{};
      // 0=成功  2=已签到(仍算达成)  8=登录失效  11=验证码错误
      final success = code == 0 || code == 2;
      return SignInResult(
        success: success,
        message: (decoded['msg'] ?? (success ? '签到成功' : fallback)).toString(),
        credit: data['credit']?.toString(),
        streak: int.tryParse('${data['streak']}'),
        total: int.tryParse('${data['total']}'),
      );
    } catch (_) {
      return SignInResult(success: false, message: '签到响应解析失败');
    }
  }
}
