import 'dart:io';

import 'package:anx_reader/utils/get_path/get_base_path.dart';
import 'package:anx_reader/utils/log/common.dart';
import 'package:uuid/uuid.dart';

/// 导入时保留的原始 TXT 副本。
///
/// 副本落在应用内独立目录，不参与同步、本地备份与存储迁移，也不计入占用统计；
/// 读取前一律用 [isUsable] 校验，副本缺失或不可读时按无副本处理。
class TxtSourceStore {
  TxtSourceStore._();

  static const String _dirName = 'txt_source';

  /// 把 [sourcePath] 复制进副本目录，返回应用内相对路径；失败返回 null。
  static Future<String?> copyIntoStore(String sourcePath) async {
    try {
      final dir = getTxtSourceDir();
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final fileName = '${const Uuid().v4()}.txt';
      final target = File('${dir.path}${Platform.pathSeparator}$fileName');
      await File(sourcePath).copy(target.path);
      return '$_dirName/$fileName';
    } catch (e) {
      AnxLog.warning('TxtSourceStore: failed to keep a copy. $e');
      return null;
    }
  }

  static Future<bool> isUsable(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) {
      return false;
    }
    try {
      final file = File(getBasePath(relativePath));
      if (!await file.exists()) {
        return false;
      }
      final handle = await file.open();
      await handle.close();
      return true;
    } catch (e) {
      AnxLog.warning('TxtSourceStore: copy is not readable. $e');
      return false;
    }
  }

  static Future<int?> sizeOf(String? relativePath) async {
    if (!await isUsable(relativePath)) {
      return null;
    }
    try {
      return await File(getBasePath(relativePath!)).length();
    } catch (e) {
      AnxLog.warning('TxtSourceStore: failed to read copy size. $e');
      return null;
    }
  }

  static Future<void> delete(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) {
      return;
    }
    try {
      final file = File(getBasePath(relativePath));
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      AnxLog.warning('TxtSourceStore: failed to delete copy. $e');
    }
  }
}
