import 'dart:io';

import 'package:anx_reader/main.dart';
import 'package:anx_reader/service/book.dart';
import 'package:anx_reader/utils/get_path/get_temp_dir.dart';
import 'package:anx_reader/utils/log/common.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:share_handler/share_handler.dart';

/// 分享进来的文件归第三方所有，先复制到临时目录再交给导入流程。
Future<File?> _copyToTemp(File source) async {
  try {
    final dir = await getAnxTempDir();
    final target = File(
      '${dir.path}${Platform.pathSeparator}${DateTime.now().microsecondsSinceEpoch}_${p.basename(source.path)}',
    );
    return await source.copy(target.path);
  } catch (e) {
    AnxLog.warning('share: failed to copy attachment ${source.path}. $e');
    return null;
  }
}

void receiveShareIntent(WidgetRef ref) {
  final handler = ShareHandlerPlatform.instance;

  // receive sharing intent
  Future<void> handleShare(SharedMedia? media) async {
    AnxLog.info('share: Receive share intent called, ${media?.content}');
    if (media == null ||
        media.attachments == null ||
        media.attachments!.isEmpty) {
      AnxLog.info('share: Receive share intent: no media or empty');
      return;
    }
    AnxLog.info(
        'share: Receive share intent: ${media.attachments!.map((e) => e?.path).join(', ')}');

    List<File> files = [];
    for (var item in media.attachments!) {
      if (item != null && item.path.isNotEmpty) {
        final copy = await _copyToTemp(File(item.path));
        if (copy != null) {
          files.add(copy);
        }
      }
    }
    if (files.isEmpty) {
      return;
    }
    importBookList(files, navigatorKey.currentContext!, ref);
    handler.resetInitialSharedMedia();
  }

  handler.sharedMediaStream.listen((SharedMedia media) {
    handleShare(media);
  }, onError: (err) {
    AnxLog.severe('share: Receive share intent');
  });

  handler.getInitialSharedMedia().then((media) {
    handleShare(media);
  }, onError: (err) {
    AnxLog.severe('share: Receive share intent');
  });
}
