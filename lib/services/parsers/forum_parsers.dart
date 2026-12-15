// 页面解析器：已按 sxsy33.com 真实登录态 DOM 校准（定制 Discuz 移动模板）。
// 采集时间 2026-12-15。真实结构特征：
//   首页版块：a.murl > p.mtit / .mtxt；分区 div.forumlist > div.subforumshow(h2) + div.sub-forum
//   首页四栏：div.tabs a（最新主题/最新回复/论坛热帖/精华帖子）+ #tabs-box .swiper-slide > ul > li > a
//   主题列表：li.list，标题 .threadlist_tit em，摘要 .threadlist_mes，作者 .muser .mmc，
//             时间 .mtime，浏览/回复 .threadlist_foot li(i.dm-eye-fill / i.dm-chat-s-fill)，
//             板块 .threadlist_foot li.mr a
//   帖子详情：标题 .view_tit，楼层 div.plc[id^=pid]，正文 **.message**（内含 .postmessage 或直接文本），
//             附件 ul.post_attlist，作者 .authi .z a
//   用户资料：用户名 .userinfo .name，积分 .user_box li span，用户组 .myinfo_list（"用户组"行）
// 保留标准 Discuz 模板兜底，便于换站或改版时仍能工作。
import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../models/forum_models.dart';
import '../forum_url_resolver.dart';

class ForumParsers {
  ForumParsers(this.urls);
  final ForumUrlResolver urls;

  String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
  int _num(String? s) => int.tryParse(_clean(s ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  /// 取 .mtime 里的时间文本。真实楼层 .mtime 结构：
  ///   <li class="mtime"><span class="y"><em>浏览</em><em>回复</em></span>2026-11-24 21:39:52</li>
  /// span.y 是浏览/回复统计，必须剔除，否则时间前面会多出数字（如 322461小时前）。
  /// 用 clone 剔除以免影响同一 doc 后续解析；纯时间元素无 .y 时结果不变。
  String _mtimeText(dom.Element? el) {
    if (el == null) return '';
    final copy = el.clone(true);
    for (final y in copy.querySelectorAll('.y, span.y')) y.remove();
    return _clean(copy.text);
  }

  /// 解析首页版块列表（带所属分区）。
  List<ForumCategory> parseCategories(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumCategory>[];
    final seen = <String>{};

    // 真实模板：按分区分组遍历 div.forumlist > div.subforumshow + div.sub-forum
    for (final block in doc.querySelectorAll('div.forumlist')) {
      String groupName = '';
      for (final child in block.children) {
        final cls = child.classes;
        if (cls.contains('subforumshow')) {
          groupName = _clean(child.querySelector('h2')?.text ?? '');
        } else if (cls.contains('sub-forum')) {
          for (final a in child.querySelectorAll('a[href*="mod=forumdisplay"]')) {
            final href = a.attributes['href'] ?? '';
            final fid = urls.fidFromHref(href);
            if (fid == null) continue;
            final name = _clean(a.querySelector('p.mtit')?.text ?? a.text);
            if (name.isEmpty || name.length > 40 || !seen.add(fid)) continue;
            result.add(ForumCategory(name: name, fid: fid, groupName: groupName));
          }
        }
      }
    }
    if (result.isNotEmpty) return result;

    // 兜底：所有 forumdisplay 链接
    for (final a in doc.querySelectorAll('a[href*="mod=forumdisplay"]')) {
      final href = a.attributes['href'] ?? '';
      final fid = urls.fidFromHref(href);
      if (fid == null) continue;
      final name = _clean(a.querySelector('p.mtit')?.text ?? a.text);
      if (name.isEmpty || name.length > 40 || !seen.add(fid)) continue;
      result.add(ForumCategory(name: name, fid: fid));
    }
    return result;
  }

  /// 解析首页分区（含其下版块）。
  List<ForumGroup> parseGroups(String html) {
    final cats = parseCategories(html);
    final groups = <ForumGroup>[];
    final map = <String, List<ForumCategory>>{};
    for (final c in cats) {
      final g = c.groupName.isEmpty ? '其他版块' : c.groupName;
      map.putIfAbsent(g, () => []).add(c);
    }
    map.forEach((name, list) => groups.add(ForumGroup(name: name, categories: list)));
    return groups;
  }

  /// 解析首页四栏（最新主题/最新回复/论坛热帖/精华帖子）。
  List<HomeFeed> parseHomeFeeds(String html) {
    final doc = html_parser.parse(html);
    final result = <HomeFeed>[];
    final tabs = doc.querySelectorAll('div.tabs a').map((a) => _clean(a.text)).toList();
    final slides = doc.querySelectorAll('#tabs-box .swiper-slide');
    for (var i = 0; i < slides.length; i++) {
      final title = i < tabs.length ? tabs[i] : '第${i + 1}栏';
      final threads = <ForumThread>[];
      for (final a in slides[i].querySelectorAll('li > a[href*="viewthread"]')) {
        final href = a.attributes['href'] ?? '';
        final tid = urls.tidFromHref(href);
        if (tid == null) continue;
        // span.mybk 是时间/回复数，其余文本为标题
        final label = _clean(a.querySelector('.mybk')?.text ?? '');
        var titleText = a.text.replaceFirst(label, '').trim();
        titleText = _clean(titleText);
        if (titleText.isEmpty) continue;
        threads.add(ForumThread(
          title: titleText,
          tid: tid,
          url: urls.absoluteUrl(href),
          time: label,
        ));
      }
      result.add(HomeFeed(title: title, threads: threads));
    }
    return result;
  }

  /// 解析版块主题列表 / 搜索结果（两者共用 threadlist_* 结构）。
  List<ForumThread> parseThreadList(String html) {
    final doc = html_parser.parse(html);
    final result = <ForumThread>[];
    final seen = <String>{};

    final items = doc.querySelectorAll('li.list');
    for (final item in items) {
      dom.Element? titleLink;
      for (final a in item.querySelectorAll('a[href*="viewthread"]')) {
        if (a.querySelector('.threadlist_tit') != null) {
          titleLink = a;
          break;
        }
      }
      if (titleLink == null) continue;
      final href = titleLink.attributes['href'] ?? '';
      final tid = urls.tidFromHref(href);
      if (tid == null || !seen.add(tid)) continue;

      final title = _clean(titleLink.querySelector('.threadlist_tit')?.text ?? titleLink.text);
      if (title.isEmpty) continue;

      final author = _clean(item.querySelector('.muser .mmc, .sxsy-thread-author a')?.text ?? '');
      final time = _mtimeText(item.querySelector('.mtime'));
      final forumName = _clean(item.querySelector('.threadlist_foot li.mr a')?.text ?? '')
          .replaceFirst(RegExp(r'^#'), '');

      int views = 0, replies = 0;
      final foot = item.querySelector('.threadlist_foot');
      if (foot != null) {
        views = _num(foot.querySelector('i.dm-eye-fill')?.parent?.text);
        replies = _num(foot.querySelector('i.dm-chat-s-fill')?.parent?.text);
      }

      result.add(ForumThread(
        title: title, tid: tid, url: urls.absoluteUrl(href),
        author: author, replies: replies, views: views, time: time,
        forumName: forumName,
      ));
    }
    if (result.isNotEmpty) return result;

    // 标准 Discuz 兜底
    for (final row in doc.querySelectorAll('tbody[id^="normalthread_"]')) {
      final titleEl = row.querySelector('a.xst, th a[href*="viewthread"], th a[href*="thread-"]');
      if (titleEl == null) continue;
      final href = titleEl.attributes['href'] ?? '';
      final tid = urls.tidFromHref(href) ?? row.attributes['id']?.replaceFirst('normalthread_', '');
      if (tid == null) continue;
      result.add(ForumThread(
        title: _clean(titleEl.text), tid: tid, url: urls.absoluteUrl(href),
        isNew: row.querySelector('img[src*="new"]') != null,
      ));
    }
    return result;
  }

  /// 解析搜索结果总数："找到 "小说" 相关内容 500 个" 或 "共 N 条结果"。
  int parseSearchTotal(String html) {
    final doc = html_parser.parse(html);
    final text = doc.body?.text ?? html;
    var m = RegExp(r'相关内容\s*(\d+)\s*个').firstMatch(text);
    if (m != null) return int.tryParse(m.group(1) ?? '') ?? 0;
    m = RegExp(r'共\s*(\d+)\s*条结果').firstMatch(text);
    if (m != null) return int.tryParse(m.group(1) ?? '') ?? 0;
    return 0;
  }

  /// 搜索分页元数据：总页数 + 当前页 + searchid。
  ({int totalPages, int currentPage, String searchId}) parseSearchPages(String html) {
    final sid = RegExp(r'searchid=(\d+)').firstMatch(html)?.group(1) ?? '';
    final current = int.tryParse(
            RegExp(r'<div class="pg">\s*<strong>(\d+)</strong>')
                    .firstMatch(html)
                    ?.group(1) ??
                '') ?? 1;
    final total = _totalPagesFrom(html, current);
    return (totalPages: total, currentPage: current, searchId: sid);
  }

  /// 解析帖子详情。
  /// 从正文节点里抽出引用块文字。返回格式："引用者 发表于 时间\n被引用内容"。
  /// 兼容 div.quote / blockquote / 直接 blockquote 三种写法。
  String _extractQuote(dom.Element content) {
    final buffer = StringBuffer();
    final quotes = <dom.Element>[
      ...content.querySelectorAll('div.quote'),
    ];
    // 若没有 div.quote，退回直接 blockquote
    if (quotes.isEmpty) quotes.addAll(content.querySelectorAll('blockquote'));
    for (final q in quotes) {
      final text = _clean(q.text);
      if (text.isEmpty) continue;
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(text);
    }
    return buffer.toString().trim();
  }

  ThreadDetail parseThreadDetail(String html, String fallbackTitle) {
    final doc = html_parser.parse(html);
    final title = _clean(
        doc.querySelector('.view_tit, #threadtitle h1, h1.ts, .threadtitle h1')?.text ?? fallbackTitle);

    final floors = <ThreadFloor>[];
    // 真实模板：楼层 div.plc[id^=pid]，正文在 div.message（.postmessage 或其直接文本）
    for (final post in doc.querySelectorAll('div.plc[id^="pid"]')) {
      dom.Element? content = post.querySelector('.postmessage, div[id^="postmessage_"]');
      content ??= post.querySelector('.message');
      if (content == null) continue;
      // 引用块 div.quote/blockquote 单独抽成 quoteText，避免被当成正文重复显示。
      // 真实结构：<div class="quote"><blockquote><font>某人 发表于 时间</font><br/>
      // <font>被引用内容...</font></blockquote></div><br/>正文
      final quoteText = _extractQuote(content);

      // 移除交互块与引用块，保留正文（含 <img>/<br> 等）
      for (final sel in ['.reward', '.tags', '.mt10', 'script', 'style', '.post_attlist', '.quote', 'blockquote']) {
        for (final el in content.querySelectorAll(sel)) el.remove();
      }
      final bodyHtml = content.innerHtml;
      final bodyText = _clean(bodyHtml.replaceAll(RegExp(r'<[^>]+>'), ''));
      // 纯引用楼（正文为空但保留引用）也要显示，否则会被跳过造成引用丢失
      if (bodyText.isEmpty &&
          !bodyHtml.contains('<img') &&
          quoteText.isEmpty) continue;
      final pid = post.attributes['id'] ?? '';
      floors.add(ThreadFloor(
        author: _clean(post.querySelector('.authi .z a, .authi a, .author a')?.text ?? ''),
        contentHtml: bodyHtml,
        floor: floors.length + 1,
        time: _mtimeText(post.querySelector('.mtime')),
        pid: RegExp(r'\d+').firstMatch(pid)?.group(0),
        quoteText: quoteText,
      ));
    }

    // 兜底：直接找 .message / .t_f / .postcontent
    if (floors.isEmpty) {
      for (final c in doc.querySelectorAll('.message, .t_f, .postcontent, td.t_f')) {
        final h = c.innerHtml;
        if (_clean(h.replaceAll(RegExp(r'<[^>]+>'), '')).isEmpty && !h.contains('<img')) continue;
        final quoteText = _extractQuote(c);
        for (final el in c.querySelectorAll('.reward, .tags, .mt10, .quote, blockquote')) el.remove();
        floors.add(ThreadFloor(
          author: '', contentHtml: c.innerHtml,
          floor: floors.length + 1, time: '', quoteText: quoteText,
        ));
      }
    }

    // 附件（小说资源）：免费=mod=attachment；付费=action=attachpay + "售价: N 金钱"
    ThreadAttachment? attachment;
    final attLi = doc.querySelector('ul.post_attlist li');
    if (attLi != null) {
      String attName = '';
      for (final sp in attLi.querySelectorAll('span')) {
        if (sp.classes.contains('link')) {
          attName = _clean(sp.text);
          break;
        }
      }
      final sizeText = _clean(attLi.querySelector('p.pl5')?.text ?? '');
      final downloadRe = RegExp(r'下载次数:\s*(\d+)').firstMatch(attLi.text);
      final priceRe = RegExp(r'售价:\s*([^\[]+)').firstMatch(attLi.text);
      // 付费附件的 attachpay 链接；免费附件的 mod=attachment 链接
      final payLink = attLi.querySelector('a[href*="action=attachpay"]');
      final freeLink = attLi.querySelector('a[href*="mod=attachment"]');
      final chosen = freeLink ?? payLink ?? attLi.querySelector('a[href]');
      final href = (chosen?.attributes['href'] ?? '').replaceAll('&amp;', '&');
      String aid = '', atid = '';
      final aidM = RegExp(r'aid=(\d+)').firstMatch(href);
      if (aidM != null) aid = aidM.group(1) ?? '';
      final tidM = RegExp(r'tid=(\d+)').firstMatch(href);
      if (tidM != null) atid = tidM.group(1) ?? '';
      // 站点三种附件状态（已按真实登录态 DOM 校准）：
      //   1) 免费附件：mod=attachment + base64 aid，无"售价"，无 attachpay 链接
      //   2) 付费未购：action=attachpay + 数字 aid，有"售价"，含 [购买] 链接
      //   3) 付费已购：mod=attachment + base64 aid，仍显示"售价"，但已无 attachpay 购买链接
      // 关键判据：paid 看是否有售价/购买链接；purchased 看"付费且购买链接已消失"。
      final isPaid = payLink != null || priceRe != null;
      final isPurchased = isPaid && payLink == null && freeLink != null;
      // 稳定数字 aid：已购附件的 base64 aid 首段是数字附件 ID，或取"记录"链接里的数字 aid。
      var stableAid = aid;
      if (stableAid.isEmpty) {
        final rec = attLi.querySelector('a[href*="viewattachpayments"]');
        final recM = rec != null
            ? RegExp(r'aid=(\d+)').firstMatch(rec.attributes['href'] ?? '')
            : null;
        if (recM != null) {
          stableAid = recM.group(1) ?? '';
        } else {
          final b64M = RegExp(r'aid=([A-Za-z0-9%]+={0,2})').firstMatch(href);
          if (b64M != null) {
            try {
              final decoded = utf8.decode(base64.decode(
                  Uri.decodeComponent(b64M.group(1) ?? '')));
              stableAid = decoded.split('|').first;
            } catch (_) {}
          }
        }
      }
      attachment = ThreadAttachment(
        name: attName,
        path: href,
        size: sizeText,
        downloads: downloadRe?.group(1) ?? '',
        paid: isPaid,
        purchased: isPurchased,
        price: priceRe != null ? _clean(priceRe.group(1) ?? '') : '',
        tid: atid,
        aid: stableAid,
      );
    }

    var replyFormhash = '', replyPath = '';
    final replyForm = doc.querySelector('form[id*="postform"], #postform, form[action*="reply"]');
    if (replyForm != null) {
      replyFormhash = replyForm.querySelector('input[name="formhash"]')?.attributes['value'] ?? '';
      replyPath = urls.relativePath(replyForm.attributes['action'] ?? '');
    }

    // fid：从回复链接 forum.php?mod=post&action=reply&fid=N 提取，供 APP 内回复使用
    String fid = '';
    final fidMatch = RegExp(r'action=reply&(?:amp;)?fid=(\d+)').firstMatch(html);
    if (fidMatch != null) fid = fidMatch.group(1) ?? '';

    final currentPage = _pageParamFrom(html) ?? 1;
    final totalPages = _totalPagesFrom(html, currentPage);

    return ThreadDetail(
      title: title, floors: floors,
      replyFormhash: replyFormhash, replyPath: replyPath,
      fid: fid,
      totalPages: totalPages,
      currentPage: currentPage,
      attachment: attachment,
    );
  }

  /// 从分页块解析总页数：<span title="共 4 页"> / 4 页</span>、"/ 4 页"、页码链接最大值。
  int _totalPagesFrom(String html, int current) {
    var m = RegExp(r'共\s*(\d+)\s*页').firstMatch(html);
    m ??= RegExp(r'/\s*(\d+)\s*页').firstMatch(html);
    if (m != null) {
      final n = int.tryParse(m.group(1) ?? '') ?? 1;
      if (n > 0) return n;
    }
    // 兜底：取所有 page=N 的最大值
    final pages = RegExp(r'page=(\d+)').allMatches(html)
        .map((x) => int.tryParse(x.group(1) ?? '') ?? 1).toList();
    if (pages.isNotEmpty) {
      final max = pages.reduce((a, b) => a > b ? a : b);
      if (max > current) return max;
    }
    return 1;
  }

  /// 提取当前页 page 参数（输入框 value 或选中的 strong）。
  int? _pageParamFrom(String html) {
    final m = RegExp(r'name="custompage"[^>]*value="(\d+)"').firstMatch(html);
    if (m != null) return int.tryParse(m.group(1) ?? '');
    final strong = RegExp(r'<div class="pg[^"]*">\s*<strong>(\d+)</strong>').firstMatch(html);
    return strong != null ? int.tryParse(strong.group(1) ?? '') : null;
  }

  /// 解析用户资料。
  UserProfile parseProfile(String html) {
    final doc = html_parser.parse(html);
    final username = _clean(doc.querySelector('.userinfo .name, h2.name')?.text ?? '');
    final uid = _clean(doc.querySelector('.myinfo_list li')?.nextElementSibling?.text ?? '');
    String group = '', registered = '', lastVisit = '';
    for (final li in doc.querySelectorAll('.myinfo_list li')) {
      final label = _clean(li.text).replaceFirst(RegExp(r'\d.*$'), '').trim();
      final val = _clean(li.querySelector('span')?.text ?? '');
      if (label.contains('用户组')) group = val;
      if (label.contains('注册时间')) registered = val;
      if (label.contains('最后访问')) lastVisit = val;
    }
    int credits = 0, money = 0, contribution = 0;
    for (final li in doc.querySelectorAll('.user_box li')) {
      final text = _clean(li.text);
      final n = _num(li.querySelector('span')?.text);
      if (text.contains('积分')) credits = n;
      if (text.contains('金钱')) money = n;
      if (text.contains('贡献')) contribution = n;
    }
    // 签到状态：首页 signin-mbar（在 profile 页可能没有，返回空由 UI 处理）
    bool signedIn = false;
    String signInfo = '', signinPath = '';
    final signBar = doc.querySelector('#signin-mbar, .signin-mbar');
    if (signBar != null) {
      final status = _clean(signBar.querySelector('.signin-mbar-status')?.text ?? '');
      signedIn = status.contains('已签到') && !status.contains('未签到');
      signInfo = _clean(signBar.querySelector('.signin-mbar-meta')?.text ?? '');
      signinPath = signBar.querySelector('a')?.attributes['href'] ?? '';
    }
    return UserProfile(
      username: username, uid: uid, group: group,
      credits: credits, money: money, contribution: contribution,
      registered: registered, lastVisit: lastVisit,
      signedIn: signedIn, signInfo: signInfo, signinPath: signinPath,
    );
  }

  /// 从 Discuz 返回的页面/脚本里抠出提示语（showmessage / alert / 纯文本）。
  String parseDialogMessage(String html) {
    final text = _clean(html.replaceAll(RegExp(r'<[^>]+>'), ' '));
    for (final kw in ['余额不足', '积分不足', '金钱不足', '附件不存在', '未定义操作', '参数错误', '购买失败']) {
      final i = text.indexOf(kw);
      if (i >= 0) {
        final end = text.indexOf('。', i);
        var stop = end > i ? end + 1 : i + kw.length + 20;
        if (stop > text.length) stop = text.length;
        final seg = _clean(text.substring(i, stop));
        return seg.isEmpty ? kw : seg;
      }
    }
    // alert('xxx') 形式
    final re = RegExp(r'''alert\(['"]([^'"]+)['"]\)''');
    return re.firstMatch(html)?.group(1) ?? '';
  }

  /// 解析附件购买确认页：form#attachpayform 的隐藏字段 + 售价/余额。
  /// 返回 null 表示不是有效购买页（如"未定义操作"）。
  Map<String, String>? parseAttachPayForm(String html) {
    final doc = html_parser.parse(html);
    final form = doc.querySelector('form#attachpayform');
    if (form == null) return null;
    String val(String name) {
      final el = form.querySelector('input[name="$name"]');
      return (el?.attributes['value'] ?? '').replaceAll('&amp;', '&');
    }
    final action = (form.attributes['action'] ?? '').replaceAll('&amp;', '&');
    // 售价/余额：ul.post_box 里"售价(金钱)"/"购买后余额(金钱)"对应行的值
    String price = '', balance = '';
    for (final li in form.querySelectorAll('li.flex-box')) {
      final label = _clean(li.querySelector('.z')?.text ?? '');
      final value = _clean(li.querySelector('.flex-3')?.text ?? '');
      if (label.contains('售价')) price = value;
      if (label.contains('余额')) balance = value;
    }
    // 关键：站点的真实附件下载链接（aid 是 base64 复合串，带时效性）藏在
    // "购买并下载"按钮的 onclick → sessionStorage.sxsy_autodl.u 里。
    // 必须提取它；用纯数字 aid 拼的 URL 站点不认，会返回"该附件无法读取"。
    String downloadUrl = '';
    final autodlM = RegExp(
            r"""mod=attachment&(?:amp;)?aid=([A-Za-z0-9%]+={0,2})""")
        .firstMatch(html);
    if (autodlM != null) {
      downloadUrl =
          'forum.php?mod=attachment&aid=${autodlM.group(1)}&mobile=2';
    }
    return {
      'action': action,
      'formhash': val('formhash'),
      'referer': val('referer'),
      'aid': val('aid'),
      'price': price,
      'balance': balance,
      'downloadUrl': downloadUrl,
    };
  }

  /// 积分记录：div.home_credit_log > ul > li，每条两个 <p>：
  /// 第 1 个 p：span 操作名 + span(金钱 xi1/xg1 +/-N)；第 2 个 p：span.txt 说明 + span.mtime 时间。
  List<CreditLogItem> parseCreditLog(String html) {
    final doc = html_parser.parse(html);
    final result = <CreditLogItem>[];
    for (final li in doc.querySelectorAll('.home_credit_log li, .creditlog li')) {
      final ps = li.querySelectorAll('p');
      if (ps.isEmpty) continue;
      final p1 = ps[0];
      // 操作名：第一个 p 里的第一个 a（无 a 则取首个子 span 的文本）
      var action = _clean(p1.querySelector('a')?.text ?? '');
      if (action.isEmpty) {
        final spans = p1.querySelectorAll('span');
        for (final s in spans) {
          final t = _clean(s.text);
          if (t.isNotEmpty) {
            action = t;
            break;
          }
        }
      }
      // 变动：含 +N / -N 的 span（xi1 收入 / xg1 支出）
      var change = '';
      for (final s in p1.querySelectorAll('span')) {
        final t = _clean(s.text);
        if (RegExp(r'[+\-−]\s*\d').hasMatch(t)) {
          change = t;
          break;
        }
      }
      var detail = '';
      var time = '';
      if (ps.length > 1) {
        detail = _clean(ps[1].querySelector('.txt')?.text ?? '');
        time = _clean(ps[1].querySelector('.mtime')?.text ?? '');
      }
      if (action.isEmpty && change.isEmpty && detail.isEmpty) continue;
      result.add(CreditLogItem(
          action: action, change: change, detail: detail, time: time));
    }
    return result;
  }

  /// 站内私信：#pmlist > ul > li（imglist 通用结构）。
  List<PmItem> parsePmList(String html) {
    final doc = html_parser.parse(html);
    final result = <PmItem>[];
    for (final li in doc.querySelectorAll('#pmlist li, .imglist li')) {
      final a = li.querySelector('a[href]');
      final who = _clean(li.querySelector('.mtit .muser, .mmc, .mtit')?.text ?? '');
      final summary = _clean(li.querySelector('.mbody, .mtext')?.text ?? '');
      final time = _clean(li.querySelector('.mtime')?.text ?? '');
      if (who.isEmpty && summary.isEmpty) continue;
      result.add(PmItem(
        who: who,
        summary: summary,
        time: time,
        href: (a?.attributes['href'] ?? '').replaceAll('&amp;', '&'),
      ));
    }
    return result;
  }

  /// 系统提醒：#notice_ul > ul > li[notice]，p.mbody 正文，p.mtit span 时间。
  List<NoticeItem> parseNoticeList(String html) {
    final doc = html_parser.parse(html);
    final result = <NoticeItem>[];
    for (final li in doc.querySelectorAll('#notice_ul li, .notice-list li')) {
      final body = _clean(li.querySelector('.mbody')?.text ?? '');
      final time = _clean(li.querySelector('.mtit span')?.text ?? '');
      // 类型从 img alt 或 li 的 class 推断
      var type = _clean(li.querySelector('.mimg img')?.attributes['alt'] ?? '');
      if (type.isEmpty) type = '提醒';
      if (body.isEmpty) continue;
      result.add(NoticeItem(type: type, body: body, time: time));
    }
    return result;
  }

  /// 从首页解析签到信息（首页有 signin-mbar）。
  Map<String, String> parseSignIn(String html) {
    final doc = html_parser.parse(html);
    final signBar = doc.querySelector('#signin-mbar, .signin-mbar');
    if (signBar == null) return {};
    return {
      'status': _clean(signBar.querySelector('.signin-mbar-status')?.text ?? ''),
      'meta': _clean(signBar.querySelector('.signin-mbar-meta')?.text ?? ''),
      'path': signBar.querySelector('a')?.attributes['href'] ?? '',
    };
  }

  /// 签到插件页完整解析（2026-12-15 实测 sx_signin 插件）：
  /// - window.SIGNIN = {...} 提供 formhash / ajax / captchaUrl / signed / today
  /// - #signin-status-text / #signin-streak / #signin-total / #signin-today-count
  /// - table.signin-calendar span.signin-day[data-status][data-can-makeup][data-ymd]
  /// - .signin-tab-panel[data-panel=streak|total] 排行榜
  SignInInfo parseSignInPage(String html, ForumUrlResolver urls) {
    final doc = html_parser.parse(html);

    Map<String, dynamic> cfg = const <String, dynamic>{};
    final cfgMatch = RegExp(
            r'window\.SIGNIN\s*=\s*(\{.*?\});\s*</script>',
            dotAll: true)
        .firstMatch(html);
    if (cfgMatch != null) {
      try {
        cfg = jsonDecode(cfgMatch.group(1)!) as Map<String, dynamic>;
      } catch (_) {}
    }

    String absoluteOrRelative(String key) {
      final raw = (cfg[key] ?? '').toString();
      if (raw.isEmpty) return '';
      if (raw.startsWith('http')) return raw;
      return urls.relativePath(raw);
    }

    final statusText = _clean(doc.querySelector('#signin-status-text')?.text ??
        (cfg['statusUnsigned'] ?? '').toString());
    final cfgSigned = cfg['signed'] == 1 || cfg['signed'] == true;
    final signed = cfgSigned ||
        (statusText.contains('已签到') && !statusText.contains('未签到'));

    final days = <SignInDay>[];
    for (final el
        in doc.querySelectorAll('table.signin-calendar span.signin-day')) {
      final ymd = el.attributes['data-ymd'] ?? '';
      final status = el.attributes['data-status'] ?? '';
      final day = int.tryParse(_clean(el.text)) ?? 0;
      if (day <= 0) continue;
      days.add(SignInDay(
        day: day,
        ymd: ymd,
        status: status,
        canMakeup: el.attributes['data-can-makeup'] == '1',
      ));
    }

    List<SignInRank> ranksOf(String panel) {
      final out = <SignInRank>[];
      final node = doc.querySelector('.signin-tab-panel[data-panel="$panel"]');
      if (node == null) return out;
      for (final tr in node.querySelectorAll('table.signin-rank-table tbody tr')) {
        final tds = tr.querySelectorAll('td');
        if (tds.length < 3) continue;
        out.add(SignInRank(
          name: _clean(tds[1].text),
          value: _clean(tds[2].text),
        ));
      }
      return out;
    }

    return SignInInfo(
      signed: signed,
      streak: _num(doc.querySelector('#signin-streak')?.text),
      total: _num(doc.querySelector('#signin-total')?.text),
      today: int.tryParse((cfg['today'] ?? '').toString()) ?? 0,
      creditTitle: (cfg['creditTitle'] ?? '金钱').toString(),
      formhash: (cfg['formhash'] ?? '').toString(),
      ajaxPath: absoluteOrRelative('ajax'),
      captchaPath: absoluteOrRelative('captchaUrl').isEmpty
          ? 'plugin.php?id=sx_signin:captcha'
          : absoluteOrRelative('captchaUrl'),
      captchaRequired: cfg['captcha'] == 1 || cfg['captcha'] == true,
      statusText: statusText,
      creditMsg: _clean(doc.querySelector('#signin-credit-msg')?.text ?? ''),
      todayCount: _clean(doc.querySelector('#signin-today-count')?.text ?? ''),
      makeup: cfg['makeup'] == 1 || cfg['makeup'] == true,
      makeupCost: int.tryParse((cfg['makeupCost'] ?? '10').toString()) ?? 10,
      makeupUsed: int.tryParse((cfg['makeupUsed'] ?? '0').toString()) ?? 0,
      makeupLimit: int.tryParse((cfg['makeupLimit'] ?? '3').toString()) ?? 3,
      days: days,
      streakRanks: ranksOf('streak'),
      totalRanks: ranksOf('total'),
    );
  }
}
