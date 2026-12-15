# 更新日志（CHANGELOG）

本项目遵循：每次修改对应一个版本，列明 **新增 / 修改 / 删除 / 修复**，并在 GitHub 打同名 tag。
格式参考 Keep a Changelog，版本号语义化（MAJOR.MINOR.PATCH）。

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
