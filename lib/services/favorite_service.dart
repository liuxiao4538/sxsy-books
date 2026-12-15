// 我的收藏：帖子详情页收藏按钮与底部"收藏"tab 共用这一份数据。
import 'package:flutter/foundation.dart';

import '../models/forum_models.dart';
import 'local_list_store.dart';

class FavoriteService extends LocalListStore<FavoriteItem> {
  FavoriteService() : super('sxsy_favorites_v1');

  static final instance = FavoriteService();

  /// 收藏数据变更版本号：init/add/remove/clear 后自增。
  /// 收藏 tab 用它驱动 ValueListenableBuilder，实现"帖子详情页收藏后立即出现在收藏列表"。
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  @override
  Future<void> init() async {
    await super.init();
    revision.value++;
  }

  @override
  Future<void> add(FavoriteItem item) async {
    await super.add(item);
    revision.value++;
  }

  @override
  Future<void> remove(String id) async {
    await super.remove(id);
    revision.value++;
  }

  @override
  Future<void> clear() async {
    await super.clear();
    revision.value++;
  }

  @override
  Map<String, dynamic> toJson(FavoriteItem item) => item.toJson();

  @override
  FavoriteItem fromJson(Map<String, dynamic> json) =>
      FavoriteItem.fromJson(json);

  @override
  String idOf(FavoriteItem item) => item.tid;

  /// 切换收藏，返回切换后的状态（true=已收藏）。
  /// 内部走 add/remove，二者都会自增 revision 通知 UI 即时刷新。
  Future<bool> toggle(FavoriteItem item) async {
    if (contains(item.tid)) {
      await remove(item.tid);
      return false;
    }
    await add(item);
    return true;
  }
}
