// 我的回复：APP 内回复后本地留档，同时提交到站点。
// 判定站点是否成功必须看 HTTP 状态码 + Location：Discuz 成功时 301 跳帖子页，
// http 包默认不跟随重定向、body 为空，仅看正文会误把成功当成失败。
// Discuz 对短时间连续发帖/部分用户组强制要求验证码，需先 prepare 拿动态字段+验证码。
import 'dart:math';

import 'package:html/parser.dart' as html_parser;

import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'local_list_store.dart';

class ReplyService extends LocalListStore<ReplyItem> {
  ReplyService(this.client, this.urls) : super('sxsy_replies_v1');

  final ForumClient client;
  final ForumUrlResolver urls;

  @override
  Map<String, dynamic> toJson(ReplyItem item) => item.toJson();

  @override
  ReplyItem fromJson(Map<String, dynamic> json) => ReplyItem.fromJson(json);

  @override
  String idOf(ReplyItem item) => '${item.tid}_${item.repliedAt}';

  String _formPath(String fid, String tid) =>
      'forum.php?mod=post&action=reply&fid=$fid&tid=$tid&extra=&page=1&mobile=2';

  /// 拉取回复表单，解析动态字段与验证码，返回 ReplyChallenge。
  /// 验证码是 JS 动态注入的（seccodehash/seccodeverify/seccodemodid 不在原始表单里），
  /// 需从 updateseccode('idhash',...,'modid') 里提取，再两步加载 PNG。
  Future<ReplyChallenge> prepareReply({
    required String fid,
    required String tid,
    required String threadUrl,
  }) async {
    final formPath = _formPath(fid, tid);
    final formHtml = await client.get(formPath,
        referer: client.uri(urls.relativePath(threadUrl)).toString());
    final doc = html_parser.parse(formHtml);
    final form = doc.querySelector('form#postform') ??
        doc.querySelector('form[action*="action=reply"]');
    if (form == null) {
      throw const ForumRequestException(
          ForumRequestKind.unknown, '未找到回复表单');
    }

    final action = form.attributes['action'] ?? formPath;
    final fields = <String, String>{
      'replysubmit': 'yes',
    };
    // 收集表单里的 hidden 字段（formhash / posttime / notice* 等）。
    for (final input in form.querySelectorAll('input[type="hidden"]')) {
      final name = input.attributes['name'];
      if (name != null && name.isNotEmpty) {
        fields[name] = input.attributes['value'] ?? '';
      }
    }

    // 验证码：从 updateseccode('idhash', tpl, 'modid') 提取。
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
    // 兼容直接 img 的模板
    final imgSrc = doc
        .querySelector('img[src*="seccode"]')
        ?.attributes['src'];
    final required = (idhash != null && idhash.isNotEmpty) || imgSrc != null;
    List<int>? captchaBytes;
    if (required) {
      modid ??= 'forum::post';
      if (idhash != null && idhash.isNotEmpty) {
        captchaBytes = await _loadCaptcha(idhash, modid, formPath);
      } else if (imgSrc != null) {
        try {
          captchaBytes = await client.getBytes(urls.relativePath(imgSrc),
              referer: client.uri(formPath).toString());
        } catch (_) {
          captchaBytes = null;
        }
      }
    }

    return ReplyChallenge(
      fields: fields,
      actionPath: urls.relativePath(action),
      captchaBytes: captchaBytes,
      captchaRequired: required,
      captchaHash: idhash,
      captchaModid: required ? modid : null,
    );
  }

  /// 只刷新回复验证码图片（保留已输入内容由 UI 层负责）。
  Future<List<int>?> refreshCaptcha(ReplyChallenge challenge, String fid, String tid) async {
    final idhash = challenge.captchaHash;
    if (idhash == null || idhash.isEmpty) return null;
    return _loadCaptcha(idhash, challenge.captchaModid ?? 'forum::post',
        _formPath(fid, tid));
  }

  /// 两步加载验证码 PNG：
  /// ① GET misc.php?mod=seccode&action=update&mobile=2&idhash=X&<rand>&modid=Y → JS
  /// ② 从 JS 抠出 src="misc.php?mod=seccode&mobile=2&update=N&idhash=X" → PNG
  Future<List<int>?> _loadCaptcha(String idhash, String modid, String refererPath) async {
    final referer = client.uri(refererPath).toString();
    try {
      final rand = Random().nextDouble().toString().substring(2);
      final updatePath = 'misc.php?mod=seccode&action=update&mobile=2'
          '&idhash=$idhash&$rand&modid=${Uri.encodeComponent(modid)}';
      final js = await client.get(updatePath, referer: referer);
      final m = RegExp(r'''src=["'](misc\.php\?mod=seccode[^"']+)["']''')
          .firstMatch(js);
      if (m == null) return null;
      final imgPath = m.group(1)!.replaceAll('&amp;', '&');
      return await client.getBytes(imgPath, referer: referer);
    } catch (_) {
      return null;
    }
  }

  /// 提交回复到站点。返回 (是否成功, 提示文案)。
  Future<(bool, String)> submitToSite({
    required ReplyChallenge challenge,
    required String message,
    required String captcha,
  }) async {
    try {
      final fields = <String, String>{
        ...challenge.fields,
        'message': message.trim(),
        if (challenge.captchaRequired) 'seccodeverify': captcha.trim(),
        if (challenge.captchaHash != null)
          'seccodehash': challenge.captchaHash!,
        if (challenge.captchaModid != null)
          'seccodemodid': challenge.captchaModid!,
      };

      final (status, body, location) = await client.postDetailed(
        challenge.actionPath,
        fields,
        referer: client.uri(challenge.actionPath).toString(),
      );

      // Discuz 发帖成功后返回 301/302 跳到帖子页（Location 带 viewthread/pid）。
      final redirectedToThread = location.contains('viewthread') ||
          location.contains('pid=') ||
          location.contains('thread-');
      if ((status == 301 || status == 302) && redirectedToThread) {
        return (true, '回复已发布');
      }

      // 少数站点直接 200 返回成功页或帖子正文（含新回复），作为兜底。
      final bodyOk = !body.contains('登录') &&
          !body.contains('抱歉') &&
          !body.contains('错误') &&
          (body.contains('thread-') ||
              body.contains('mod=viewthread') ||
              body.contains('回复发布成功') ||
              body.contains('postreply') ||
              body.contains(message.trim()));
      if (status == 200 && bodyOk) return (true, '回复已发布');

      // 失败：优先展示站点真实提示（如"抱歉，验证码填写错误"）。
      final notice = client.extractNotice(body);
      final reason = notice.isNotEmpty ? notice : '站点未确认发布(HTTP $status)';
      return (false, reason);
    } catch (e) {
      return (false, '站点提交失败：$e');
    }
  }
}
