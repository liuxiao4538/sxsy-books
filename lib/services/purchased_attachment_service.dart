// 已购买附件本地记录：aid（数字附件ID）集合。
// 站点的"付费已购"附件会去掉 attachpay 购买链接、改为可直接下载的 mod=attachment，
// 但解析/网络偶发失败时，凭这份本地记录仍可判定"已购买"，避免在 APP 内二次扣费。
import 'package:shared_preferences/shared_preferences.dart';

class PurchasedAttachmentService {
  PurchasedAttachmentService._();
  static final instance = PurchasedAttachmentService._();

  static const _key = 'sxsy_purchased_attachment_aids_v1';
  final Set<String> _aids = <String>{};

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _aids
      ..clear()
      ..addAll(prefs.getStringList(_key) ?? <String>{});
  }

  bool contains(String aid) => aid.isNotEmpty && _aids.contains(aid);

  bool containsAny(Iterable<String> aids) => aids.any(contains);

  Future<void> markPurchased(String aid) async {
    if (aid.isEmpty) return;
    _aids.add(aid);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _aids.toList());
  }
}
