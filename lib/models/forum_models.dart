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
  const ForumCategory({required this.name, required this.fid, this.description = '', this.groupName = ''});
  final String name;
  final String fid;
  final String description;
  final String groupName; // 所属分区（综合区/小说区/图片区/视频区/站务区）
}

/// 首页四栏（最新主题/最新回复/论坛热帖/精华帖子）
class HomeFeed {
  const HomeFeed({required this.title, required this.threads});
  final String title;
  final List<ForumThread> threads;
}

/// 分区（含其下版块）
class ForumGroup {
  const ForumGroup({required this.name, required this.categories});
  final String name;
  final List<ForumCategory> categories;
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
    this.forumName = '',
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
  final String forumName; // 板块名（搜索结果显示）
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
    this.attachment,
  });
  final String title;
  final List<ThreadFloor> floors;
  final String replyFormhash;
  final String replyPath;
  final ThreadAttachment? attachment;
}

/// 帖子附件（小说资源帖的 txt 下载）
class ThreadAttachment {
  const ThreadAttachment({
    required this.name,
    required this.path,
    this.size = '',
    this.downloads = '',
  });
  final String name;
  final String path;
  final String size;
  final String downloads;
}

/// 用户资料（我的页）
class UserProfile {
  const UserProfile({
    this.username = '',
    this.uid = '',
    this.group = '',
    this.credits = 0,
    this.money = 0,
    this.contribution = 0,
    this.registered = '',
    this.lastVisit = '',
    this.signedIn = false,
    this.signinPath = '',
    this.signInfo = '',
  });
  final String username;
  final String uid;
  final String group;
  final int credits;
  final int money;
  final int contribution;
  final String registered;
  final String lastVisit;
  final bool signedIn;
  final String signinPath;
  final String signInfo;
}

/// 搜索结果（含统计信息）
class SearchResult {
  const SearchResult({required this.threads, this.total = 0, this.keyword = ''});
  final List<ForumThread> threads;
  final int total;
  final String keyword;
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
