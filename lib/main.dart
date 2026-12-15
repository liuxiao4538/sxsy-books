import 'package:flutter/material.dart';

import 'app.dart';
import 'services/forum_repository.dart';
import 'services/site_settings_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 站点选择在仓库创建前加载，确保连接设置里切换的域名下次启动即生效。
  await SiteSettingsService.instance.init();
  final repo = ForumRepository(site: SiteSettingsService.instance.current);
  runApp(SxsyApp(repo: repo));
}
