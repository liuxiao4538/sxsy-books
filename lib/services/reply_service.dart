// 我的回复：APP 内回复后本地留档，同时尽力提交到站点。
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

      final resp = await client.post(
        urls.relativePath(action),
        fields,
        referer: client.uri(formPath).toString(),
      );
      final ok = !resp.contains('登录') &&
          !resp.contains('抱歉') &&
          !resp.contains('错误') &&
          (resp.contains('thread-') ||
              resp.contains('mod=viewthread') ||
              resp.contains('回复发布成功') ||
              resp.contains('postreply'));
      return ok ? (true, '回复已发布') : (false, '已本地留档，站点未确认发布');
    } catch (e) {
      return (false, '已本地留档，站点提交失败：$e');
    }
  }
}
