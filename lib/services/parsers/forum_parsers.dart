// 页面解析器：已按 sxsy33.com 真实登录态 DOM 校准（定制 Discuz 移动模板）。
// 采集时间 2026-12-15，真实结构特征：
//   首页版块：a.murl > p.mtit(版块名) / p.mtxt(描述)，链接 forum.php?mod=forumdisplay&fid=
//   主题列表：li.list，标题 .threadlist_tit em，摘要 .threadlist_mes，作者 .muser .mmc，
//             时间 .mtime，浏览/回复 .threadlist_foot li(i.dm-eye-fill=浏览, i.dm-chat-s-fill=回复)
//   帖子详情：标题 .view_tit，楼层 div.plc[id^=pid]，正文 div.postmessage[id^=postmessage_]，
//             作者 .authi .z a，时间 .mtime
// 同时保留对标准 Discuz 默认模板与 wap 模板的兜底，便于换站或站点改版时仍能工作。
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../models/forum_models.dart';
import '../forum_url_resolver.dart';

class ForumParsers {
  ForumParsers(this.urls);
  final ForumUrlResolver urls;

  String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// 解析首页版块列表。
  List<ForumCategory> parseCategories(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumCategory>[];
    final seen = <String>{};

    // 真实模板：a.murl > p.mtit，链接带 mod=forumdisplay&fid=
    final links = doc.querySelectorAll(
        'a[href*="mod=forumdisplay"], a[href*="forumdisplay.php"]');
    for (final a in links) {
      final href = a.attributes['href'] ?? '';
      final fid = urls.fidFromHref(href);
      if (fid == null) continue;
      final name = _clean(a.querySelector('p.mtit')?.text ?? a.text);
      if (name.isEmpty || name.length > 40) continue;
      if (!seen.add(fid)) continue;
      result.add(ForumCategory(name: name, fid: fid));
    }
    return result;
  }

  /// 解析版块主题列表 / 搜索结果（两者共用 threadlist_* 结构）。
  List<ForumThread> parseThreadList(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumThread>[];
    final seen = <String>{};

    // 真实模板：li.list 条目（主题列表页与搜索结果页通用）。
    // 不要用 .threadlist li（会误匹配内层标签/统计 li 造成噪音）。
    final items = doc.querySelectorAll('li.list');
    for (final item in items) {
      // 标题链接：指向 viewthread 的 a（包着 .threadlist_tit）
      dom.Element? titleLink;
      for (final a in item.querySelectorAll('a[href*="viewthread"]')) {
        if (a.querySelector('.threadlist_tit') != null ||
            urls.isThreadHref(a.attributes['href'] ?? '')) {
          titleLink = a;
          break;
        }
      }
      if (titleLink == null) continue;
      final href = titleLink.attributes['href'] ?? '';
      final tid = urls.tidFromHref(href);
      if (tid == null || !seen.add(tid)) continue;

      final title = _clean(titleLink.querySelector('.threadlist_tit')?.text ??
          titleLink.text);
      if (title.isEmpty) continue;

      final author = _clean(item.querySelector('.muser .mmc, .sxsy-thread-author a')?.text ?? '');
      final time = _clean(item.querySelector('.mtime')?.text ?? '');
      // 底部统计：先浏览(dm-eye-fill) 后回复(dm-chat-s-fill)
      int views = 0, replies = 0;
      final foot = item.querySelector('.threadlist_foot');
      if (foot != null) {
        final eye = foot.querySelector('i.dm-eye-fill')?.parent?.text;
        final chat = foot.querySelector('i.dm-chat-s-fill')?.parent?.text;
        views = int.tryParse(_clean(eye ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        replies = int.tryParse(_clean(chat ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      }

      result.add(ForumThread(
        title: title,
        tid: tid,
        url: urls.absoluteUrl(href),
        author: author,
        replies: replies,
        views: views,
        time: time,
        isNew: false,
      ));
    }
    if (result.isNotEmpty) return result;

    // 标准 Discuz 默认模板兜底：tbody[id^=normalthread_]
    final rows = doc.querySelectorAll('tbody[id^="normalthread_"]');
    for (final row in rows) {
      final titleEl = row.querySelector('a.xst, th a[href*="viewthread"], th a[href*="thread-"]');
      if (titleEl == null) continue;
      final href = titleEl.attributes['href'] ?? '';
      final tid = urls.tidFromHref(href) ??
          (row.attributes['id']?.replaceFirst('normalthread_', ''));
      if (tid == null) continue;
      final isNew = row.querySelector('img[src*="new"]') != null;
      result.add(ForumThread(
        title: _clean(titleEl.text), tid: tid,
        url: urls.absoluteUrl(href), isNew: isNew,
      ));
    }
    if (result.isNotEmpty) return result;

    // wap 模板兜底：所有主题链接
    for (final a in doc.querySelectorAll('a[href]')) {
      final href = a.attributes['href'] ?? '';
      if (!urls.isThreadHref(href)) continue;
      final tid = urls.tidFromHref(href);
      final title = _clean(a.text);
      if (tid == null || title.isEmpty || !seen.add(tid)) continue;
      result.add(ForumThread(title: title, tid: tid, url: urls.absoluteUrl(href)));
    }
    return result;
  }

  /// 解析帖子详情。
  ThreadDetail parseThreadDetail(String html, String fallbackTitle) {
    final doc = html_parser.parse(html);
    final title = _clean(
        doc.querySelector('.view_tit, #threadtitle h1, h1.ts, .threadtitle h1')?.text ??
            fallbackTitle);

    final floors = <ThreadFloor>[];

    // 真实模板：每个楼层是一个 div.plc[id^=pid]，正文在其内部的 div.postmessage。
    // 只遍历楼层容器，不要再把 postmessage 本身当楼层（否则正文重复）。
    final posts = doc.querySelectorAll('div.plc[id^="pid"]');
    for (final post in posts) {
      final content = post.querySelector('.postmessage, div[id^="postmessage_"]');
      if (content == null) continue;
      final author = _clean(
          post.querySelector('.authi .z a, .authi a, .author a, a.xw1')?.text ?? '');
      // .mtime 含图标数字+时间文本，保留原文（如 "10 分钟前 / 2026-12-15"）
      final time = _clean(post.querySelector('.mtime')?.text ?? '');
      final pid = post.attributes['id'] ?? '';
      final numStr = RegExp(r'\d+').firstMatch(pid)?.group(0);

      // 清理正文：移除"我来回答/悬赏/标签"等交互块，只保留正文HTML
      var bodyHtml = content.innerHtml;
      for (final sel in ['.reward', '.tags', '.mt10', 'script', 'style']) {
        for (final el in content.querySelectorAll(sel)) el.remove();
      }
      bodyHtml = content.innerHtml;
      if (bodyHtml.trim().isEmpty) continue;
      floors.add(ThreadFloor(
        author: author,
        contentHtml: bodyHtml,
        floor: floors.length + 1,
        time: time,
        pid: numStr,
      ));
    }

    // 标准/其他模板兜底
    if (floors.isEmpty) {
      var alt = doc.querySelectorAll('#postlist > div[id^="post_"], .post, .t_fsz, .postcontent, td.t_f');
      for (final post in alt) {
        dom.Element? content = post.querySelector('.t_f, .postcontent, td.t_f, .pct, .message');
        if (content == null &&
            (post.classes.contains('t_f') ||
                post.classes.contains('postcontent') ||
                post.localName == 'td')) {
          content = post;
        }
        final html = content?.innerHtml ?? post.innerHtml;
        if (html.trim().isEmpty) continue;
        floors.add(ThreadFloor(
          author: _clean(post.querySelector('.authi a, .author a, a.xw1')?.text ?? ''),
          contentHtml: html,
          floor: floors.length + 1,
          time: _clean(post.querySelector('.authi .xw1, .postinfo, .pti')?.text ?? ''),
        ));
      }
    }

    // 回复表单 formhash 与 action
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
