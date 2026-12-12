import 'dart:math';

/// 把字节数格式化成带单位的可读文本。
String formatFileSize(int bytes) {
  if (bytes <= 0) {
    return '0 B';
  }
  const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
  final index = (log(bytes) / log(1024)).floor();
  return '${(bytes / pow(1024, index)).toStringAsFixed(2)} ${suffixes[index]}';
}
