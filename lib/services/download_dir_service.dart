// 附件下载目录服务：默认系统 Download 目录，可由用户在设置里输入/选择路径并持久化。
import 'dart:io';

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
    // 未设置过：直接用公共 Download 目录。
    // 不能用 getExternalStorageDirectory()——它返回 app 私有目录
    // /Android/data/<包名>/files，拼上 /Download 后文件管理器看不到。
    _dir = _fallback;
  }

  /// 当前目录是否为公共 Download 目录（或其子目录）。
  /// 公共目录必须走 MediaStore 写入（targetSdk 36 分区存储下 File 直写会被拒）。
  bool get isPublicDownload {
    final p = _dir.replaceAll('\\', '/');
    return p == '/storage/emulated/0/Download' ||
        p == '/sdcard/Download' ||
        p.startsWith('/storage/emulated/0/Download/') ||
        p.startsWith('/sdcard/Download/');
  }

  /// 相对公共 Download 的子目录（交给 MediaStore 的 RELATIVE_PATH）。
  String get relativeSubDir {
    final p = _dir.replaceAll('\\', '/');
    for (final root in const [
      '/storage/emulated/0/Download/',
      '/sdcard/Download/'
    ]) {
      if (p.startsWith(root)) return p.substring(root.length);
    }
    return '';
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
