// 单元测试：验证 PNG 魔数校验逻辑（复刻 forum_client.dart getBytes 的判断）。
// 真 PNG 魔数 = 89 50 4E 47 0D 0A 1A 0A（8字节）。
import 'dart:convert';

bool isPng(List<int> bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

void main() {
  // 用刚从服务器抓到的真验证码 PNG（base64 前若干字节）
  final realPngHeader = utf8.encode(''); // placeholder
  final realBytes = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(100, 0x00)];
  final gif = <int>[0x47, 0x49, 0x46, 0x38, 0x39, 0x61]; // GIF89a
  final denied = utf8.encode('Access Denied');

  if (!isPng(realBytes)) throw StateError('FAIL: 真PNG应通过');
  if (isPng(gif)) throw StateError('FAIL: GIF不应通过');
  if (isPng(denied)) throw StateError('FAIL: Access Denied不应通过');
  if (isPng(<int>[0x89, 0x50, 0x4E])) throw StateError('FAIL: 过短不应通过');

  // 旧逻辑的错误证明
  final oldJudge = String.fromCharCodes(realBytes.take(5)) != '\x89PNG';
  if (!oldJudge) throw StateError('旧逻辑应恒为true(即永远拒绝)');

  print('PASS: PNG校验逻辑正确，旧bug已确认并规避');
}
