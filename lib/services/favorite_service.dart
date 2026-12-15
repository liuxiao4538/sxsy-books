// 我的收藏：帖子详情页收藏按钮与底部"收藏"tab 共用这一份数据。
import '../models/forum_models.dart';
import 'local_list_store.dart';

class FavoriteService extends LocalListStore<FavoriteItem> {
  FavoriteService() : super('sxsy_favorites_v1');

  static final instance = FavoriteService();

  @override
  Map<String, dynamic> toJson(FavoriteItem item) => item.toJson();

  @override
  FavoriteItem fromJson(Map<String, dynamic> json) =>
      FavoriteItem.fromJson(json);

  @override
  String idOf(FavoriteItem item) => item.tid;

  /// 切换收藏，返回切换后的状态（true=已收藏）。
  Future<bool> toggle(FavoriteItem item) async {
    if (contains(item.tid)) {
      await remove(item.tid);
      return false;
    }
    await add(item);
    return true;
  }
}
