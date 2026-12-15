// 发帖：逆向 sxsy33.com 的 Discuz newthread 表单（mobile=no 触屏模板）。
// 站点规则（抓包实测）：
//  - 表单 action: forum.php?mod=post&action=newthread&fid=X&extra=&topicsubmit=yes
//  - hidden: formhash / posttime / wysiwyg
//  - 通用字段: subject / message / typeid（主题分类）/ tags
//  - 小说区（刘备文/常规文 等）有 JS cfg：必填书名/作者/章节/状态、可能强制附件、
//    minTags，标题由 JS 从这些字段拼装。APP 复刻该拼装逻辑，避免空标题被拒。
//  - 站务区「公告区」fid=11 无发帖权限，需在 prepare 阶段提示。
//  - 成功时站点 301/302 跳 viewthread，body 为空——必须看状态码 + Location。
import 'dart:math';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';

class PostService {
  PostService(this.client, this.urls);

  final ForumClient client;
  final ForumUrlResolver urls;

  /// 拉取并解析发帖表单（含站点规则）。
  Future<PostChallenge> preparePost(String fid) async {
    final path = urls.newThreadPath(fid);
    final html = await client.get(path,
        referer: client.uri(urls.boardPath(fid)).toString());

    // 无权限：站点返回提示信息页。
    final notice = client.extractNotice(html);
    if (notice.contains('没有权限') || notice.contains('无权')) {
      throw ForumRequestException(ForumRequestKind.forbidden, notice);
    }

    final doc = html_parser.parse(html);
    final title = _pageTitle(doc);
    final form = doc.querySelector('form#postform') ??
        doc.querySelector('form[action*="action=newthread"]');
    if (form == null) {
      throw ForumRequestException(
          ForumRequestKind.unknown, notice.isNotEmpty ? notice : '未找到发帖表单');
    }

    final fields = <String, String>{
      'topicsubmit': 'true',
    };
    for (final input in form.querySelectorAll('input[type="hidden"]')) {
      final name = input.attributes['name'];
      if (name != null && name.isNotEmpty && name != 'topicsubmit') {
        fields[name] = input.attributes['value'] ?? '';
      }
    }

    final action = form.attributes['action'] ?? path;
    final typeOptions = _parseTypeOptions(doc);

    // 小说区模板：页面里有 cfg JSON + novel_* 字段。
    final novel = _parseNovelConfig(html, doc);

    // 验证码：与回复同一套 seccode 机制（当前站点 seccodecheck=0，仍保留兼容）。
    String? idhash;
    String? modid;
    for (final s in doc.querySelectorAll('script')) {
      final text = s.text;
      final m = RegExp(r"updateseccode\('([^']+)'").firstMatch(text);
      if (m != null) {
        idhash = m.group(1);
        final mm = RegExp(
                r"updateseccode\('[^']+'\s*,\s*'[^']*'\s*,\s*'([^']+)'")
            .firstMatch(text);
        modid = mm?.group(1) ?? 'forum::post';
        break;
      }
    }
    final imgSrc = doc.querySelector('img[src*="seccode"]')?.attributes['src'];
    final captchaRequired =
        (idhash != null && idhash.isNotEmpty) || imgSrc != null;
    List<int>? captchaBytes;
    if (captchaRequired) {
      if (idhash != null && idhash.isNotEmpty) {
        captchaBytes = await _loadCaptcha(idhash, modid ?? 'forum::post', path);
      } else if (imgSrc != null) {
        try {
          captchaBytes = await client.getBytes(urls.relativePath(imgSrc),
              referer: client.uri(path).toString());
        } catch (_) {}
      }
    }

    return PostChallenge(
      fields: fields,
      actionPath: urls.relativePath(action),
      title: title,
      typeOptions: typeOptions,
      novel: novel,
      captchaBytes: captchaBytes,
      captchaRequired: captchaRequired,
      captchaHash: idhash,
      captchaModid: captchaRequired ? (modid ?? 'forum::post') : null,
    );
  }

  /// 标题：「发表帖子 - 灌水区 - 尚香书苑」
  String _pageTitle(dom.Document doc) {
    final raw = doc.querySelector('title')?.text ?? '';
    final parts = raw.split('-').map((e) => e.trim()).toList();
    if (parts.length >= 2 && parts.first.contains('发表帖子')) return parts[1];
    return '';
  }

  List<PostTypeOption> _parseTypeOptions(dom.Document doc) {
    final select = doc.querySelector('select[name="typeid"]');
    if (select == null) return const [];
    final options = <PostTypeOption>[];
    for (final o in select.querySelectorAll('option')) {
      final value = o.attributes['value'] ?? '';
      final label = (o.text ?? '').trim();
      if (value.isEmpty || value == '0' || label.isEmpty) continue;
      options.add(PostTypeOption(value: value, label: label));
    }
    return options;
  }

  NovelPostConfig? _parseNovelConfig(String html, dom.Document doc) {
    if (!html.contains('name="novel_name"')) return null;
    final m = RegExp(r'var cfg\s*=\s*(\{[^}]*\})').firstMatch(html);
    if (m == null) return null;
    bool b(String k) => RegExp('"$k"\\s*:\\s*1').hasMatch(m.group(1)!);
    int n(String k) {
      final mm = RegExp('"$k"\\s*:\\s*(\\d+)').firstMatch(m.group(1)!);
      return mm == null ? 0 : int.tryParse(mm.group(1)!) ?? 0;
    }

    final statusSelect = doc.querySelector('select[name="novel_status"]');
    final statusOptions = <PostTypeOption>[];
    if (statusSelect != null) {
      for (final o in statusSelect.querySelectorAll('option')) {
        final value = o.attributes['value'] ?? '';
        final label = (o.text ?? '').trim();
        if (value.isNotEmpty && label.isNotEmpty) {
          statusOptions.add(PostTypeOption(value: value, label: label));
        }
      }
    }
    return NovelPostConfig(
      enabled: true,
      requireName: b('requireName'),
      requireAuthor: b('requireAuthor'),
      requireChapters: b('requireChapters'),
      requireStatus: b('requireStatus'),
      requireRemark: b('requireRemark'),
      forceAttachment: b('forceAttachment'),
      forceTags: b('forceTags'),
      minTags: n('minTags'),
      maxSubject: n('maxSubject'),
      statusOptions: statusOptions,
    );
  }

  /// 两步加载验证码 PNG（与登录/回复同一机制）。
  Future<List<int>?> _loadCaptcha(
      String idhash, String modid, String refererPath) async {
    final referer = client.uri(refererPath).toString();
    try {
      final rand = Random().nextDouble().toString().substring(2);
      final updatePath = 'misc.php?mod=seccode&action=update&mobile=2'
          '&idhash=$idhash&$rand&modid=${Uri.encodeComponent(modid)}';
      final js = await client.get(updatePath, referer: referer);
      final m = RegExp(r'''src=["'](misc\.php\?mod=seccode[^"']+)["']''')
          .firstMatch(js);
      if (m == null) return null;
      return await client.getBytes(m.group(1)!.replaceAll('&amp;', '&'),
          referer: referer);
    } catch (_) {
      return null;
    }
  }

  Future<List<int>?> refreshCaptcha(PostChallenge challenge, String fid) async {
    final idhash = challenge.captchaHash;
    if (idhash == null || idhash.isEmpty) return null;
    return _loadCaptcha(idhash, challenge.captchaModid ?? 'forum::post',
        urls.newThreadPath(fid));
  }

  /// 复刻站点 JS buildTitle()：《书名》作者：xx[章节章][状态][备注]
  String buildNovelTitle({
    required String name,
    required String author,
    required String chapters,
    required String status,
    required String remark,
  }) {
    // Dart 的 replaceFirst 不做 JS 的 $1 组替换，这里手动剥离书名号/方括号。
    var cleanName = name.trim();
    final nameWrapped = RegExp(r'^《(.*)》$').firstMatch(cleanName);
    if (nameWrapped != null) cleanName = nameWrapped.group(1) ?? cleanName;
    if (cleanName.isEmpty) cleanName = '未命名';
    final stripBrackets = RegExp(r'^[\[\]【】]+|[\[\]【】]+$');
    var cleanChapters = chapters.trim().replaceAll(stripBrackets, '');
    if (cleanChapters.endsWith('章')) {
      cleanChapters = cleanChapters.substring(0, cleanChapters.length - 1);
    }
    final cleanRemark = remark.trim().replaceAll(stripBrackets, '');
    final buffer = StringBuffer('《$cleanName》');
    if (author.trim().isNotEmpty) buffer.write('作者：${author.trim()}');
    if (cleanChapters.isNotEmpty) buffer.write('[$cleanChapters章]');
    if (status.trim().isNotEmpty) buffer.write('[${status.trim()}]');
    if (cleanRemark.isNotEmpty) buffer.write('[$cleanRemark]');
    return buffer.toString();
  }

  /// 提交发帖。小说区把 novel_* 字段一并提交（站点靠它们记录元数据），
  /// subject 用 buildNovelTitle 的结果或用户手填。
  Future<(bool, String)> submitToSite({
    required PostChallenge challenge,
    required String subject,
    required String message,
    required String typeId,
    required String tags,
    String captcha = '',
    Map<String, String> novelFields = const {},
  }) async {
    try {
      final fields = <String, String>{
        ...challenge.fields,
        'subject': subject.trim(),
        'message': message.trim(),
        'typeid': typeId,
        'tags': tags.trim(),
        ...novelFields,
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

      final redirectedToThread = location.contains('viewthread') ||
          location.contains('thread-') ||
          (location.contains('tid=') && !location.contains('mod=post'));
      if ((status == 301 || status == 302) && redirectedToThread) {
        return (true, '帖子已发布');
      }
      final bodyOk = status == 200 &&
          !body.contains('抱歉') &&
          !body.contains('错误') &&
          (body.contains('mod=viewthread') || body.contains('thread-'));
      if (bodyOk) return (true, '帖子已发布');

      final hint = client.extractNotice(body);
      return (false, hint.isNotEmpty ? hint : '站点未确认发布(HTTP $status)');
    } catch (e) {
      return (false, '站点提交失败：$e');
    }
  }
}
