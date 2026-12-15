// 本地列表持久化基类：收藏 / 浏览历史 / 我的回复共用一套 SharedPreferences 逻辑。
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class LocalListStore<T> {
  LocalListStore(this.key);

  final String key;
  final List<T> _items = [];

  List<T> get items => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;

  Map<String, dynamic> toJson(T item);
  T fromJson(Map<String, dynamic> json);
  String idOf(T item);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      _items.clear();
      return;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _items
        ..clear()
        ..addAll(decoded
            .whereType<Map<String, dynamic>>()
            .map((e) => fromJson(e)));
    } catch (_) {
      _items.clear();
    }
  }

  /// 子类扩展（如历史条数截断）后调用此方法落盘。
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        key, jsonEncode(_items.map((e) => toJson(e)).toList()));
  }

  /// 子类可覆盖以限制条数；-1 表示不限制。
  int get maxItems => -1;

  /// 最新在前，同 id 去重。
  Future<void> add(T item) async {
    final id = idOf(item);
    _items.removeWhere((e) => idOf(e) == id);
    _items.insert(0, item);
    if (maxItems > 0 && _items.length > maxItems) {
      _items.removeRange(maxItems, _items.length);
    }
    await save();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((e) => idOf(e) == id);
    await save();
  }

  Future<void> clear() async {
    _items.clear();
    await save();
  }

  bool contains(String id) => _items.any((e) => idOf(e) == id);
}
