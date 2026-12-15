// 首页"速览"显示设置：显示行数 + 栏目开关（原站默认四栏）。
import 'package:shared_preferences/shared_preferences.dart';

class QuickViewSettingsService {
  QuickViewSettingsService._();
  static final instance = QuickViewSettingsService._();

  static const _keyLines = 'sxsy_quickview_lines_v1';
  static const _keyHidden = 'sxsy_quickview_hidden_v1';

  static const defaultLines = 8;
  static const allColumns = [
    '最新主题',
    '最新回复',
    '论坛热帖',
    '精华帖子',
  ];

  int lines = defaultLines;
  List<String> hidden = [];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    lines = prefs.getInt(_keyLines) ?? defaultLines;
    hidden = prefs.getStringList(_keyHidden) ?? [];
  }

  bool isVisible(String title) => !hidden.contains(title);

  Future<void> setLines(int value) async {
    lines = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLines, value);
  }

  Future<void> setColumn(String title, bool visible) async {
    hidden = [
      ...hidden.where((t) => t != title),
      if (!visible) title,
    ];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyHidden, hidden);
  }

  Future<void> reset() async {
    lines = defaultLines;
    hidden = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyLines);
    await prefs.remove(_keyHidden);
  }
}
