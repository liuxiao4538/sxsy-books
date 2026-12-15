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

  void _storeCookies(http.Response response) {
    final raw = response.headers['set-cookie'];
    if (raw == null) return;
    // 处理多个 Set-Cookie（http 包会合并，用逗号+空格切分）
    for (final part in raw.split(',')) {
      final segment = part.split(';').first.trim();
      final idx = segment.indexOf('=');
      if (idx <= 0) continue;
      final name = segment.substring(0, idx).trim();
      final value = segment.substring(idx + 1).trim();
      if (name.isEmpty) continue;
      if (value.isEmpty) {
        _cookieJar.remove(name);
      } else {
        _cookieJar[name] = value;
      }
    }
  }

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
      return _decode(response);
    } on SocketException catch (e) {
      throw ForumRequestException(ForumRequestKind.network, '网络连接失败：$e');
    }
  }

  Future<List<int>> getBytes(String path, {String? referer}) async {
    await _pace();
    final response = await _http.get(uri(path),
        headers: _headers(referer: referer));
    _storeCookies(response);
    if (response.statusCode != 200 ||
        String.fromCharCodes(response.bodyBytes.take(5)) != '\x89PNG') {
      throw ForumRequestException(ForumRequestKind.network, '验证码加载失败');
    }
    return response.bodyBytes;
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
