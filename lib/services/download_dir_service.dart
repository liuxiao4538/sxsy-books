// 附件下载目录服务：默认系统 Download 目录，可由用户在设置里输入/选择路径并持久化。
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DownloadDirService {
  DownloadDirService._();
  static final DownloadDirService instance = DownloadDirService._();

  static const _key = 'attachment_download_dir';
  static const _fallback = '/storage/emulated/0/Download';

  String _dir = _fallback;
  String get dir => _dir;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null && saved.isNotEmpty) {
      _dir = saved;
      return;
    }
    // 未设置过：探测外部存储 Download 目录作为默认
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        final candidate = Directory('${ext.path}/Download');
        _dir = candidate.path;
      }
    } catch (_) {}
  }

  Future<void> setDir(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    _dir = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, trimmed);
  }

  Future<void> reset() async {
    _dir = _fallback;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// 返回可直接使用的下载目录（确保存在）。
  Future<Directory> resolved() async {
    final d = Directory(_dir);
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    return d;
  }
}
