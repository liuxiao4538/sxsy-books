// 搜索历史：SharedPreferences 持久化，最多保留 20 条，最新在前。
import 'package:shared_preferences/shared_preferences.dart';

class SearchHistoryService {
  SearchHistoryService._();
  static final SearchHistoryService instance = SearchHistoryService._();

  static const _key = 'sxsy_search_history';
  static const _max = 20;
  List<String> _items = [];

  List<String> get items => List.unmodifiable(_items);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _items = prefs.getStringList(_key) ?? [];
  }

  Future<void> add(String keyword) async {
    final k = keyword.trim();
    if (k.isEmpty) return;
    _items.removeWhere((e) => e == k); // 去重
    _items.insert(0, k);
    if (_items.length > _max) _items = _items.sublist(0, _max);
    await _save();
  }

  Future<void> remove(String keyword) async {
    _items.remove(keyword);
    await _save();
  }

  Future<void> clear() async {
    _items = [];
    await _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _items);
  }
}
