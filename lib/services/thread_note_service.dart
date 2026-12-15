// 备注与标签：帖子本地备注/自定义标签（收藏夹共用一套数据）。
import '../models/forum_models.dart';
import 'local_list_store.dart';

class ThreadNoteService extends LocalListStore<ThreadNote> {
  ThreadNoteService() : super('sxsy_thread_notes_v1');

  static final instance = ThreadNoteService();

  @override
  Map<String, dynamic> toJson(ThreadNote item) => item.toJson();

  @override
  ThreadNote fromJson(Map<String, dynamic> json) => ThreadNote.fromJson(json);

  @override
  String idOf(ThreadNote item) => item.tid;

  Future<void> saveNote(ThreadNote item) => add(item);
}
