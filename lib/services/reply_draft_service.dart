// 回复草稿：按帖子 tid 保存未发出的内容，返回重进时回填。
// 发送成功后清除；取消/返回时保留。存本地 SharedPreferences（JSON 映射，无新增依赖）。
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ReplyDraftService {
  ReplyDraftService._();
  static final ReplyDraftService instance = ReplyDraftService._();

  static const _key = 'sxsy_reply_drafts_v1';
  Map<String, String> _drafts = {};
  bool _loaded = false;

  Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded.forEach((k, v) => _drafts[k] = v.toString());
      } catch (_) {
        _drafts.clear();
      }
    }
    _loaded = true;
  }

  /// 读取某帖草稿（无则空串）。
  String get(String tid) => _drafts[tid] ?? '';

  /// 保存草稿；内容为空则删除该条。
  Future<void> save(String tid, String content) async {
    if (content.trim().isEmpty) {
      await remove(tid);
      return;
    }
    _drafts[tid] = content;
    await _persist();
  }

  /// 发送成功后清除草稿。
  Future<void> remove(String tid) async {
    _drafts.remove(tid);
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_drafts));
  }
}
