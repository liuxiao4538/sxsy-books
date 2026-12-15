// 连接设置：站点选择（主站/备用），持久化后在下次启动生效。
import 'package:shared_preferences/shared_preferences.dart';

import '../models/forum_models.dart';

class SiteSettingsService {
  SiteSettingsService._();
  static final instance = SiteSettingsService._();

  static const _key = 'sxsy_site_host_v1';
  String host = ForumSite.defaultSite.host;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null &&
        ForumSite.candidates.any((s) => s.host == saved)) {
      host = saved;
    }
  }

  ForumSite get current => ForumSite.candidates.firstWhere(
        (s) => s.host == host,
        orElse: () => ForumSite.defaultSite,
      );

  Future<void> setHost(String value) async {
    host = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }
}
