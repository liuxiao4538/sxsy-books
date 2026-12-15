// URL → 语义目标分类器：整个逆向体系的枢纽（复用 south-plus-pro 的核心设计）。
import '../models/forum_models.dart';

class ForumUrlResolver {
  ForumUrlResolver(this.site);
  final ForumSite site;

  static final _threadStatic = RegExp(r'thread-(\d+)-(\d+)-(\d+)\.html');
  static final _fidPattern = RegExp(r'fid[-=](\d+)');
  static final _uidPattern = RegExp(r'(?:uid|space-uid)-(\d+)');

  bool isForumUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return false;
    if (uri.hasScheme && !['http', 'https'].contains(uri.scheme)) return false;
    final host = uri.host.isEmpty ? site.host : uri.host;
    return host == site.host || host.endsWith('.${site.host}');
  }

  Uri get baseUri => site.baseUri;

  String absoluteUrl(String href) {
    if (href.isEmpty) return '';
    final uri = Uri.tryParse(href);
    if (uri == null) return href;
    return uri.hasScheme ? uri.toString() : baseUri.resolve(href).toString();
  }

  String relativePath(String url) {
    final uri = Uri.tryParse(absoluteUrl(url));
    if (uri == null) return url;
    return '${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
  }

  bool isThreadHref(String href) =>
      _threadStatic.hasMatch(href) ||
      href.contains('mod=viewthread') ||
      href.contains('read.php');

  bool isBoardHref(String href) =>
      href.contains('mod=forumdisplay') || href.contains('forumdisplay.php');

  bool isUserHref(String href) =>
      href.contains('mod=space') || _uidPattern.hasMatch(href);

  String? tidFromHref(String href) {
    final m = _threadStatic.firstMatch(href);
    if (m != null) return m.group(1);
    final uri = Uri.tryParse(absoluteUrl(href));
    return uri?.queryParameters['tid'];
  }

  String? fidFromHref(String href) => _fidPattern.firstMatch(href)?.group(1);

  String? uidFromHref(String href) {
    final m = _uidPattern.firstMatch(href);
    if (m != null) return m.group(1);
    final uri = Uri.tryParse(absoluteUrl(href));
    return uri?.queryParameters['uid'];
  }

  String threadDetailPath(String url, {int page = 1}) {
    final tid = tidFromHref(url);
    if (tid == null) return relativePath(url);
    // 伪静态：thread-{tid}-{page}-1.html
    return 'thread-$tid-$page-1.html';
  }

  String boardPath(String fid, {int page = 1}) =>
      'forum.php?mod=forumdisplay&fid=$fid&page=$page';

  /// 发帖表单：站点用 mobile=no 的 PC 触屏模板，mobile=2 会 302 到 mobile=no。
  String newThreadPath(String fid) =>
      'forum.php?mod=post&action=newthread&fid=$fid&extra=&mobile=no';

  String searchPath(String keyword) =>
      'search.php?mod=forum&searchsubmit=yes&srchtxt=${Uri.encodeComponent(keyword)}';

  /// 搜索第 2 页起用 searchid（Discuz 机制），不需要 srchtxt。
  String searchPagePath(String searchId, int page) =>
      'search.php?mod=forum&searchid=$searchId&orderby=dateline'
      '&ascdesc=desc&searchsubmit=yes&mobile=2&page=$page';

  /// 帖子详情某页：优先用查询参数（与站点真实分页链接一致）。
  String threadPagePath(String url, int page) {
    final tid = tidFromHref(url);
    if (tid == null) return relativePath(url);
    return 'forum.php?mod=viewthread&tid=$tid&extra=&page=$page&mobile=2';
  }

  String captchaPath(String update, String idhash) =>
      'misc.php?mod=seccode&update=$update&idhash=$idhash';

  String homePath() => 'forum.php';

  /// 个人中心-积分记录
  String creditLogPath() =>
      'home.php?mod=spacecp&ac=credit&op=log&mobile=2';

  /// 个人中心-站内消息
  String pmPath() => 'home.php?mod=space&do=pm&mobile=2';

  /// 个人中心-提醒
  String noticePath() => 'home.php?mod=space&do=notice&mobile=2';

  /// 个人中心-我的主题
  String myThreadsPath(String uid) =>
      'home.php?mod=space&uid=$uid&do=thread&view=me&mobile=2';
}
