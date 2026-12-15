// 浏览历史：只在手机端真正打开帖子详情时写入，列表页/搜索结果不算。
import '../models/forum_models.dart';
import 'local_list_store.dart';

class HistoryService extends LocalListStore<HistoryItem> {
  HistoryService() : super('sxsy_history_v1');

  static final instance = HistoryService();

  /// 最多保留 200 条，避免无限增长。
  @override
  int get maxItems => 200;

  @override
  Map<String, dynamic> toJson(HistoryItem item) => item.toJson();

  @override
  HistoryItem fromJson(Map<String, dynamic> json) =>
      HistoryItem.fromJson(json);

  @override
  String idOf(HistoryItem item) => item.tid;
}
