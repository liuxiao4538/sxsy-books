# 更新日志（CHANGELOG）

本项目遵循：每次修改对应一个版本，列明 **新增 / 修改 / 删除 / 修复**，并在 GitHub 打同名 tag。
格式参考 Keep a Changelog，版本号语义化（MAJOR.MINOR.PATCH）。

---

## [v2.0.0] — 2026-12-15（分区发帖功能 / 回复后立即显示）

主题：新增各大分区发帖能力（逆向站点 newthread 表单）；修复回复成功后必须退出帖子重进才显示的问题。

### 新增
- 发帖功能：首页五大分区（综合/小说/图片/视频/站务）版块卡片加「发帖」按钮，弹出该分区版块列表选择后进入发帖页
- `PostService`：逆向 `forum.php?mod=post&action=newthread&fid=X&mobile=no`，解析 formhash/posttime、主题分类（typeid）、站点发帖规则、验证码（复用 seccode 两步法），成功按 301/302 + Location 判定
- 小说区模板：解析站点 JS `cfg`（必填书名/作者/章节/状态、强制附件、最少标签数、标题长度），复刻 `buildTitle()` 生成《书名》作者：xx[章节章][状态][备注] 标题，避免空标题被拒
- 发帖 UI：标题/正文/主题分类/标签/验证码输入，展示站点发帖须知；小说区有强制附件要求时弹确认（APP 不支持附件上传）

### 修复
- 回复成功后不立即显示：ROOT CAUSE——`_showReplyDialog()` 发布成功后只写本地留档 + SnackBar，未重新拉取楼层。改为成功后 `await _load()` 重新抓取全部楼层并滚到最后一楼，自己的回复当场可见，无需退出重进

### 修改
- `ForumRepository` 接入 `post` 服务；URL resolver 加 `newThreadPath(fid)`（站点 `mobile=2` 会 302 到 `mobile=no`，直接用 no 模板）
- 帖子详情页列表加 ScrollController 以支持回复后滚动到底

### 校验
- `tool/qa_v200.dart` 用真实抓包 HTML 解析 fid2/fid7/fid27 表单、站务区无权限提示，复刻小说标题生成，静态核对服务/UI/入口/版本号全落地（用显式 `check()` 抛错，避免 Dart assert 默认关闭导致假通过）
- `flutter analyze` 0 error；v1.9.3–v1.9.8 QA 回归通过
- release APK：versionCode 19 / versionName 2.0.0

---

## [v1.9.8] — 2026-12-15（收藏即时刷新 / 收藏图标配色）

主题：修复「帖子详情页点收藏后，必须离开 APP 或重启才在收藏列表出现」；收藏按钮改为主题底色 + 星标灰/黄两态。

### 修复
- 收藏列表不即时刷新：根因是 `FavoriteTab` 只在 `initState()` 把 `FavoriteService.items` 拷贝成一份快照，帖子详情页收藏/取消收藏只改了 Service 内部列表与 SharedPreferences，仍存活的收藏 tab 收不到通知，快照一直旧的 → 只能靠重启 APP 重建 tab 才重新读到。改为 `FavoriteService` 暴露 `revision`（ValueNotifier），`init/add/remove/clear` 后自增；`FavoriteTab` 用 `ValueListenableBuilder` 监听并每次直接读 `_service.items`，收藏/取消收藏后立即在收藏界面看到结果，无需离开或重启。

### 修改
- 帖子详情右下角悬浮收藏按钮：`backgroundColor` 由「已收藏 amber / 未收藏 white」两种底色改为固定 `Theme.of(context).colorScheme.primary`（主题色，收藏前后不变）
- 星标图标颜色：未收藏 `Colors.grey`（灰），已收藏 `Colors.amber`（黄）；tooltip 仍为「收藏 / 取消收藏」

### 新增
- `FavoriteService.revision` 变更通知机制（供收藏 tab 及其他需要即时感知收藏变化的界面复用）

### 删除
- `FavoriteTab` 内部缓存的 `_items` 快照字段与从未被调用的 `refresh()` 方法（改为实时读取 + revision 驱动）

### 校验
- `tool/qa_v198.dart` 覆盖 revision 自增、收藏增删后即时读取、星标颜色两态，全通过
- `flutter analyze` 0 error；v1.9.3–v1.9.7 QA 回归全通过
- release APK：versionCode 18 / versionName 1.9.8

---

## [v1.9.7] — 2026-12-15（帖子楼层全加载 / 搜索翻页 / 收藏回复悬浮按钮）

主题：修复帖子只显示10楼、搜索只显示前20条；按截图把收藏/回复改为右下角悬浮按钮。

### 修复
- 帖子楼层：只抓第1页 → 解析站点分页块（共 N 页），逐页抓取全部页并按 pid 去重、重排楼层号。实测多页帖 4 页共 39 楼无重复
- 搜索结果：只抓第1页 → 支持 Discuz searchid 翻页；解析总页数，搜索页底部（5功能键上方）加"上一页/下一页 + 第X/Y页"
- 边界：站点第2页起分页块无 `<strong>` 当前页标记，改以请求页码为准

### 修改
- 帖子详情：移除底部"收藏/回复"操作栏，改为右下角悬浮按钮（星标 + 红色编辑 FAB），滚动时始终可见

### 新增
- `ThreadDetail` 加 totalPages/currentPage；`SearchResult` 加 searchId/totalPages/currentPage
- URL resolver 加 threadPagePath / searchPagePath

### 校验
- `tool/qa_v197.dart` 用真实抓包验证帖子4页解析、搜索 searchid/5页/87条、翻页 URL 全通过
- 端到端：帖子4页39楼去重0重复；搜索第2页20条、searchid 保持一致
- v193-v196 回归全通过；`flutter analyze` 0 error

---

## [v1.9.6] — 2026-12-15（回复验证码支持 / 草稿保留 / 移除我的页板块显示）

主题：修复回复"抱歉，验证码填写错误"；新增回复草稿保留；按用户要求移除「我的」页板块显示，仅保留设置页入口。

### 修复
- 根因：站点对短时间连续发帖/部分用户组**强制要求回复验证码**；验证码字段（`seccodeverify`/`seccodehash`/`seccodemodid`）由 JS 动态注入，不在原始表单里，旧代码抓不到 → 提交缺字段 → "抱歉，验证码填写错误"
- `ReplyService.prepareReply()` 从 `updateseccode('idhash',...,'modid')` 提取动态字段，复用登录验证码两步法加载 PNG（idhash 每次请求都变，故打开对话框时现取）
- `submitToSite()` 改为接收 challenge + 验证码，按需附带 `seccodeverify`/`seccodehash`/`seccodemodid`；不需验证码时正常提交（已实测站点会忽略多余字段）

### 新增
- 回复草稿保留：按 tid 存本地（JSON 映射，含 `|` 也不截断），返回/取消/发送失败时保留，打开对话框自动回填，发送成功后清除
- 回复对话框显示验证码图片，点击图片刷新（保留已输入内容），失败后自动换验证码并展示站点真实提示

### 修改
- 「我的」tab 移除"板块显示"卡片；设置 → 个性化 → 首页板块入口保留（复用 `ForumDisplayScreen`），功能不变

### 校验
- `tool/qa_v196.dart` 覆盖验证码解析（有/无）、提交字段组合、草稿往返全通过
- 端到端真实抓包：确认回复表单验证码机制与字段；无验证码时带多余字段站点直接忽略并 301 发布成功
- `flutter analyze` 0 error

---

## [v1.9.5] — 2026-12-15（修复回复已发布却被提示"站点未确认发布"）

主题：修复帖子内回复**实际已发布成功**但 APP 错误提示"已本地留档，站点未确认发布"的问题。

### 修复
- 根因：Discuz 回复成功后返回 301 跳转到帖子页（`Location` 带 `viewthread`/`pid`），而 Dart `http` 包默认不跟随重定向、body 为空；旧代码只看正文关键词，把成功误判为失败
- `ForumClient` 新增 `postDetailed()`，保留 HTTP 状态码与 `Location`；新增 `extractNotice()` 供失败时读取站点真实提示
- `ReplyService.submitToSite()` 改为按 **状态码 + Location** 判定成功：301/302 且跳向帖子页 → "回复已发布"；200 且正文含新回复 → 成功兜底
- 失败时优先展示站点真实提示（如"页面已过期，本次内容未提交"），而非笼统的"站点未确认发布"

### 校验
- `tool/qa_v195.dart` 覆盖 301 成功 / 301 非帖子页失败 / 200 成功 / 过期提示 / 登录页 5 个分支全通过
- 端到端真实提交验证：301 + `Location` 带 `pid=...` 正确返回"回复已发布"
- `flutter analyze` 0 error

---

## [v1.9.4] — 2026-12-15（设置页按参考图重排 / 板块显示移到"我的"）

> 主题：用户要求把设置里的"板块显示"移到"我的"页（功能不变），并参考两张参考 App 截图把设置页重排为 外观/阅读/个性化/账号/网络/关于 六组、新增全部条目。

### 新增 (Added)
- **设置页按参考图重排为六组**：外观（主题/字体大小）、阅读（加载与分页/图片加载/帖子动图/速览/清理图片缓存/附件下载目录）、个性化（首页版块/备注与标签）、账号（论坛偏好）、网络（连接设置）、关于（版本/检查更新）。
- **字体大小**：全局文字缩放（小/标准/大/特大/超大），通过 `MaterialApp.builder` 的 `MediaQuery.textScaler` 实时生效，SharedPreferences 持久化。
- **加载与分页**：可选"滚动到底自动加载下一页"，含去重、空页停止、失败静默；关闭时保留原"上一页/下一页"按钮。
- **图片加载**：可选 自动加载 / 点击查看（占位图，点按才请求）。
- **帖子动图**：可选 直接播放 / 仅在查看器播放（正文显示占位，点击进全屏查看器才加载动图）。
- **清理图片缓存**：`imageCache.clear()` + `clearLiveImages()`。
- **备注与标签**：帖子本地备注 + 自定义标签，支持新增/编辑/删除（长按）/按标题·备注·标签搜索。
- **论坛偏好**：可切换"我的页隐藏积分卡""列表自动加载下一页"。
- **连接设置**：显示/切换站点（主站 sxsy33.com / 备用 sxsy.org），下次启动生效（`main.dart` 在建仓库前加载选择）。
- **版本/检查更新**：显示真实 `version+buildNumber`；检查更新跳转 GitHub Releases 页。

### 修改 (Changed)
- **板块显示移到"我的"页**：抽成共享组件 `ForumDisplayCard`（分组折叠/板块开关/恢复全部），「我的」tab 直接展示；设置页"首页版块"入口打开同一组件的全屏页，功能一致、无重复逻辑。
- 新增纯数据 QA `tool/qa_v194.dart`（版本常量/站点候选/备注 JSON 往返）；`tool/qa_v193.dart` 附件三态回归通过；`flutter analyze` 0 error。

### 说明 (Notes)
- 未引入任何新依赖：版本号用 `app_version.dart` 常量展示（与 pubspec 版本同步），避免为显示版本号新增 package。
- 参考图里的 `v0.1.28+54028` 是参考 App 的版本号，不照搬；本 App 显示自身真实版本。

---

## [v1.9.3] — 2026-12-15（已购附件识别 / 购买后显示"已购买+下载"）

> 主题：用户反馈——已点击购买且成功下载，但界面仍显示"购买并下载附件"，下方还报"读取购买信息失败"；要求识别已购/未购，并区分无需付费可直接下载的免费固件附件。

### 新增 (Added)
- **附件三态识别**：基于 2026-12-15 真实登录态抓包，解析器现区分三类附件——①免费附件（`mod=attachment`+base64 aid、无售价）②付费未购（`action=attachpay`+数字 aid+售价+购买链接）③付费已购（`mod=attachment`+base64 aid、仍显示售价但无购买链接）。已购判定不靠"售价"字样（站点已购后仍保留售价），而靠"付费且购买链接消失+直链存在"。
- **已购附件本地记录（`PurchasedAttachmentService`）**：按数字 aid 持久化已购状态，APP 启动加载；站点解析偶发漏判时仍凭本地记录识别，避免二次扣费。

### 修复 (Fixed)
- **购买后仍显示"购买并下载附件"**：已购附件卡片改为显示"已购买 · 下载该附件"，点击不再走购买页、直接凭站点直链下载；购买成功的同一会话内立即切换状态，无需刷新帖子。
- **"读取购买信息失败：无法读取购买页"**：根因是已购附件再点购买时，站点返回"您已购买过此附件，无需重复购买"提示页（无 `attachpayform`），解析器返回 null 触发报错。现已从源头避免已购附件进入购买流程。
- **购买成功但下载失败会二次扣费**：在 POST 购买校验通过后立即把 aid 落本地已购记录，后续下载失败重试也不会重新走购买扣费。
- **已购直链过期**：已购附件直链下载失败时，自动重抓帖子页拿最新 base64 链接重试一次。

### 验证 (QA)
- 新增 `tool/qa_v193.dart`，用三份真实抓包 HTML 验证三态判定全部通过；`flutter analyze` 无 error；构建 APK 通过。

---

## [v1.9.2] — 2026-12-15（付费附件购买后下载失败）

> 主题：用户反馈——账号已登录但点购买报"无法读取购买页，请确认已登录"；购买确认框显示后点确认报"附件需要登录后才能下载"。

### 修复 (Fixed)
- **付费附件购买后下载失败（核心）**：站点附件的真实下载链接里 `aid` 是 base64 复合串（`附件ID|校验码|时间戳|UID|帖子ID`，带时效性），藏在"购买并下载"按钮 onclick 的 `sessionStorage.sxsy_autodl.u` 中；原实现用纯数字 `aid` 拼下载 URL，站点返回"该附件无法读取"HTML，却被误判成"需要登录"。修复：购买页请求带 `autodl=1`；解析器从 onclick 提取 `downloadUrl`；购买成功后用真实下载链接下载，并在过期时重抓帖子页取最新链接重试。已用真实账号 Cookie 实测该链接可下载 12MB 二进制（文件名与用户截图一致），全程未扣费。
- **误判下载失败原因**：`downloadBytes` 原把任何 `text/html` 响应都报成"附件需要登录后才能下载"，掩盖真实提示（未购/无权限/附件无效）。改为提取站点提示页里的真实文案（如"该附件无法读取"）。
- **tid 缺失导致购买页 URL 错误**：已购附件在帖子页只给 base64 链接、无 `tid` 参数，解析器提取的 `attachment.tid` 为空，导致购买页 URL 带空 tid。改为从帖子 URL 提取 tid 并透传到购买/下载流程。

---

## [v1.9.1] — 2026-12-15（时间前缀数字 / 下载路径修正）

> 主题：用户反馈 2 个 Bug——帖子时间前多出浏览/回复数、附件下载到 app 私有目录而非公共 Download。

### 修复 (Fixed)
- **帖子时间前缀数字**：真实楼层 `li.mtime` 内含 `<span class="y"><em>浏览数</em><em>回复数</em></span>` + 时间文本，解析器取 `.text` 把统计数字一起带进时间，出现"322461小时前""24820昨天19:53"。新增 `_mtimeText()` helper 先剔除 `span.y` 再取时间；详情页楼层与主题列表两处均已改。真实样本 QA：第1楼由 `25182 514 2026-11-24 21:39:52` 还原为 `2026-11-24 21:39:52`，楼层相对时间无数字粘连。
- **附件下载路径**：`DownloadDirService.init()` 原用 `getExternalStorageDirectory()` 探测默认值，它返回 app 私有目录 `Android/data/<包名>/files`，拼上 `/Download` 后写入私有空间，文件管理器不可见。改为默认直接使用 `/storage/emulated/0/Download`；因 targetSdk 36 分区存储下 `File` 直写公共目录会被拒，新增原生 `MethodChannel`（`MainActivity.kt` + `download_channel.dart`）通过 `MediaStore.Downloads` 写入，确保公共 Download 真实可见；附件字节用 `Uint8List` 传输避免大文件 OOM。用户自定义的其它目录仍走 File 直写兜底。

### 修改 (Changed)
- `AndroidManifest.xml`：无需新增权限（MediaStore 写公共 Download 不需要 WRITE_EXTERNAL_STORAGE）。

---

## [v1.9.0] — 2026-12-15（引用去重 / APP内购买下载 / 我的主题 / 下载目录设置）

> 主题：用户反馈 2 个 Bug（楼层引用重复、付费附件跳浏览器）+ 3 项功能（我的主题真实数据、外观暂缓、下载目录可配置）。继续按网站真实 DOM 与购买表单逆向实现，未动用真实账号扣费。

### 新增 (Added)
- **我的主题**：由"开发中"改为按网站真实数据展示（`home.php?mod=space&do=thread&view=me`），没发过帖子显示"没有发过帖子"，有则列出标题/板块/时间/回复浏览数，可点开原帖。
- **附件下载目录设置**：设置页新增"附件下载目录"卡片，可①本机目录选择器选目录（file_picker）②手动输入路径 ③恢复默认（`/storage/emulated/0/Download`），SharedPreferences 持久化。免费/付费附件下载均写入该目录。
- **file_picker 依赖**：仅用于"选择目录"，满足原生目录选择需求。

### 修改 (Changed)
- 付费附件"购买并下载"由"跳转浏览器"改为 **APP 内购买**：读取真实购买确认页（`forum.php?mod=misc&action=attachpay`，字段 `formhash`/`referer`/`aid`/`paysubmit=true`/`autodl=1`），二次确认展示售价与购买后余额，POST 提交后直接 GET attachment 下载流写入本机目录。错误（余额不足/未定义操作等）明确提示，不误扣费。
- `ThreadFloor` 新增 `quoteText`；解析器把 `div.quote/blockquote` 从正文抽离为引用标注；UI 用"↳ 引用 某人"简洁标注替代重复整段被引用正文（仿用户参考样式）。
- `app.dart` 初始化 `DownloadDirService`；`main_shell.dart` 我的主题入口接线。

### 删除 (Removed)
- 付费附件的"将在浏览器中打开购买页"提示与跳转逻辑（改为 APP 内购买）。

### 修复 (Fixed)
- **楼层引用重复**：根因是 `div.quote blockquote` 的被引用文字被当正文渲染，与上一楼正文重复。现抽成独立引用标注，正文只保留回复者自己的话，纯引用楼也不再被跳过。

### 暂缓（用户明确要求本版不做）
- 设置-外观增加多种设计：用户表示"后续计划为此提供更多功能，目前暂不添加"，已记入待办，本版不实现（现有跟随系统/浅色/深色不变）。

### 验证
- 用真实 Cookie 抓取购买确认页（`aid=916512&tid=470274`）：确认表单 action、formhash、referer、售价 1 金钱、购买后余额 58、autodl 字段；用无效 aid 验证错误路径返回"未定义操作"（已纳入错误检测，不会误扣费）。
- 数据层 QA（`tool/qa_v190.dart`）基于真实样本全通过：引用抽取、购买表单解析、无效购买页、我的主题空态、错误消息提取。
- 全量静态分析无 error（仅历史遗留 info/warning）。

---

## [v1.8.0] — 2026-12-15（账号资料 / Cookie 登录 / 消息中心 / 附件内下载）

> 主题：用户反馈账号加载显示异常 + 账号资料入口 + 3 项新增（Cookie 登录、附件内下载、消息中心）+ 2 项 UI 修改。继续以登录态 Cookie 抓真实页面（积分记录/消息/提醒/资料/付费附件帖）逐项按真实 DOM 逆向实现。

### 新增 (Added)
- **账号个人资料页**：点击"我的"页账号卡片进入，展示网站真实字段（用户名/用户组/UID/注册时间/最后访问/积分/金钱/贡献），并提供"在网站编辑个人资料"入口（浏览器打开 `home.php?mod=spacecp`）。
- **Cookie 验证登录**：登录页新增"使用 Cookie 登录"——粘贴浏览器 F12 复制的整段 Cookie 请求头，APP 导入会话后抓个人中心验证，成功即进入。附获取指引。值中含 `=` 时按首个 `=` 切分，兼容 Discuz 动态 cookiepre。
- **消息中心（底部第 4 个 tab）**：由占位页替换为真实三合一页面——
  - **积分记录**：解析 `home.php?mod=spacecp&ac=credit&op=log`，展示操作名、`金钱 ±N`、说明、时间（真实样本 20 条，收入 `+2` / 购买附件 `-1`）。
  - **消息**：解析 `home.php?mod=space&do=pm` 私信会话。
  - **提醒**：解析 `home.php?mod=space&do=notice`（真实样本："用户组升级为流民"）。
  - 三个子页各自独立下拉刷新、加载/空/错误态；游客态显示登录引导。

### 修改 (Changed)
- 附件查看/下载：免费附件由"跳转默认浏览器"改为 **APP 内直接下载**到外部存储 `Download` 目录（带登录 Cookie，用 `downloadBytes`），下载完成提示路径；付费附件（售价 N 金钱）不自动扣费，弹窗说明后引导浏览器完成购买。
- 首页速览四栏 TabBar 改为 `isScrollable: false` 固定等宽，"精华帖子"不再被挤出截断；下方 `TabBarView` 仍可左右滑动。
- `main_shell.dart`：账号卡片改为可点击（`InkWell` + 右箭头）打开资料页；消息 tab 接入 `MessageTab`。
- `forum_models.dart`：新增 `CreditLogItem`/`PmItem`/`NoticeItem`，补 `UserProfile.copyWith`。
- `forum_client.dart`：新增 `importCookieHeader`（导入整段 Cookie 请求头并持久化）。
- `forum_repository.dart`：新增 `loginWithCookie` 与积分/消息/提醒门面方法。
- `forum_parsers.dart`：新增 `parseCreditLog`/`parsePmList`/`parseNoticeList`。
- `forum_url_resolver.dart`：新增 `creditLogPath`/`pmPath`/`noticePath`。
- `AndroidManifest.xml`：新增 `WRITE_EXTERNAL_STORAGE`（maxSdkVersion 28）以支持旧机型外部存储下载。

### 删除 (Removed)
- 帖子详情标题栏右侧的星号收藏按钮——收藏只保留正文下方操作栏的"收藏"按钮，避免重复入口。

### 修复 (Fixed)
- **账号显示"点击重试加载账号 / 登录状态已失效"**（账号其实已加载）：根因是 `_checkLoginRequired()` 里"标题含登录 + Discuz"的宽泛判断把资料页（含"确定退出登录？"）误判为登录页。删除该宽泛规则，只认 `id="loginform"` / `name="username"` 等登录表单结构特征。
- **签到状态加载失败连带清空账号资料**：资料加载与签到状态加载解耦——签到失败不影响账号卡片与积分展示；并为 `UserProfile` 补 `copyWith` 供签到状态独立刷新。

### 验证
- 数据层 QA（`tool/qa_v180.dart`）全部基于真实抓包样本通过：积分记录 20 条（首条 `每日签到/金钱 +2/2026-12-15 15:29`，支出 4 条）、提醒 1 条（用户组升级）、私信空列表正确、`copyWith` 保留/新增字段正确、付费附件解析（paid=true, price=1 金钱, aid=916512）。
- 全量静态分析无 error（仅历史遗留 info/warning）。

---

## [v1.7.0] — 2026-12-15（签到 / 收藏 / 历史 / 回复 + 速览设置 + 展开收起）

> 主题：用户一次反馈 7 项新增 + 5 项 Bug（共 12 项）。再次用登录态 Cookie + 移动 UA 抓全站真实页面，逐项按真实 DOM 与插件 JS 逆向后实现。

### 新增 (Added)
- **完整签到页**：按站点 `sx_signin` 插件真实逆向——验证码图 `plugin.php?id=sx_signin:captcha`；提交 `POST plugin.php?id=sx_signin:ajax`（`op=signin&formhash=X&seccode=Y`）；真实展示今日是否签到、连续签到、累计签到、今日签到人数、签到日历（已签/补签/漏签/未到四态）、连续榜与累计榜，支持漏签日补签（消耗金钱，按站点 confirm 文案）。"我的-签到卡"改为打开此原生页。
- **浏览历史**：仅记录手机端真正打开成功的帖子详情，最新在前、同帖去重、最多 200 条，支持单条删除与跳转原帖。
- **我的收藏**：帖子详情页新增收藏按钮（顶栏星标 + 正文下方"收藏"），与底部"收藏"tab **共用同一份本地数据**；"我的-我的收藏"直接切到收藏 tab；支持取消收藏与跳转原帖。
- **我的回复**：帖子详情新增"回复"按钮，弹窗输入后按站点真实回复表单（`form#postform`：`formhash`/`posttime`/`message`）提交，并在本地留档；"我的-我的回复"展示回复内容，"已同步到站点/本地记录"区分状态，无记录时显示占位。
- **速览设置**：首页"速览"右侧新增设置键，可配置显示行数（6/8/10/12）与四个栏目（最新主题/最新回复/论坛热帖/精华帖子）的显示开关，支持"恢复默认"。
- **速览签到键**：首页"速览"右侧新增签到键，未签到显示"签到"，已签到显示绿色"已领取"，点开即签到页。
- **板块展开/收起**：首页热门版块与"设置-板块显示"均按分区分组，点击分区标题可折叠/展开其下版块（参考用户提供的"我的版块"截图交互）。

### 修改 (Changed)
- `forum_models.dart`：新增 `SignInInfo`/`SignInDay`/`SignInRank`/`SignInResult`/`FavoriteItem`/`HistoryItem`/`ReplyItem`，`ThreadDetail` 增加 `fid`。
- 新增服务：`sign_in_service.dart`（签到/验证码/补签）、`favorite_service.dart`、`history_service.dart`、`reply_service.dart`、`profile_cache_service.dart`、`quick_view_settings_service.dart`、`local_list_store.dart`（SharedPreferences 列表基类）。
- `forum_parsers.dart`：新增 `parseSignInPage`（解析 `window.SIGNIN` JSON、日历四态、排行榜），帖子解析提取 fid。
- `forum_repository.dart`：统一门面新增签到/收藏/历史/回复/资料缓存方法；`fetchProfile` 成功后写缓存；`init()` 并行初始化各本地服务。
- `main_shell.dart` / `home_screen.dart` / `thread_screen.dart` / `settings_screen.dart`：按上述功能重写。

### 删除 (Removed)
- 登录页"换一张验证码"按钮（验证码图旁已有"看不清可点击图片刷新"提示）。
- 搜索框搜索后出现的"修改"按钮（只保留搜索图标）。
- "我的"页账号卡片右侧的切换/退出按钮（底部已有"退出登录"）。

### 修复 (Fixed)
- **Bug1 "我的"页账号显示"加载中"**：新增资料缓存，进入页面先渲染真实用户名/积分/用户组；加载失败改为明确的"点击重试加载账号"而非永久"加载中"。
- **Bug2 / Bug3 / Bug4 / Bug5**：见"删除"三项 + 安全提问默认选项——安全提问现在默认选中"未设置安全问题答案可直接登录"（`questionid=0`），只有选择了真实问题才出现答案输入框。

### 验证
- 用登录态 Cookie + **移动 UA**（桌面 UA 会被重定向到登录页，已确认）抓取：签到插件页/插件 JS/验证码 PNG/收藏页/我的回复页/资料页/帖子页/回复表单页，全部 200。
- 用项目解析器直接跑真实 HTML：`parseSignInPage` → signed=false、streak=1、total=6、today=20261215、日历 31 天、连续榜 10 条、formhash/ajax/captchaUrl 齐全；`parseProfile` → Hyuou/流民/29 积分/57 金钱。
- 全量静态分析无 error（仅余历史遗留 info/warning）。

---

## [v1.6.0] — 2026-12-15（真实 DOM 深度校准 + 四栏/分区/我的页增强）

> 主题：用户反馈"打开帖子仍不显示原文"等 4 类问题 + 4 项功能增改。再次用登录态 Cookie 抓取全站真实页面，逐项核查真实 DOM 后实现。

### 修复 (Fixed)
- **帖子正文仍不显示（真正根因）**：v1.5.0 只按一个悬赏帖校准到 `.postmessage`，但绝大多数小说资源帖正文在 **`div.message`**（无 `.postmessage` 子类）→ content 为 null → 白屏。现正文选择器改为 `.postmessage` 兜底到 `.message`；端到端验证 4 个不同类型帖子正文全部解析出来（502/249/817/107 字）。
- **"我的"tab 显示"已登录用户"而非真实用户名**：从 `.userinfo .name` 解析真实用户名（Hyuou）、UID（从 cookie lastcheckfeed 推断）、用户组、积分/金钱/贡献。
- **正文广告过滤误伤**：旧逻辑把 HTML 全转纯文本导致图片丢失；改为保留 `<img>/<br>/<p>`，只移除广告块。

### 新增 (Added)
- **首页四栏可滑动**：最新主题/最新回复/论坛热帖/精华帖子（TabBar + TabBarView），解析 `#tabs-box .swiper-slide`，每栏 10 条。
- **首页分区**：综合区/小说区/图片区/视频区/站务区，版块按分区分组显示为 Chip。
- **"我的"页用户组/积分/签到卡**：真实积分数据 + 签到状态（今日是否签到、连续天数），未签到显示"去签到"（跳转 `plugin.php?id=sx_signin:index`）。
- **设置-板块屏蔽**：`BlockedForumsService` 持久化，可逐个隐藏/显示版块，首页实时过滤，支持一键恢复。
- **正文图片渲染**：自写 HTML 轻量渲染（br/img/b/strong），图片相对路径自动补全域名，失败占位。
- **附件下载卡**：小说资源帖显示 `.txt` 附件 + 下载按钮。
- **搜索结果增强**：显示结果总数（"共 N 条结果"）、搜索框"修改"态、每条显示板块名/用户名/发帖时间/回复数。

### 修改 (Changed)
- `forum_models.dart`：新增 `HomeFeed`/`ForumGroup`/`UserProfile`/`ThreadAttachment`/`SearchResult`；`ForumCategory.groupName`、`ForumThread.forumName`、`ThreadFloor.pid`、`ThreadDetail.attachment`。
- `forum_parsers.dart`：新增 `parseHomeFeeds`/`parseGroups`/`parseProfile`/`parseSignIn`/`parseSearchTotal`/附件解析；正文解析重写。
- `forum_repository.dart`：新增 `fetchHomeFeeds`/`fetchGroups`/`fetchProfile`/`fetchSignInfo`/`searchWithTotal`；广告过滤重写。
- `forum_client.dart`：新增 `currentUid` getter。
- `main_shell.dart` / `home_screen.dart` / `thread_screen.dart`：UI 按上述功能重写。
- 新增 `settings_screen.dart`、`blocked_forums_service.dart`。

### 验证
- 用登录态 Cookie（600 权限临时文件，验证后删除）抓真实页面：首页/版块/搜索/4 个不同类型帖子/用户中心/签到。
- 直接调用项目解析器跑真实 HTML：4 帖正文全出、四栏 4 个、分区 5 个、用户资料正确、搜索字段齐全，全部 PASS。

---

## [v1.5.0] — 2026-12-15（基于真实登录态 DOM 重写解析器）

> 主题：用户提供浏览器 Cookie，首次抓到 sxsy33.com **登录态真实页面**，发现站点是高度定制的移动模板（class 与标准 Discuz 完全不同），据此重写全部解析器。此前解析器按标准 Discuz 模板猜测，选择器全部匹配不到，这是"搜索点击帖子加载不出内容"等问题的真正根因。

### 重大发现
- 站点为**定制 Discuz 移动模板**，真实 class 与标准模板完全不同：
  - 首页版块：`a.murl > p.mtit`（非 `#forumlist` 表格）
  - 主题列表/搜索结果：`li.list`，标题 `.threadlist_tit em`、摘要 `.threadlist_mes`、作者 `.muser .mmc`、时间 `.mtime`、浏览/回复 `.threadlist_foot li(i.dm-eye-fill / i.dm-chat-s-fill)`
  - 帖子详情：标题 `.view_tit`、楼层 `div.plc[id^=pid]`、正文 `div.postmessage[id^=postmessage_]`（`pid` 数字即楼层 id）

### 修复 (Fixed)
- **搜索点击帖子无法加载内容（真正根因）**：旧解析器用 `.t_f / #postlist / normalthread_` 等标准 class，真实页面一个都匹配不到 → 全文重写为真实 class，端到端用真实 HTML 验证：版块 23 / 主题 20 / 搜索 20 / 正文正确。
- **主题列表浏览/回复数恒为 0**：收紧选择器为 `li.list`（原 `.threadlist li` 误匹配内层 li 噪音），数字正确解析（实测 30/30、83/53）。
- **帖子楼层正文重复**：`postmessage` 是 `div.plc` 的后代，原选择器重复计入两次 → 只遍历楼层容器 `div.plc[id^=pid]`。
- **时间显示异常**：移除过度清理正则，保留原始时间文本。

### 修改 (Changed)
- `forum_parsers.dart`：三个解析方法（版块/列表/详情）全部按真实 DOM 重写，保留标准/ wap 模板兜底以支持换站与改版。
- `forum_models.dart`：`ForumThread` 加 `time` 字段、`ThreadFloor` 加 `pid` 字段（均可选，兼容旧代码）。

### 验证方式升级
- 用户提供登录态 Cookie → 沙箱内 curl 抓真实页面（登录态有效，`loginform=0`、有 uid 309612）。
- **直接调用项目 `ForumParsers` 跑真实 HTML**（非 curl 假验证），4 类页面全部解析成功。
- Cookie 写入 600 权限临时文件，未在对话/源码中暴露。

---

## [v1.4.0] — 2026-12-15（UI 重构 + 搜索历史 + 游客模式）

> 主题：按用户反馈做界面升级：底部 5 tab、搜索历史、游客免登录、修复搜索帖子加载。

### 新增 (Added)
- **底部 5 tab**：首页 / 收藏 / 搜索 / 消息 / 我的（参考用户提供的网页版样式），新建 `MainShell`。
- **搜索历史**：`SearchHistoryService`（SharedPreferences 持久化，最多 20 条，去重、最新在前），搜索页展示历史、支持点击复用 / 单条删除 / 清空。
- **游客免登录进入**：登录页（含加载失败页）下方加入口，进入后为游客模式；「我的」页显示游客状态，可随时登录。
- **帖子详情降级**：解析失败 / 为空时提供「用浏览器打开原帖」按钮 + 重试，避免白屏。
- **解析器容错增强**：`parseThreadDetail` 覆盖 PC/移动/wap 多种 Discuz 模板；正文找不到时用 post 自身内容兜底。

### 修改 (Changed)
- `app.dart`：加入 guest 状态与路由，登录/游客统一进入 `MainShell`；初始化搜索历史服务。
- `home_screen.dart`：`HomeScreen` 去掉 AppBar 作为 tab 子页；`SearchTab` 加历史区与结果区切换。
- `login_screen.dart`：构造函数加 `onGuest` 回调。

### 修复 (Fixed)
- **搜索后点击帖子无法加载内容**：增强详情解析多模板容错 + 用 post 内容兜底 + 浏览器降级（端到端验证 3 种模板均 PASS）。

### 删除 (Removed)
- 原 `HomeScreen` 内的双 tab（版块/搜索）底部导航，被 5 tab 取代。

### 说明
- 收藏 / 消息 tab 目前为占位页（需登录态真实数据，待后续）。
- 游客模式可进入界面，但站内内容需登录（站点本身对游客 302 到登录页，APP 不绕过访问控制）。

---

## [v1.3.1] — 2026-12-15（验证码图片真正的根因修复）

> 主题：找到并修复前几轮一直未解决的"验证码图片不显示"真正根因。

### 修复 (Fixed)
- **验证码图片恒不显示的真正根因**：`ForumClient.getBytes` 的 PNG 校验写成
  `String.fromCharCodes(bytes.take(5)) != '\x89PNG'`（5 字符 vs 4 字符常量），
  该判断**永远为 true**，导致每张验证码图都被判失败并丢弃（异常被 catch 吞掉，captchaBytes 恒为 null）。
  改为逐字节比对 PNG 魔数前 4 字节 `89 50 4E 47`。这才是"URL 都对了但图片仍不显示"的元凶——
  前几轮的 URL/Referer/两步法改动本身正确，但被这个校验 bug 全部掩盖。

### 新增 (Added)
- `test/png_validation_test.dart`：PNG 魔数校验逻辑单元测试（含旧 bug 的错误证明）。

### 验证 (Verified)
- 纯 Dart 复现：证实旧判断 `take(5) != '\x89PNG'` 恒为 true。
- 端到端直连真实服务器：登录页 200 → 提取 idhash → action=update 200 → 图片 665B → PNG 魔数 true → 校验通过。

### 修改 / 删除
- 无。

---

## [v1.3.0] — 2026-12-15（交付前主动审查）

> 主题：交付前功能性复查，修复 3 个潜在 bug；建立版本与问题清单规范。

### 修复 (Fixed)
- **Cookie 解析**：原按逗号切分 `Set-Cookie`，被 `expires=Thu, 14 Jan` 的逗号切碎，`Max-Age`/`path` 等属性可能被误存为 cookie。改用 `headersSplitValues` + `Cookie.fromSetCookieValue()`。
- **登录失效检测**：原依赖 `name="seccodeverify"`（JS 动态注入，原始 HTML 无此字段）导致检测失灵。改用 `id="loginform"` / `name="username"` 等稳定特征。
- **搜索结果死链**：搜索列表项 `onTap` 为空，现可跳转帖子详情。

### 新增 (Added)
- `CHANGELOG.md`：版本迭代规范（本文档）。
- 工作区 `问题清单.md`：汇总全部用户反馈与主动审查问题（在仓库外，随交付物提供）。

### 修改 (Changed)
- 交付流程：每次交付前先做功能审查 + 实地 curl 验证，再交付。

### 删除 (Removed)
- 无。

---

## [v1.2.0] — 2026-12-15（验证码彻底修复）

> 主题：修正验证码图片不显示 + 点击刷新重载整页的问题。

### 修复 (Fixed)
- **验证码图片不显示**：登录页改用 `member.php?mod=logging&action=login&mobile=2`（移动端）；从脚本 `updateseccode('idhash', tpl, 'modid')` 提取 idhash/modid；两步法加载——`action=update&mobile=2` 取 JS → 抠 `src="misc.php?mod=seccode&mobile=2&update=N&idhash=X"` → 取真实 PNG；携带 Referer。
- **提交漏字段**：登录 POST 补上 `seccodehash`（idhash），与 `seccodeverify` 一起提交。
- **点击验证码重载整页**：新增 `refreshCaptcha()`，点击图片/「换一张」只刷新图片字节，不再重载页面、不清空输入。

### 新增 (Added)
- `LoginChallenge.captchaHash` / `captchaModid` 字段。
- `LoginService.refreshCaptcha()` 方法。
- 验证码提示文字"不区分大小写，看不清可点击图片刷新"。

### 修改 (Changed)
- `login_screen.dart`：验证码字节改用独立 `_captchaImage` 状态；点击绑定 `refreshCaptcha`。

### 删除 (Removed)
- 无。

---

## [v1.1.0] — 2026-12-15（夜间模式 + 验证码初修）

> 主题：按用户反馈加入夜间模式，首次尝试修复验证码。

### 新增 (Added)
- `ThemeService`：主题模式持久化（SharedPreferences），跟随系统/手动浅色/深色。
- 登录页、首页右上角夜间模式切换按钮。
- Material 3 双主题（`theme` / `darkTheme`）。

### 修复 (Fixed)
- 验证码初次修复：从脚本提取 idhash 拼验证码 URL、补 Referer（PC 页面参数仍不对，v1.2.0 彻底修正）。

### 修改 (Changed)
- `app.dart`：用 `ValueListenableBuilder` 监听主题模式。

### 删除 (Removed)
- 无。

---

## [v1.0.0] — 2026-12-15（首个可用版本）

> 主题：按 south-plus-pro 理念重写的 Discuz 客户端首个成品。

### 新增 (Added)
- 分层架构：models / services(client,url_resolver,repository,login_service) / parsers / features。
- `ForumClient`：HTTP + Cookie 会话 + 限速 + 持久化。
- `ForumUrlResolver`：Discuz URL 语义分类。
- `ForumFormParser`：表单隐藏字段提取。
- 登录 challenge→submit 流程、安全提问、验证码。
- 首页版块 / 主题列表 / 帖子详情 / 搜索 UI + 分页。
- 广告关键词屏蔽。
- 域名可配置（sxsy33.com 主 / sxsy.org 备）。
- 完整 Flutter 工程 + GitHub 私有仓库 `sxsy-books` + release v1.0.0 APK。

### 修复 (Fixed)
- 静态分析 4 处 error（const 初始化、字段重复初始化、缺 import、非 const 索引）。

### 修改 / 删除
- 初始版本，无。
