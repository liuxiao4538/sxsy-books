// 首页"速览"设置页（对应参考图五）：显示行数 / 栏目开关 / 恢复默认。
import 'package:flutter/material.dart';

import '../../services/quick_view_settings_service.dart';

class QuickViewSettingsScreen extends StatefulWidget {
  const QuickViewSettingsScreen({super.key});
  @override
  State<QuickViewSettingsScreen> createState() =>
      _QuickViewSettingsScreenState();
}

class _QuickViewSettingsScreenState extends State<QuickViewSettingsScreen> {
  final _settings = QuickViewSettingsService.instance;

  Future<void> _pickLines() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('显示行数'),
        children: [6, 8, 10, 12]
            .map((n) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, n),
                  child: Row(
                    children: [
                      Text('$n 行'),
                      if (n == _settings.lines)
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(Icons.check, size: 18),
                        ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
    if (picked != null) {
      await _settings.setLines(picked);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('速览'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child:
                Text('显示', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.format_list_bulleted),
              title: const Text('显示行数'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${_settings.lines} 行',
                      style: const TextStyle(color: Colors.grey)),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
              onTap: _pickLines,
            ),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child:
                Text('栏目', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ),
          Card(
            child: Column(
              children: [
                for (final title in QuickViewSettingsService.allColumns)
                  SwitchListTile(
                    secondary: const Icon(Icons.view_column_outlined),
                    title: Text(title),
                    subtitle: const Text('原站默认',
                        style: TextStyle(fontSize: 11)),
                    value: _settings.isVisible(title),
                    onChanged: (v) async {
                      await _settings.setColumn(title, v);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: TextButton(
              onPressed: () async {
                await _settings.reset();
                if (mounted) setState(() {});
              },
              child: const Text('恢复默认'),
            ),
          ),
        ],
      ),
    );
  }
}
