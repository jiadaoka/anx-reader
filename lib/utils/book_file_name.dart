/// 书架文件名的生成规则：标题截断到 20 字，追加毫秒时间戳，并替换文件系统
/// 与部分 WebDAV 服务端不接受的字符。
///
/// 返回不含扩展名的文件名主体。
String buildBookFileStem(String title) {
  final base = title.length > 20 ? title.substring(0, 20) : title;
  return '$base-${DateTime.now().millisecondsSinceEpoch}'
      .replaceAll(RegExp(r'[<>:"/\\|?*#%&@$^+=\[\]{}`~;!]'), '_')
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
      .trim();
}
