// 仓储门面：编排 client + parser + url，UI 只消费这里（复用 south-plus-pro 设计）。
import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'login_service.dart';
import 'favorite_service.dart';
import 'history_service.dart';
import 'parsers/forum_parsers.dart';
import 'profile_cache_service.dart';
import 'purchased_attachment_service.dart';
import 'reply_service.dart';
import 'reply_draft_service.dart';
import 'post_service.dart';
import 'settings_prefs_service.dart';
import 'sign_in_service.dart';
import 'site_settings_service.dart';
import 'thread_note_service.dart';

class ForumRepository {
  ForumRepository({ForumSite? site})
      : site = site ?? ForumSite.defaultSite,
        urls = ForumUrlResolver(site ?? ForumSite.defaultSite) {
    client = ForumClient(this.site);
    login = LoginService(client, urls);
    parsers = ForumParsers(urls);
    signIn = SignInService(client, urls);
    reply = ReplyService(client, urls);
    post = PostService(client, urls);
  }

  final ForumSite site;
  final ForumUrlResolver urls;
  late final ForumClient client;
  late final LoginService login;
  late final ForumParsers parsers;
  late final SignInService signIn;
  late final ReplyService reply;
  late final PostService post;

  FavoriteService get favorites => FavoriteService.instance;
  HistoryService get history => HistoryService.instance;
  ProfileCacheService get profileCache => ProfileCacheService.instance;
  PurchasedAttachmentService get purchased => PurchasedAttachmentService.instance;
  SettingsPrefsService get prefs => SettingsPrefsService.instance;
  SiteSettingsService get siteSettings => SiteSettingsService.instance;
  ThreadNoteService get notes => ThreadNoteService.instance;
  ReplyDraftService get replyDrafts => ReplyDraftService.instance;

  Future<void> init() async {
    await client.restoreCookies();
    await Future.wait([
      favorites.init(),
      history.init(),
      reply.init(),
      profileCache.init(),
      purchased.init(),
      prefs.init(),
      siteSettings.init(),
      notes.init(),
      replyDrafts.init(),
    ]);
  }

  // ---------- 内容屏蔽（广告过滤） ----------
  static const _adKeywords = [
    '加料', '微信', 'QQ群', 'qq群', '联系电话', '代发', '广告', '推广', '菠菜',
    '彩票', '赌场', '开户', '私彩', '日结', '兼职刷单', '加我', 'vx:', '威信',
  ];
  bool _isAdText(String text) =>
      _adKeywords.any((k) => text.contains(k));

  /// 清洗正文 HTML：移除广告块，但保留 <img>/<br>/<p> 以还原原文排版。
  String cleanContentHtml(String html) {
    final plain = html.replaceAll(RegExp(r'<[^>]+>'), ' ');
    // 整段都是广告才丢弃（短文本命中关键词）
    if (_isAdText(plain) && _cleanLen(plain) < 120) return '';
    var out = html;
    // 移除含广告关键词的独立 <p>/<div> 块
    out = out.replaceAllMapped(RegExp(r'<(p|div)[^>]*>[\s\S]*?</\1>', caseSensitive: false), (m) {
      final t = m.group(0)!.replaceAll(RegExp(r'<[^>]+>'), ' ');
      return _isAdText(t) ? '' : m.group(0)!;
    });
    // 移除站外推广 <a>（保留文字）
    out = out.replaceAllMapped(RegExp(r'<a[^>]+href="[^"]*(?:go\.php|tangxin|huangguo)[^"]*"[^>]*>([\s\S]*?)</a>', caseSensitive: false),
        (m) => m.group(1) ?? '');
    return out.trim();
  }

  int _cleanLen(String s) => s.replaceAll(RegExp(r'\s'), '').length;

  // ---------- 数据用例 ----------
  Future<List<ForumCategory>> fetchCategories() async {
    final html = await client.get(urls.homePath());
    _checkLoginRequired(html);
    return parsers.parseCategories(html);
  }

  Future<List<ForumThread>> fetchThreads(String fid, {int page = 1}) async {
    final html = await client.get(urls.boardPath(fid, page: page));
    _checkLoginRequired(html);
    return parsers.parseThreadList(html);
  }

  Future<ThreadDetail> fetchThread(String url) async {
    final html = await client.get(urls.relativePath(url));
    _checkLoginRequired(html);
    final detail = parsers.parseThreadDetail(html, '');
    final totalPages = detail.totalPages;

    // 加载全部楼层：Discuz 每页 10 楼，逐页抓取并按 pid 去重。
    final seen = <String>{};
    final allFloors = <ThreadFloor>[...detail.floors];
    for (final f in allFloors) {
      if (f.pid != null) seen.add(f.pid!);
    }
    for (var page = 2; page <= totalPages && page <= 50; page++) {
      try {
        final pageHtml = await client.get(urls.threadPagePath(url, page),
            referer: client.uri(urls.relativePath(url)).toString());
        final pageDetail = parsers.parseThreadDetail(pageHtml, detail.title);
        for (final f in pageDetail.floors) {
          final key = f.pid ?? '${page}_${f.floor}_${f.author}';
          if (seen.add(key)) allFloors.add(f);
        }
      } catch (_) {
        // 单页失败不影响已加载楼层，继续下一页。
      }
    }

    final cleaned = allFloors
        .map((f) => ThreadFloor(
              author: f.author,
              contentHtml: cleanContentHtml(f.contentHtml),
              floor: f.floor,
              time: f.time,
              pid: f.pid,
              quoteText: f.quoteText,
            ))
        .where((f) => f.contentHtml.trim().isNotEmpty)
        .toList();
    // 重排楼层号，避免翻页后从 1 重新计数。
    for (var i = 0; i < cleaned.length; i++) {
      cleaned[i] = ThreadFloor(
        author: cleaned[i].author,
        contentHtml: cleaned[i].contentHtml,
        floor: i + 1,
        time: cleaned[i].time,
        pid: cleaned[i].pid,
        quoteText: cleaned[i].quoteText,
      );
    }
    return ThreadDetail(
      title: detail.title,
      floors: cleaned,
      replyFormhash: detail.replyFormhash,
      replyPath: detail.replyPath,
      fid: detail.fid,
      totalPages: totalPages,
      currentPage: detail.currentPage,
      attachment: detail.attachment,
    );
  }

  /// 首页四栏
  Future<List<HomeFeed>> fetchHomeFeeds() async {
    final html = await client.get(urls.homePath());
    _checkLoginRequired(html);
    return parsers.parseHomeFeeds(html);
  }

  /// 首页分区分组
  Future<List<ForumGroup>> fetchGroups() async {
    final html = await client.get(urls.homePath());
    _checkLoginRequired(html);
    return parsers.parseGroups(html);
  }

  /// 用户资料
  Future<UserProfile> fetchProfile({String? uid}) async {
    final u = uid ?? client.currentUid ?? '';
    final html = await client.get(
        'home.php?mod=space&uid=$u&do=profile&mycenter=1&mobile=2');
    _checkLoginRequired(html);
    final profile = parsers.parseProfile(html);
    if (profile.username.isNotEmpty) await profileCache.save(profile);
    return profile;
  }

  /// 用浏览器复制的 Cookie 请求头登录：导入会话 → 抓个人中心验证。
  /// 成功时返回解析出的用户名；失败抛出 ForumRequestException。
  Future<String> loginWithCookie(String cookieHeader) async {
    await client.importCookieHeader(cookieHeader);
    // 抓个人中心：若 Cookie 无效，站点会跳登录页，_checkLoginRequired 会抛 loginRequired
    final profile = await fetchProfile();
    if (profile.username.isEmpty) {
      throw const ForumRequestException(
          ForumRequestKind.loginRequired, 'Cookie 无效或未登录，请重新复制');
    }
    return profile.username;
  }

  /// 签到信息（首页 signin-mbar）
  Future<Map<String, String>> fetchSignInfo() async {
    final html = await client.get(urls.homePath());
    _checkLoginRequired(html);
    return parsers.parseSignIn(html);
  }

  Future<List<ForumThread>> search(String keyword) async =>
      (await searchWithTotal(keyword)).threads;

  Future<SearchResult> searchWithTotal(String keyword,
      {int page = 1, String searchId = ''}) async {
    // Discuz 搜索：第1页用 srchtxt 生成 searchid，第2页起用 searchid 翻页。
    final path = (page > 1 && searchId.isNotEmpty)
        ? urls.searchPagePath(searchId, page)
        : urls.searchPath(keyword);
    final html = await client.get(path);
    _checkLoginRequired(html);
    final meta = parsers.parseSearchPages(html);
    return SearchResult(
      threads: parsers.parseThreadList(html),
      total: parsers.parseSearchTotal(html),
      keyword: keyword,
      totalPages: meta.totalPages,
      // 站点第2页起分页块可能无 <strong> 当前页标记，直接以请求页为准。
      currentPage: page,
      searchId: meta.searchId.isNotEmpty ? meta.searchId : searchId,
    );
  }

  void _checkLoginRequired(String html) {
    // Discuz 登录页的验证码字段是 JS 动态注入的，原始 HTML 里没有
    // name="seccodeverify"，不能用它判断。改用稳定的登录表单标记。
    // 注意：不能用"标题含登录+Discuz"这类宽泛判断——资料页含"退出登录"字样会误杀。
    // 只认登录表单的真实结构特征。
    final isLoginPage = html.contains('id="loginform"') ||
        (html.contains('member.php?mod=logging') &&
            html.contains('name="username"'));
    if (isLoginPage) {
      throw const ForumRequestException(
          ForumRequestKind.loginRequired, '登录状态已失效，请重新登录');
    }
  }

  // ---------- 附件下载 ----------
  /// 判定附件是否已购买：站点 DOM 判定（purchased）或本地已购记录（按数字 aid）。
  bool isAttachmentPurchased(ThreadAttachment attachment) =>
      attachment.purchased ||
      purchased.contains(attachment.aid) ||
      (attachment.path.contains('mod=attachment') &&
          !attachment.path.contains('attachpay') &&
          attachment.aid.isNotEmpty);

  /// 下载免费/已购附件到内存（带登录 Cookie），返回 (字节, content-type, 建议文件名)。
  /// 已购附件的 base64 复合 aid 带时效；若缓存链接失效，重抓帖子页拿最新直链重试。
  Future<(List<int>, String, String)> downloadAttachment(
    ThreadAttachment attachment, {
    String tid = '',
  }) async {
    String path = attachment.path;
    // 若手上只有 attachpay 链接，尝试还原成 attachment 下载链接（已购附件可直接下）
    if (path.contains('action=attachpay') && attachment.aid.isNotEmpty) {
      path = 'forum.php?mod=attachment&aid=${attachment.aid}&mobile=2';
    }
    final effTid = tid.isNotEmpty ? tid : attachment.tid;
    final referer = client.uri(urls.homePath()).toString();
    try {
      final (bytes, ctype) = await client.downloadBytes(path, referer: referer);
      return (bytes, ctype, attachment.name);
    } on ForumRequestException {
      // 已购附件 stale 兜底：重抓帖子页获取最新的 base64 直链再试一次。
      if (effTid.isEmpty || !isAttachmentPurchased(attachment)) rethrow;
      final freshHtml =
          await client.get('forum.php?mod=viewthread&tid=$effTid&mobile=2');
      final fresh = parsers.parseThreadDetail(freshHtml, '');
      final freshAtt = fresh.attachment;
      final freshPath = freshAtt?.path ?? '';
      if (freshPath.isEmpty ||
          freshPath == path ||
          !freshPath.contains('mod=attachment')) {
        rethrow;
      }
      final (bytes, ctype) = await client.downloadBytes(freshPath, referer: referer);
      return (bytes, ctype, attachment.name);
    }
  }

  /// 付费附件的购买页地址（保留：供"在浏览器购买"备用入口）。
  String purchaseUrl(ThreadAttachment attachment) {
    if (attachment.path.contains('action=attachpay')) return attachment.path;
    return 'forum.php?mod=misc&action=attachpay&aid=${attachment.aid}'
        '&tid=${attachment.tid}&mobile=2';
  }

  /// 读取付费附件的购买确认信息（售价/余额/表单字段），供 UI 二次确认展示。
  /// 返回 {action, formhash, referer, aid, price, balance}。
  Future<Map<String, String>> fetchAttachPayInfo(
      ThreadAttachment attachment, {String tid = ''}) async {
    final effTid = tid.isNotEmpty ? tid : attachment.tid;
    // 必须带 autodl=1：站点只在"购买并下载"模式下，把真实下载链接
    // （base64 复合 aid）注入到按钮 onclick 的 sessionStorage 里，供提取。
    final path = 'forum.php?mod=misc&action=attachpay&aid=${attachment.aid}'
        '&tid=$effTid&autodl=1&mobile=2';
    final html = await client.get(path,
        referer: client.uri(urls.threadDetailPath(
                'forum.php?mod=viewthread&tid=$effTid')).toString());
    _checkLoginRequired(html);
    final info = parsers.parseAttachPayForm(html);
    if (info == null) {
      throw const ForumRequestException(
          ForumRequestKind.network, '无法读取购买页，请确认已登录');
    }
    return info;
  }

  /// 在 APP 内完成购买并下载。
  /// 步骤：POST 购买表单（paysubmit=true, autodl=1）→ 校验成功 → GET attachment 拿二进制。
  /// 返回 (字节, content-type, 文件名)。购买会真实扣费，调用方必须先二次确认。
  Future<(List<int>, String, String)> purchaseAndDownload(
    ThreadAttachment attachment,
    Map<String, String> info, {
    String tid = '',
  }) async {
    final effTid = tid.isNotEmpty ? tid : attachment.tid;
    final action = info['action'] ??
        'forum.php?mod=misc&action=attachpay&tid=$effTid';
    final fields = <String, String>{
      'formhash': info['formhash'] ?? '',
      'referer': info['referer'] ?? '',
      'aid': (info['aid'] ?? attachment.aid).isEmpty
          ? attachment.aid
          : info['aid']!,
      'paysubmit': 'true',
      'autodl': '1',
      'submit': '购买附件',
    };
    // 购买提交（Discuz 成功返回 dialog 脚本，失败返回错误文本）
    final result = await client.post(action, fields,
        referer: info['referer']);
    _checkLoginRequired(result);
    // 判定：错误页通常含这些提示；有则抛错，避免继续尝试下载造成困惑
    if (result.contains('余额不足') ||
        result.contains('积分不足') ||
        result.contains('金钱不足') ||
        result.contains('附件不存在') ||
        result.contains('未定义操作') ||
        result.contains('参数错误') ||
        result.contains('购买失败')) {
      final msg = parsers.parseDialogMessage(result);
      throw ForumRequestException(ForumRequestKind.forbidden,
          msg.isEmpty ? '购买失败，可能余额不足或附件无效' : msg);
    }
    // POST 通过即已扣费购买成功：先落本地已购记录，避免下载失败时二次扣费。
    final paidAid = (info['aid'] ?? attachment.aid).trim();
    if (paidAid.isNotEmpty) await purchased.markPurchased(paidAid);
    // 已购买：优先用购买页提供的真实下载链接（base64 复合 aid，带时效性）。
    // 站点只认这个复合 aid，纯数字 aid 会返回"该附件无法读取"HTML。
    // 兜底顺序：购买页 downloadUrl → 帖子页自带 path（已购时是 base64 链接）→ 纯数字 aid
    var dlPath = (info['downloadUrl'] ?? '').trim();
    if (dlPath.isEmpty && attachment.path.contains('mod=attachment')) {
      dlPath = attachment.path;
    }
    if (dlPath.isEmpty) {
      dlPath = 'forum.php?mod=attachment&aid=${attachment.aid}&mobile=2';
    }
    try {
      final (bytes, ctype) =
          await client.downloadBytes(dlPath, referer: info['referer']);
      return (bytes, ctype, attachment.name);
    } on ForumRequestException {
      // 购买刚完成，购买页里的 base64 aid（带时间戳）可能已过期。
      // 重抓帖子页——已购后帖子页会给出最新的 base64 下载链接，再试一次。
      if (effTid.isEmpty) rethrow;
      try {
        final freshHtml = await client.get(
            'forum.php?mod=viewthread&tid=$effTid&mobile=2');
        final fresh = parsers.parseThreadDetail(freshHtml, '');
        final freshPath = fresh.attachment?.path ?? '';
        if (freshPath.contains('mod=attachment') &&
            freshPath != dlPath) {
          final (bytes, ctype) = await client.downloadBytes(freshPath,
              referer: info['referer']);
          return (bytes, ctype, attachment.name);
        }
      } catch (_) {}
      rethrow;
    }
  }

  // ---------- 消息中心 ----------
  Future<List<CreditLogItem>> fetchCreditLog() async {
    final html = await client.get(urls.creditLogPath());
    _checkLoginRequired(html);
    return parsers.parseCreditLog(html);
  }

  Future<List<PmItem>> fetchPmList() async {
    final html = await client.get(urls.pmPath());
    _checkLoginRequired(html);
    return parsers.parsePmList(html);
  }

  Future<List<NoticeItem>> fetchNoticeList() async {
    final html = await client.get(urls.noticePath());
    _checkLoginRequired(html);
    return parsers.parseNoticeList(html);
  }

  /// 我的主题：按当前登录 uid 抓个人中心发帖列表。
  Future<List<ForumThread>> fetchMyThreads() async {
    final uid = client.currentUid ?? '';
    final html = await client.get(urls.myThreadsPath(uid));
    _checkLoginRequired(html);
    return parsers.parseThreadList(html);
  }

  // ---------- 签到 ----------
  Future<SignInInfo> fetchSignInInfo() => signIn.fetchInfo();
  Future<List<int>> fetchSignInCaptcha(SignInInfo info) =>
      signIn.fetchCaptcha(info);
  Future<SignInResult> submitSignIn(SignInInfo info, String seccode) =>
      signIn.submit(info, seccode);
  Future<SignInResult> makeupSignIn(SignInInfo info, String ymd) =>
      signIn.makeup(info, ymd);

  /// 打开帖子详情时调用：仅手机端真正打开的帖子写入浏览历史。
  Future<void> recordHistory({
    required String tid,
    required String title,
    required String url,
    String forumName = '',
  }) async {
    if (tid.isEmpty) return;
    await history.add(HistoryItem(
      tid: tid,
      title: title,
      url: url,
      forumName: forumName,
      visitedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> logout() => client.clearSession();
}
