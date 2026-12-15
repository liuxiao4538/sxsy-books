// 用户资料缓存：启动/加载失败时先显示上次成功获取的用户名与积分，
// 避免"我的"页一直停在"加载中…"（用户反馈 Bug1）。
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/forum_models.dart';

class ProfileCacheService {
  ProfileCacheService._();
  static final instance = ProfileCacheService._();

  static const _key = 'sxsy_profile_cache_v1';
  UserProfile? _cached;

  UserProfile? get cached => _cached;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      _cached = UserProfile(
        username: (m['username'] ?? '').toString(),
        uid: (m['uid'] ?? '').toString(),
        group: (m['group'] ?? '').toString(),
        credits: int.tryParse('${m['credits']}') ?? 0,
        money: int.tryParse('${m['money']}') ?? 0,
        contribution: int.tryParse('${m['contribution']}') ?? 0,
        registered: (m['registered'] ?? '').toString(),
        lastVisit: (m['lastVisit'] ?? '').toString(),
      );
    } catch (_) {
      _cached = null;
    }
  }

  Future<void> save(UserProfile p) async {
    _cached = p;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key,
        jsonEncode({
          'username': p.username,
          'uid': p.uid,
          'group': p.group,
          'credits': p.credits,
          'money': p.money,
          'contribution': p.contribution,
          'registered': p.registered,
          'lastVisit': p.lastVisit,
        }));
  }
}
