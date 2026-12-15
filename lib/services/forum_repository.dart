// 仓储门面：编排 client + parser + url，UI 只消费这里（复用 south-plus-pro 设计）。
import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'login_service.dart';
import 'favorite_service.dart';
import 'history_service.dart';
import 'parsers/forum_parsers.dart';
import 'profile_cache_service.dart';
import 'reply_service.dart';
import 'sign_in_service.dart';

class ForumRepository {
  ForumRepository({ForumSite? site})
      : site = site ?? ForumSite.defaultSite,
        urls = ForumUrlResolver(site ?? ForumSite.defaultSite) {
    client = ForumClient(this.site);
    login = LoginService(client, urls);
    parsers = ForumParsers(urls);
    signIn = SignInService(client, urls);
    reply = ReplyService(client, urls);
  }

  final ForumSite site;
  final ForumUrlResolver urls;
  late final ForumClient client;
  late final LoginService login;
  late final ForumParsers parsers;
  late final SignInService signIn;
  late final ReplyService reply;

  FavoriteService get favorites => FavoriteService.instance;
  HistoryService get history => HistoryService.instance;
  ProfileCacheService get profileCache => ProfileCacheService.instance;

  Future<void> init() async {
    await client.restoreCookies();
    await Future.wait([
      favorites.init(),
      history.init(),
      reply.init(),
      profileCache.init(),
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
    final cleaned = detail.floors
        .map((f) => ThreadFloor(
              author: f.author,
              contentHtml: cleanContentHtml(f.contentHtml),
              floor: f.floor,
              time: f.time,
              pid: f.pid,
            ))
        .where((f) => f.contentHtml.trim().isNotEmpty)
        .toList();
    return ThreadDetail(
      title: detail.title,
      floors: cleaned,
      replyFormhash: detail.replyFormhash,
      replyPath: detail.replyPath,
      fid: detail.fid,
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

  /// 签到信息（首页 signin-mbar）
  Future<Map<String, String>> fetchSignInfo() async {
    final html = await client.get(urls.homePath());
    _checkLoginRequired(html);
    return parsers.parseSignIn(html);
  }

  Future<List<ForumThread>> search(String keyword) async =>
      (await searchWithTotal(keyword)).threads;

  Future<SearchResult> searchWithTotal(String keyword) async {
    final html = await client.get(urls.searchPath(keyword));
    _checkLoginRequired(html);
    return SearchResult(
      threads: parsers.parseThreadList(html),
      total: parsers.parseSearchTotal(html),
      keyword: keyword,
    );
  }

  void _checkLoginRequired(String html) {
    // Discuz 登录页的验证码字段是 JS 动态注入的，原始 HTML 里没有
    // name="seccodeverify"，不能用它判断。改用稳定的登录表单标记。
    final isLoginPage = html.contains('id="loginform"') ||
        (html.contains('member.php?mod=logging') &&
            html.contains('name="username"')) ||
        (html.contains('<title>') && html.contains('登录') &&
            html.contains('Discuz'));
    if (isLoginPage) {
      throw const ForumRequestException(
          ForumRequestKind.loginRequired, '登录状态已失效，请重新登录');
    }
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
