// 页面解析器：基于标准 Discuz! X3.5 默认模板结构。
// 站点真实内容页需登录后才可见，故选择器以公开模板为准，实际可据页面微调。
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../models/forum_models.dart';
import '../forum_url_resolver.dart';

class ForumParsers {
  ForumParsers(this.urls);
  final ForumUrlResolver urls;

  String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// 解析首页版块列表：标准模板为 #forumlist 下的表格，版块链接 forum.php?mod=forumdisplay&fid=
  List<ForumCategory> parseCategories(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumCategory>[];
    final seen = <String>{};

    // 覆盖多种 Discuz 模板：#forumlist、.forumlist、表格中的版块链接
    final links = doc.querySelectorAll(
        'a[href*="mod=forumdisplay"], a[href*="forumdisplay.php"]');
    for (final a in links) {
      final href = a.attributes['href'] ?? '';
      final fid = urls.fidFromHref(href);
      final name = _clean(a.text);
      if (fid == null || name.isEmpty || name.length > 40) continue;
      if (!seen.add(fid)) continue;
      result.add(ForumCategory(name: name, fid: fid));
    }
    return result;
  }

  /// 解析版块主题列表：标准模板 tbody[id^="normalthread_"]、a.xst 为标题。
  List<ForumThread> parseThreadList(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumThread>[];

    final rows = doc.querySelectorAll('tbody[id^="normalthread_"]');
    if (rows.isNotEmpty) {
      for (final row in rows) {
        final titleEl = row.querySelector('a.xst, th a[href*="viewthread"], th a[href*="thread-"]');
        if (titleEl == null) continue;
        final href = titleEl.attributes['href'] ?? '';
        final tid = urls.tidFromHref(href) ??
            (row.attributes['id']?.replaceFirst('normalthread_', ''));
        if (tid == null) continue;
        final author = _clean(row.querySelector('td.author a, .author a')?.text ?? '');
        final replyView = _clean(row.querySelector('td.num, .num')?.text ?? '');
        final nums = RegExp(r'(\d+)').allMatches(replyView).toList();
        final isNew = row.querySelector('img[src*="new"]') != null;
        result.add(ForumThread(
          title: _clean(titleEl.text),
          tid: tid,
          url: urls.absoluteUrl(href),
          author: author,
          replies: nums.isNotEmpty ? int.tryParse(nums[0].group(1) ?? '') ?? 0 : 0,
          views: nums.length > 1 ? int.tryParse(nums[1].group(1) ?? '') ?? 0 : 0,
          isNew: isNew,
        ));
      }
      return result;
    }

    // WAP/simple 模板兜底：普通链接列表
    for (final a in doc.querySelectorAll('a[href]')) {
      final href = a.attributes['href'] ?? '';
      if (!urls.isThreadHref(href)) continue;
      final tid = urls.tidFromHref(href);
      final title = _clean(a.text);
      if (tid == null || title.isEmpty) continue;
      result.add(ForumThread(
          title: title, tid: tid, url: urls.absoluteUrl(href)));
    }
    return result;
  }

  /// 解析帖子详情：标准模板 #postlist 下 div[id^="post_"]。
  ThreadDetail parseThreadDetail(String html, String fallbackTitle) {
    final doc = html_parser.parse(html);
    final title = _clean(
        doc.querySelector('#threadtitle h1, h1.ts, .threadtitle h1')?.text ??
            fallbackTitle);

    final floors = <ThreadFloor>[];
    // 覆盖 PC 模板(#postlist>div[id^=post_])、移动模板(.post/.pl)、wap 模板等多种结构
    var posts = doc.querySelectorAll(
        '#postlist > div[id^="post_"], #postlist .post, .post, .pl, div[id^="post_"]');
    if (posts.isEmpty) {
      // 兜底：直接找所有正文容器
      posts = doc.querySelectorAll('.t_fsz, .postcontent, td.t_f');
    }
    for (final post in posts) {
      final author = _clean(
          post.querySelector('.authi a, .author a, a.xw1, .pl .authi a')?.text ?? '');
      // 正文容器可能就是 post 本身，也可能在内部
      dom.Element? content = post.querySelector('.t_f, .postcontent, td.t_f, .pct, .message');
      if (content == null &&
          (post.classes.contains('t_f') ||
              post.classes.contains('postcontent') ||
              post.localName == 'td')) {
        content = post;
      }
      final time = _clean(post.querySelector('.authi .xw1, .postinfo, .pti')?.text ?? '');
      final id = post.attributes['id'] ?? '';
      final floor = int.tryParse(id.replaceFirst(RegExp(r'post_'), '')) ?? floors.length + 1;
      // 仍找不到专门正文容器时，用 post 自身内容兜底（避免整帖丢失）
      final html = content?.innerHtml ?? post.innerHtml;
      if (html.trim().isEmpty) continue;
      floors.add(ThreadFloor(
        author: author,
        contentHtml: html,
        floor: floor,
        time: time,
      ));
    }

    // 回复表单的 formhash 与 action
    var replyFormhash = '';
    var replyPath = '';
    final replyForm = doc.querySelector('form[id*="postform"], #postform, form[action*="reply"]');
    if (replyForm != null) {
      replyFormhash = replyForm
              .querySelector('input[name="formhash"]')
              ?.attributes['value'] ?? '';
      replyPath = urls.relativePath(replyForm.attributes['action'] ?? '');
    }

    return ThreadDetail(
      title: title,
      floors: floors,
      replyFormhash: replyFormhash,
      replyPath: replyPath,
    );
  }
}
