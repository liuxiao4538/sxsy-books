// 通用表单字段提取（复用 south-plus-pro 的 ForumFormParser 理念）：
// 自动带出 formhash/loginhash 等隐藏字段，天然适配 Discuz 防 CSRF。
import 'package:html/dom.dart' as dom;

class ForumFormParser {
  const ForumFormParser();

  Map<String, String> defaults(dom.Element form) =>
      Map.fromEntries(defaultEntries(form));

  List<MapEntry<String, String>> defaultEntries(dom.Element form) {
    final fields = <MapEntry<String, String>>[];
    for (final input in form.querySelectorAll('input[name]')) {
      final name = input.attributes['name'];
      if (name == null || name.isEmpty || _disabled(input)) continue;
      final type = (input.attributes['type'] ?? '').toLowerCase();
      if (const {'submit', 'reset', 'button', 'file'}.contains(type)) continue;
      if ((type == 'radio' || type == 'checkbox') &&
          !input.attributes.containsKey('checked')) continue;
      fields.add(MapEntry(name, input.attributes['value'] ?? ''));
    }
    for (final select in form.querySelectorAll('select[name]')) {
      final name = select.attributes['name'];
      if (name == null || name.isEmpty || _disabled(select)) continue;
      final selected = select.querySelector('option[selected]') ??
          select.querySelector('option');
      if (selected == null) continue;
      fields.add(MapEntry(name, selected.attributes['value'] ?? selected.text.trim()));
    }
    for (final textarea in form.querySelectorAll('textarea[name]')) {
      final name = textarea.attributes['name'];
      if (name == null || name.isEmpty || _disabled(textarea)) continue;
      fields.add(MapEntry(name, textarea.text));
    }
    return fields;
  }

  bool _disabled(dom.Element el) => el.attributes.containsKey('disabled');
}
