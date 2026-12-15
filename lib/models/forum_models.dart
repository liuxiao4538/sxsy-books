// 纯数据模型：无网络、无 UI，对应 south-plus-pro 的 models 层设计。

class ForumSite {
  const ForumSite({required this.host, required this.label});
  final String host;
  final String label;
  Uri get baseUri => Uri(scheme: 'https', host: host, path: '/');

  // 轮换域名时在这里增删即可，UI 的设置页直接读取。
  static const List<ForumSite> candidates = [
    ForumSite(host: 'sxsy33.com', label: '主站 sxsy33.com'),
    ForumSite(host: 'sxsy.org', label: '备用 sxsy.org'),
  ];
  static const defaultSite = ForumSite(host: 'sxsy33.com', label: '主站 sxsy33.com');
}

/// 登录挑战：从登录页解析出的动态字段 + 验证码图片字节。
class LoginChallenge {
  const LoginChallenge({
    required this.fields,
    required this.captchaBytes,
    required this.loginPath,
    this.captchaRequired = true,
    this.questions = const [],
    this.captchaHash,
    this.captchaModid,
  });
  final Map<String, String> fields; // formhash / loginhash / referer 等隐藏字段
  final List<int>? captchaBytes;
  final String loginPath; // 含 loginhash 的动态 action
  final bool captchaRequired;
  final List<SecurityQuestion> questions;
  // Discuz 动态验证码：seccodehash(idhash) + seccodemodid，提交登录时需带上
  final String? captchaHash;
  final String? captchaModid;
}

class SecurityQuestion {
  const SecurityQuestion({required this.id, required this.title});
  final String id;
  final String title;
}

class LoginResult {
  const LoginResult({required this.success, required this.message});
  final bool success;
  final String message;
}

class ForumCategory {
  const ForumCategory({required this.name, required this.fid, this.description = ''});
  final String name;
  final String fid;
  final String description;
}

class ForumThread {
  const ForumThread({
    required this.title,
    required this.tid,
    required this.url,
    this.author = '',
    this.replies = 0,
    this.views = 0,
    this.lastPost = '',
    this.isNew = false,
    this.time = '',
  });
  final String title;
  final String tid;
  final String url;
  final String author;
  final int replies;
  final int views;
  final String lastPost;
  final bool isNew;
  final String time;
}

class ThreadFloor {
  const ThreadFloor({
    required this.author,
    required this.contentHtml,
    required this.floor,
    required this.time,
    this.pid,
  });
  final String author;
  final String contentHtml;
  final int floor;
  final String time;
  final String? pid;
}

class ThreadDetail {
  const ThreadDetail({
    required this.title,
    required this.floors,
    this.replyFormhash = '',
    this.replyPath = '',
  });
  final String title;
  final List<ThreadFloor> floors;
  final String replyFormhash;
  final String replyPath;
}

/// 请求错误分类，对应 south-plus-pro 的 ForumRequestException。
enum ForumRequestKind { loginRequired, forbidden, rateLimited, network, unknown }

class ForumRequestException implements Exception {
  const ForumRequestException(this.kind, this.message);
  final ForumRequestKind kind;
  final String message;
  @override
  String toString() => message;
}
