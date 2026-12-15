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

/// 回复挑战：从回复表单解析出的动态字段 + 可选验证码。
/// Discuz 对短时间连续发帖/部分用户组强制要求回复验证码（同登录验证码机制）。
class ReplyChallenge {
  const ReplyChallenge({
    required this.fields,
    required this.actionPath,
    this.captchaBytes,
    this.captchaRequired = false,
    this.captchaHash,
    this.captchaModid,
  });
  final Map<String, String> fields; // formhash / posttime / 其他 hidden
  final String actionPath; // 提交 action（相对路径）
  final List<int>? captchaBytes; // 验证码 PNG 字节
  final bool captchaRequired;
  final String? captchaHash; // seccodehash = idhash
  final String? captchaModid; // seccodemodid，如 forum::post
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
    this.quoteText = '',
  });
  final String author;
  final String contentHtml;
  final int floor;
  final String time;
  final String? pid;
  /// 楼层引用的上层内容（来自 div.quote blockquote），单独展示避免与正文重复。
  final String quoteText;
}

class ThreadDetail {
  const ThreadDetail({
    required this.title,
    required this.floors,
    this.replyFormhash = '',
    this.replyPath = '',
    this.fid = '',
    this.totalPages = 1,
    this.currentPage = 1,
    this.attachment,
  });
  final String title;
  final List<ThreadFloor> floors;
  final String replyFormhash;
  final String replyPath;
  final String fid; // 回复提交需要
  final int totalPages; // 帖子总页数（Discuz 每页 10 楼）
  final int currentPage; // 当前页
  final ThreadAttachment? attachment;
}

/// 帖子附件（小说资源帖的 txt/epub 下载）
class ThreadAttachment {
  const ThreadAttachment({
    required this.name,
    required this.path,
    this.size = '',
    this.downloads = '',
    this.paid = false,
    this.purchased = false,
    this.price = '',
    this.tid = '',
    this.aid = '',
  });
  final String name;
  final String path;
  final String size;
  final String downloads;
  final bool paid; // 是否需要金钱/积分购买
  final bool purchased; // 付费附件是否已购买（站点已给直链，无需再次购买）
  final String price; // 如 "1 金钱"
  final String tid;
  final String aid;
}

/// 帖子备注与标签（本地）
class ThreadNote {
  const ThreadNote({
    required this.tid,
    required this.title,
    this.tags = const [],
    this.note = '',
    required this.addedAt,
  });
  final String tid;
  final String title;
  final List<String> tags;
  final String note;
  final int addedAt;

  Map<String, dynamic> toJson() => {
        'tid': tid,
        'title': title,
        'tags': tags,
        'note': note,
        'addedAt': addedAt,
      };
  factory ThreadNote.fromJson(Map<String, dynamic> j) => ThreadNote(
        tid: (j['tid'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        tags: (j['tags'] is List)
            ? (j['tags'] as List).map((e) => e.toString()).toList()
            : <String>[],
        note: (j['note'] ?? '').toString(),
        addedAt: (j['addedAt'] is int)
            ? j['addedAt'] as int
            : int.tryParse('${j['addedAt']}') ?? 0,
      );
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

  UserProfile copyWith({
    String? username,
    String? uid,
    String? group,
    int? credits,
    int? money,
    int? contribution,
    String? registered,
    String? lastVisit,
    bool? signedIn,
    String? signinPath,
    String? signInfo,
  }) {
    return UserProfile(
      username: username ?? this.username,
      uid: uid ?? this.uid,
      group: group ?? this.group,
      credits: credits ?? this.credits,
      money: money ?? this.money,
      contribution: contribution ?? this.contribution,
      registered: registered ?? this.registered,
      lastVisit: lastVisit ?? this.lastVisit,
      signedIn: signedIn ?? this.signedIn,
      signinPath: signinPath ?? this.signinPath,
      signInfo: signInfo ?? this.signInfo,
    );
  }
}

/// 搜索结果（含统计信息）
class SearchResult {
  const SearchResult({
    required this.threads,
    this.total = 0,
    this.keyword = '',
    this.totalPages = 1,
    this.currentPage = 1,
    this.searchId = '',
  });
  final List<ForumThread> threads;
  final int total;
  final String keyword;
  final int totalPages;
  final int currentPage;
  /// Discuz 搜索分页用 searchid（第2页起），不用 srchtxt。
  final String searchId;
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

/// 积分流水记录（来源：home.php?mod=spacecp&ac=credit&op=log）
class CreditLogItem {
  const CreditLogItem({
    required this.action,
    required this.change,
    required this.detail,
    required this.time,
  });
  final String action; // 每日签到 / 购买附件 / 积分规则 …
  final String change; // 金钱 +2 / 金钱 -1
  final String detail; // 说明（如"购买 xxx 的附件支出积分"）
  final String time; // 2026-12-15 15:29
}

/// 发帖分类选项（select[name=typeid] 里的 value/label）。
class PostTypeOption {
  const PostTypeOption({required this.value, required this.label});
  final String value;
  final String label;
}

/// 小说区模板字段规则（站点 JS 里的 cfg 对象）。
class NovelPostConfig {
  const NovelPostConfig({
    required this.enabled,
    this.requireName = false,
    this.requireAuthor = false,
    this.requireChapters = false,
    this.requireStatus = false,
    this.requireRemark = false,
    this.forceAttachment = false,
    this.forceTags = false,
    this.minTags = 0,
    this.maxSubject = 0,
    this.statusOptions = const [],
  });
  final bool enabled;
  final bool requireName;
  final bool requireAuthor;
  final bool requireChapters;
  final bool requireStatus;
  final bool requireRemark;
  final bool forceAttachment;
  final bool forceTags;
  final int minTags;
  final int maxSubject;
  final List<PostTypeOption> statusOptions;
}

/// 发帖挑战：从 newthread 表单解析出的动态字段、分类、模板配置与验证码。
class PostChallenge {
  const PostChallenge({
    required this.fields,
    required this.actionPath,
    required this.title,
    this.typeOptions = const [],
    this.novel,
    this.captchaBytes,
    this.captchaRequired = false,
    this.captchaHash,
    this.captchaModid,
  });
  final Map<String, String> fields; // formhash / posttime / wysiwyg 等 hidden
  final String actionPath;
  final String title; // 版块名（从页面标题解析）
  final List<PostTypeOption> typeOptions;
  final NovelPostConfig? novel;
  final List<int>? captchaBytes;
  final bool captchaRequired;
  final String? captchaHash;
  final String? captchaModid;
}

/// 站内私信会话（来源：home.php?mod=space&do=pm）
class PmItem {
  const PmItem({
    required this.who,
    required this.summary,
    required this.time,
    required this.href,
  });
  final String who; // 对方用户名
  final String summary; // 最后一条消息摘要
  final String time;
  final String href;
}

/// 系统提醒（来源：home.php?mod=space&do=notice）
class NoticeItem {
  const NoticeItem({
    required this.type,
    required this.body,
    required this.time,
  });
  final String type; // system / 好友 / 帖子 …
  final String body; // 提醒正文（去掉屏蔽/删除按钮）
  final String time;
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
