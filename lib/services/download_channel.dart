// 公共 Download 写入通道：通过原生 MediaStore.Downloads 保存附件，
// 确保 targetSdk 36 分区存储下也能写进公共下载目录、文件管理器可见。
import 'package:flutter/services.dart';

class DownloadChannel {
  DownloadChannel._();
  static final DownloadChannel instance = DownloadChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.sxsy.sxsy_client/downloader');

  /// 把字节写入公共 Download（可指定相对子目录），返回真实文件路径。
  /// 原生端负责 MediaStore 插入与流写入；失败时抛 PlatformException。
  Future<String> saveBytes({
    required String fileName,
    required Uint8List bytes,
    String subDir = '',
  }) async {
    final result = await _channel.invokeMethod<String>('saveToDownloads', {
      'fileName': fileName,
      // Uint8List 经 StandardMessageCodec 编码为原生 byte[]，大文件高效传输；
      // 用 List<int> 会编码成大量整数对象，几十 MB 附件会 OOM。
      'bytes': bytes,
      'subDir': subDir,
    });
    return result ?? '';
  }
}
