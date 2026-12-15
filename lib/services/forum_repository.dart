// 仓储门面：编排 client + parser + url，UI 只消费这里（复用 south-plus-pro 设计）。
import '../models/forum_models.dart';
import 'forum_client.dart';
import 'forum_url_resolver.dart';
import 'login_service.dart';
import 'parsers/forum_parsers.dart';

class ForumRepository {
  ForumRepository({ForumSite? site})
      : site = site ?? ForumSite.defaultSite,
        urls = ForumUrlResolver(site ?? ForumSite.defaultSite) {
    client = ForumClient(this.site);
    login = LoginService(client, urls);
    parsers = ForumParsers(urls);
  }

  final ForumSite site;
  final ForumUrlResolver urls;
  late final ForumClient client;
  late final LoginService login;
  late final ForumParsers parsers;

  Future<void> init() => client.restoreCookies();

  // ---------- 内容屏蔽（广告过滤） ----------
  static const _adKeywords = [
    '加料', '微信', 'QQ群', 'qq群', '联系电话', '代发', '广告', '推广', '菠菜',
    '彩票', '赌场', '开户', '私彩', '日结', '兼职刷单', '加我', 'vx:', '威信',
  ];
  bool _isAdText(String text) =>
      _adKeywords.any((k) => text.contains(k));

  /// 清洗正文 HTML：移除明显的广告块与站外推广链接。
  String cleanContentHtml(String html) {
    final buffer = StringBuffer();
    final textOnly = html.replaceAll(RegExp(r'<[^>]+>'), ' ');
    if (_isAdText(textOnly) && textOnly.length < 120) return '';
    // 过滤含广告关键词的整段（按 <p>/<div>/<br> 粗切）
    for (final block in html.split(RegExp(r'</?(?:p|div|br)[^>]*>'))) {
      final plain = block.replaceAll(RegExp(r'<[^>]+>'), ' ').trim();
      if (plain.isEmpty || _isAdText(plain)) continue;
      buffer.writeln(plain);
    }
    return buffer.toString();
  }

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
    // 应用广告过滤
    final cleaned = detail.floors
        .map((f) => ThreadFloor(
              author: f.author,
              contentHtml: cleanContentHtml(f.contentHtml),
              floor: f.floor,
              time: f.time,
            ))
        .where((f) => f.contentHtml.trim().isNotEmpty)
        .toList();
    return ThreadDetail(
      title: detail.title,
      floors: cleaned,
      replyFormhash: detail.replyFormhash,
      replyPath: detail.replyPath,
    );
  }

  Future<List<ForumThread>> search(String keyword) async {
    final html = await client.get(urls.searchPath(keyword));
    _checkLoginRequired(html);
    return parsers.parseThreadList(html);
  }

  void _checkLoginRequired(String html) {
    if (html.contains('name="seccodeverify"') &&
        html.contains('member.php?mod=logging')) {
      throw const ForumRequestException(
          ForumRequestKind.loginRequired, '登录状态已失效，请重新登录');
    }
  }

  Future<void> logout() => client.clearSession();
}
