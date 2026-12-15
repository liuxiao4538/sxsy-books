// 我的回复：APP 内回复后本地留档，同时提交到站点。
// 判定站点是否成功必须看 HTTP 状态码 + Location：Discuz 成功时 301 跳帖子页，
// http 包默认不跟随重定向、body 为空，仅看正文会误把成功当成失败。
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

  /// 提交回复到站点。fid 从帖子页解析或由调用方给出。
  /// 返回 (是否成功, 提示文案)。无论站点是否成功，调用方都会本地留档。
  Future<(bool, String)> submitToSite({
    required String fid,
    required String tid,
    required String message,
    required String threadUrl,
  }) async {
    try {
      final formPath = 'forum.php?mod=post&action=reply&fid=$fid&tid=$tid'
          '&extra=&page=1&mobile=2';
      final formHtml = await client.get(formPath,
          referer: client.uri(urls.relativePath(threadUrl)).toString());
      final doc = html_parser.parse(formHtml);
      final form = doc.querySelector('form#postform') ??
          doc.querySelector('form[action*="action=reply"]');
      if (form == null) return (false, '未找到回复表单');

      final action = form.attributes['action'] ?? formPath;
      final fields = <String, String>{
        'formhash': form
                .querySelector('input[name="formhash"]')
                ?.attributes['value'] ??
            '',
        'posttime': form
                .querySelector('input[name="posttime"]')
                ?.attributes['value'] ??
            '',
        'message': message.trim(),
        'replysubmit': 'yes',
      };
      for (final input in form.querySelectorAll('input[type="hidden"]')) {
        final name = input.attributes['name'];
        if (name != null && name.isNotEmpty && !fields.containsKey(name)) {
          fields[name] = input.attributes['value'] ?? '';
        }
      }

      final (status, body, location) = await client.postDetailed(
        urls.relativePath(action),
        fields,
        referer: client.uri(formPath).toString(),
      );

      // Discuz 发帖成功后返回 301/302 跳到帖子页（Location 带 viewthread/pid），
      // 且 http 包默认不跟随重定向 → body 为空。必须按状态码 + Location 判定，
      // 否则会把"已发布成功"误报成"站点未确认发布"。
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

      // 失败：优先展示站点真实提示（如"页面已过期，本次内容未提交"）。
      final notice = client.extractNotice(body);
      final reason = notice.isNotEmpty ? notice : '站点未确认发布(HTTP $status)';
      return (false, '已本地留档，$reason');
    } catch (e) {
      return (false, '已本地留档，站点提交失败：$e');
    }
  }
}
