// 板块屏蔽：持久化用户隐藏的版块 fid（设置页可切换）。
import 'package:shared_preferences/shared_preferences.dart';

class BlockedForumsService {
  BlockedForumsService._();
  static final instance = BlockedForumsService._();

  static const _key = 'sxsy_blocked_fids';
  SharedPreferences? _prefs;
  final Set<String> _blocked = <String>{};

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    _blocked.clear();
    _blocked.addAll(_prefs!.getStringList(_key) ?? const <String>[]);
  }

  bool isBlocked(String fid) => _blocked.contains(fid);

  Set<String> get blocked => Set.unmodifiable(_blocked);

  Future<void> setBlocked(String fid, bool blocked) async {
    if (blocked) {
      _blocked.add(fid);
    } else {
      _blocked.remove(fid);
    }
    await _save();
  }

  Future<void> toggle(String fid) async => setBlocked(fid, !isBlocked(fid));

  Future<void> clear() async {
    _blocked.clear();
    await _save();
  }

  Future<void> _save() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setStringList(_key, _blocked.toList());
  }
}
