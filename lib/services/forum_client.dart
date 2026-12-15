// HTTP 客户端 + Cookie 会话 + 限速（复用 south-plus-pro ForumClient 的核心设计）。
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/forum_models.dart';

class ForumClient {
  ForumClient(this.site) : _http = http.Client();

  final ForumSite site;
  final http.Client _http;
  final Map<String, String> _cookieJar = {};
  static const _cookieKey = 'sxsy_cookies';
  DateTime? _lastRequest;
  static const _minGap = Duration(milliseconds: 350); // 限速，避免触发风控

  Uri uri(String path) => site.baseUri.resolve(path);

  bool get isLoggedIn => _cookieJar.keys.any((k) => k.contains('_auth'));

  /// 从 Discuz cookie 推断当前用户 uid（lastcheckfeed 值以 uid 开头）。
  String? get currentUid {
    for (final entry in _cookieJar.entries) {
      if (entry.key.contains('lastcheckfeed')) {
        final m = RegExp(r'^(\d+)').firstMatch(entry.value);
        if (m != null) return m.group(1);
      }
    }
    return null;
  }

  Future<void> restoreCookies() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cookieKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _cookieJar.clear();
      decoded.forEach((k, v) => _cookieJar[k] = v.toString());
    } catch (_) {}
  }

  Future<void> _persistCookies() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cookieKey, jsonEncode(_cookieJar));
  }

  /// 导入浏览器 F12/开发者工具复制的整段 Cookie 请求头。
  /// 形如 `key1=value1; key2=value2`，值中含 `=` 时只按第一个 `=` 切分。
  /// 返回成功导入的条目数；条目全无效时抛异常。
  Future<int> importCookieHeader(String raw) async {
    final parsed = <String, String>{};
    for (final part in raw.split(';')) {
      final segment = part.trim();
      if (segment.isEmpty) continue;
      final eq = segment.indexOf('=');
      if (eq <= 0) continue;
      final key = segment.substring(0, eq).trim();
      final value = segment.substring(eq + 1).trim();
      if (key.isEmpty || value.isEmpty) continue;
      parsed[key] = value;
    }
    if (parsed.isEmpty) {
      throw const ForumRequestException(
          ForumRequestKind.network, '没有识别到有效的 Cookie，请检查粘贴内容');
    }
    _cookieJar
      ..clear()
      ..addAll(parsed);
    await _persistCookies();
    return parsed.length;
  }

  void _storeCookies(http.Response response) {
    // 用 headersSplitValues 拿到逐个拆好的 Set-Cookie（http≥1.6 支持），
    // 再用 Cookie.fromSetCookieValue 正确解析含逗号日期的 expires 属性，
    // 避免把 "Thu, 14 Jan" 或 "Max-Age" 误当成 cookie。
    final values = response.headersSplitValues['set-cookie'];
    if (values == null || values.isEmpty) return;
    // 兼容低版本 http（无 headersSplitValues 时）的兜底
    final list = values.isNotEmpty
        ? values
        : (response.headers['set-cookie']?.split(_cookieSplitter) ?? const <String>[]);
    for (final value in list) {
      try {
        final cookie = Cookie.fromSetCookieValue(value);
        if (cookie.name.isEmpty) continue;
        if (cookie.value.isEmpty) {
          _cookieJar.remove(cookie.name);
        } else {
          _cookieJar[cookie.name] = cookie.value;
        }
      } catch (_) {
        // 单个畸形 cookie 不影响其它
      }
    }
  }

  // 逗号+空格分隔的 set-cookie 头（兜底用）
  static final _cookieSplitter = RegExp(r',(?=\s*[^;,=\s]+\s*=)');

  String get _cookieHeader => _cookieJar.entries
      .map((e) => '${e.key}=${e.value}')
      .join('; ');

  Map<String, String> _headers({String? referer}) => {
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,*/*',
        'Accept-Language': 'zh-CN,zh;q=0.9',
        if (_cookieHeader.isNotEmpty) 'Cookie': _cookieHeader,
        if (referer != null) 'Referer': referer,
      };

  Future<void> _pace() async {
    if (_lastRequest != null) {
      final elapsed = DateTime.now().difference(_lastRequest!);
      if (elapsed < _minGap) {
        await Future.delayed(_minGap - elapsed);
      }
    }
    _lastRequest = DateTime.now();
  }

  Future<String> get(String path, {String? referer}) async {
    await _pace();
    final target = uri(path);
    try {
      final response = await _http.get(target, headers: _headers(referer: referer));
      _storeCookies(response);
      return _decode(response);
    } on SocketException catch (e) {
      throw ForumRequestException(ForumRequestKind.network, '网络连接失败：$e');
    } on HttpException catch (e) {
      throw ForumRequestException(ForumRequestKind.network, '请求异常：$e');
    }
  }

  Future<String> post(String path, Map<String, String> fields,
      {String? referer}) async {
    final r = await postDetailed(path, fields, referer: referer);
    return r.$2;
  }

  /// POST 并返回 (状态码, 正文, Location)。供需要区分 301/302 跳转的场景使用：
  /// Discuz 回复/发帖成功后返回 301 跳到帖子页，而 http 包默认不跟随重定向、
  /// body 为空——只看正文会把"发布成功"误判为失败。
  Future<(int, String, String)> postDetailed(
      String path, Map<String, String> fields,
      {String? referer}) async {
    await _pace();
    final target = uri(path);
    try {
      final response = await _http.post(
        target,
        headers: {
          ..._headers(referer: referer),
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: fields,
      );
      _storeCookies(response);
      await _persistCookies();
      return (
        response.statusCode,
        _decode(response),
        response.headers['location'] ?? ''
      );
    } on SocketException catch (e) {
      throw ForumRequestException(ForumRequestKind.network, '网络连接失败：$e');
    }
  }

  /// 从 Discuz 提示页提取站点真实提示文案（供回复失败时展示）。
  String extractNotice(String html) => _extractHtmlNotice(html);

  /// 从 Discuz 提示页里提取用户可读的提示文字（jump_c / alert / mbn 区）。
  String _extractHtmlNotice(String html) {
    final patterns = [
      RegExp(r'<div class="jump_c[^"]*">(.*?)</div>', dotAll: true),
      RegExp(r"""alert\(\s*['"]([^'"]+)['"]""", dotAll: true),
      RegExp(r'<p[^>]*class="[^"]*mbn[^"]*"[^>]*>(.*?)</p>', dotAll: true),
      RegExp(r'<div[^>]*class="[^"]*mbn[^"]*"[^>]*>(.*?)</div>', dotAll: true),
    ];
    for (final re in patterns) {
      for (final m in re.allMatches(html)) {
        var t = m.group(1) ?? '';
        t = t.replaceAll(RegExp(r'<[^>]+>'), ' ');
        t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
        // 去掉"点击这里返回上一页"之类的导航尾巴
        t = t.replaceFirst(RegExp(r'\s*\[?\s*点击这里.*$'), '');
        if (t.isNotEmpty && t.length <= 80) return t;
      }
    }
    return '';
  }

  /// 通用二进制下载（不校验图片魔数），用于附件。返回 (字节, Content-Type)。
  Future<(List<int>, String)> downloadBytes(String path,
      {String? referer}) async {
    await _pace();
    final response =
        await _http.get(uri(path), headers: _headers(referer: referer));
    _storeCookies(response);
    if (response.statusCode != 200) {
      throw ForumRequestException(
          ForumRequestKind.network, '附件下载失败(HTTP ${response.statusCode})');
    }
    final ctype = response.headers['content-type'] ?? '';
    if (ctype.contains('text/html')) {
      // 未登录 / 未购买 / 附件无效都会返回 HTML 提示页，不能一律报"需要登录"。
      // 提取站点真实提示（如"该附件无法读取""抱歉，您没有权限下载"）给用户。
      final msg = _extractHtmlNotice(utf8.decode(response.bodyBytes,
          allowMalformed: true));
      throw ForumRequestException(ForumRequestKind.loginRequired,
          msg.isEmpty ? '附件下载失败：站点返回了页面而非文件' : msg);
    }
    return (response.bodyBytes, ctype);
  }

  Future<List<int>> getBytes(String path, {String? referer}) async {
    await _pace();
    final response = await _http.get(uri(path),
        headers: _headers(referer: referer));
    _storeCookies(response);
    // 校验 PNG 魔数前 4 字节 89 50 4E 47（\x89PNG）。
    // 之前误写成 take(5) != '\x89PNG'（4 字符），导致永远判定失败 → 图片恒为 null。
    final bytes = response.bodyBytes;
    final isPng = bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    if (response.statusCode != 200 || !isPng) {
      throw ForumRequestException(
          ForumRequestKind.network,
          '验证码加载失败(HTTP ${response.statusCode}, ${bytes.length}B)');
    }
    return bytes;
  }

  String _decode(http.Response response) {
    // Discuz 页面多为 UTF-8，但也有 GBK 站点这里统一按 UTF-8 解码。
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<void> clearSession() async {
    _cookieJar.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cookieKey);
  }

  void close() => _http.close();
}
