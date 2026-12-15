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
    this.fid = '',
    this.attachment,
  });
  final String title;
  final List<ThreadFloor> floors;
  final String replyFormhash;
  final String replyPath;
  final String fid; // 回复提交需要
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

// ---------- v1.7.0 新增：签到 / 收藏 / 历史 / 回复 ----------

/// 签到日历中的一天
class SignInDay {
  const SignInDay({
    required this.day,
    required this.ymd,
    required this.status, // signed / missed / today / future
    required this.canMakeup,
  });
  final int day;
  final String ymd;
  final String status;
  final bool canMakeup;
}

/// 签到榜条目
class SignInRank {
  const SignInRank({required this.name, required this.value});
  final String name;
  final String value;
}

/// 签到插件页完整信息（plugin.php?id=sx_signin:index）
class SignInInfo {
  const SignInInfo({
    this.signed = false,
    this.streak = 0,
    this.total = 0,
    this.today = 0,
    this.creditTitle = '金钱',
    this.formhash = '',
    this.ajaxPath = '',
    this.captchaPath = 'plugin.php?id=sx_signin:captcha',
    this.captchaRequired = false,
    this.statusText = '',
    this.creditMsg = '',
    this.todayCount = '',
    this.makeup = false,
    this.makeupCost = 10,
    this.makeupUsed = 0,
    this.makeupLimit = 3,
    this.days = const [],
    this.streakRanks = const [],
    this.totalRanks = const [],
  });
  final bool signed;
  final int streak;
  final int total;
  final int today;
  final String creditTitle;
  final String formhash;
  final String ajaxPath;
  final String captchaPath;
  final bool captchaRequired;
  final String statusText;
  final String creditMsg;
  final String todayCount;
  final bool makeup;
  final int makeupCost;
  final int makeupUsed;
  final int makeupLimit;
  final List<SignInDay> days;
  final List<SignInRank> streakRanks;
  final List<SignInRank> totalRanks;

  /// 今日日期 ymd（20261215 形式）
  String get todayYmd => today > 0 ? today.toString() : '';

  /// 今日是否已签到（插件 JSON 与日历双重判定）
  bool get isSignedToday {
    if (signed) return true;
    if (todayYmd.isEmpty) return false;
    return days.any((d) => d.ymd == todayYmd && d.status == 'signed');
  }

  SignInInfo copyWith({
    bool? signed,
    int? streak,
    int? total,
    String? statusText,
    String? creditMsg,
  }) =>
      SignInInfo(
        signed: signed ?? this.signed,
        streak: streak ?? this.streak,
        total: total ?? this.total,
        today: today,
        creditTitle: creditTitle,
        formhash: formhash,
        ajaxPath: ajaxPath,
        captchaPath: captchaPath,
        captchaRequired: captchaRequired,
        statusText: statusText ?? this.statusText,
        creditMsg: creditMsg ?? this.creditMsg,
        todayCount: todayCount,
        makeup: makeup,
        makeupCost: makeupCost,
        makeupUsed: makeupUsed,
        makeupLimit: makeupLimit,
        days: days,
        streakRanks: streakRanks,
        totalRanks: totalRanks,
      );
}

/// 签到提交结果
class SignInResult {
  const SignInResult({
    required this.success,
    required this.message,
    this.credit,
    this.streak,
    this.total,
  });
  final bool success;
  final String message;
  final String? credit;
  final int? streak;
  final int? total;
}

/// 收藏条目：帖子详情收藏按钮与底部"收藏"tab 共用同一份数据
class FavoriteItem {
  const FavoriteItem({
    required this.tid,
    required this.title,
    required this.url,
    this.forumName = '',
    required this.addedAt,
  });
  final String tid;
  final String title;
  final String url;
  final String forumName;
  final int addedAt; // millisecondsSinceEpoch

  Map<String, dynamic> toJson() => {
        'tid': tid,
        'title': title,
        'url': url,
        'forumName': forumName,
        'addedAt': addedAt,
      };
  factory FavoriteItem.fromJson(Map<String, dynamic> j) => FavoriteItem(
        tid: (j['tid'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        url: (j['url'] ?? '').toString(),
        forumName: (j['forumName'] ?? '').toString(),
        addedAt: (j['addedAt'] is int)
            ? j['addedAt'] as int
            : int.tryParse('${j['addedAt']}') ?? 0,
      );
}

/// 浏览历史条目：仅记录手机端真正打开过的帖子
class HistoryItem {
  const HistoryItem({
    required this.tid,
    required this.title,
    required this.url,
    this.forumName = '',
    required this.visitedAt,
  });
  final String tid;
  final String title;
  final String url;
  final String forumName;
  final int visitedAt;

  Map<String, dynamic> toJson() => {
        'tid': tid,
        'title': title,
        'url': url,
        'forumName': forumName,
        'visitedAt': visitedAt,
      };
  factory HistoryItem.fromJson(Map<String, dynamic> j) => HistoryItem(
        tid: (j['tid'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        url: (j['url'] ?? '').toString(),
        forumName: (j['forumName'] ?? '').toString(),
        visitedAt: (j['visitedAt'] is int)
            ? j['visitedAt'] as int
            : int.tryParse('${j['visitedAt']}') ?? 0,
      );
}

/// 我的回复条目：APP 内回复后本地留档（时间戳先记录，UI 后续再展示）
class ReplyItem {
  const ReplyItem({
    required this.tid,
    required this.threadTitle,
    required this.content,
    required this.repliedAt,
    this.pid = '',
    this.synced = false,
  });
  final String tid;
  final String threadTitle;
  final String content;
  final int repliedAt;
  final String pid;
  final bool synced;

  Map<String, dynamic> toJson() => {
        'tid': tid,
        'threadTitle': threadTitle,
        'content': content,
        'repliedAt': repliedAt,
        'pid': pid,
        'synced': synced,
      };
  factory ReplyItem.fromJson(Map<String, dynamic> j) => ReplyItem(
        tid: (j['tid'] ?? '').toString(),
        threadTitle: (j['threadTitle'] ?? '').toString(),
        content: (j['content'] ?? '').toString(),
        repliedAt: (j['repliedAt'] is int)
            ? j['repliedAt'] as int
            : int.tryParse('${j['repliedAt']}') ?? 0,
        pid: (j['pid'] ?? '').toString(),
        synced: j['synced'] == true,
      );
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
