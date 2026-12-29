import 'dart:convert';
import 'dart:typed_data';

import 'package:anx_reader/service/convert_to_epub/txt/txt_content_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pngBytes = base64Decode('iVBORw0KGgo=');
  final pngBase64 = base64Encode(pngBytes);
  final pngDataUri = 'data:image/png;base64,$pngBase64';

  TxtContentRenderer offlineRenderer() =>
      TxtContentRenderer(fetchImage: (uri, maxBytes) async => null);

  group('TxtContentRenderer', () {
    test('把 base64 位图嵌入原位并把普通文字保留为段落', () async {
      final renderer = TxtContentRenderer();

      final paragraphs = await renderer.renderParagraphs(
        '前文\n<img src="$pngDataUri" alt="插图">\n后文',
      );

      expect(paragraphs, [
        '<p>前文</p>',
        '<p class="txt-image"><img src="../images/txt-image-1.png" alt="插图" /></p>',
        '<p>后文</p>',
      ]);
      expect(renderer.images, hasLength(1));
      expect(renderer.images.single.id, 'txt-image-1');
      expect(renderer.images.single.mediaType, 'image/png');
      expect(renderer.images.single.bytes, pngBytes);
    });

    test('只识别图片标签，行内图片保留在文字中且不携带其他属性', () async {
      final renderer = TxtContentRenderer();
      final jpeg = base64Encode([0xff, 0xd8, 0xff, 0xe0]);

      final paragraphs = await renderer.renderParagraphs(
        '<span>前文</span><IMG SRC="data:image/jpeg;base64,$jpeg" onerror="bad()">后文',
      );

      expect(paragraphs, [
        '<p>&lt;span&gt;前文&lt;/span&gt;<img src="../images/txt-image-1.jpg" />后文</p>',
      ]);
      expect(renderer.images.single.mediaType, 'image/jpeg');
    });

    test('支持跨行的图片标签并转义 alt', () async {
      final renderer = TxtContentRenderer();

      final paragraphs = await renderer.renderParagraphs(
        "<IMG\n SRC='$pngDataUri'\n ALT='A &amp; B'>",
      );

      expect(paragraphs, [
        '<p class="txt-image"><img src="../images/txt-image-1.png" alt="A &amp; B" /></p>',
      ]);
    });

    test('不支持的地址和无效图片保留原文', () async {
      final svgDataUri =
          'data:image/svg+xml;base64,${base64Encode(utf8.encode('<svg/>'))}';
      final unsupported = [
        '<img src="images/001.jpg">',
        '<img src="data:image/png;base64,@@@">',
        '<img src="$svgDataUri">',
        '<img alt="没有来源">',
        '<img src="file:///tmp/a.png">',
      ];

      for (final source in unsupported) {
        final renderer = offlineRenderer();
        expect(
          await renderer.renderParagraphs(source),
          ['<p>${escapeEpubXml(source)}</p>'],
        );
        expect(renderer.images, isEmpty);
      }
    });

    test('远程图片在转换时下载并按实际格式嵌入', () async {
      final fetchCalls = <Uri>[];
      final renderer = TxtContentRenderer(
        fetchImage: (uri, maxBytes) async {
          fetchCalls.add(uri);
          return pngBytes;
        },
      );

      final paragraphs = await renderer.renderParagraphs(
        '<img src="https://images.example.com/a.png?w=600&amp;h=300" alt="远程">',
      );

      expect(paragraphs, [
        '<p class="txt-image"><img src="../images/txt-image-1.png" alt="远程" /></p>',
      ]);
      expect(renderer.images.single.mediaType, 'image/png');
      expect(
        fetchCalls.single.toString(),
        'https://images.example.com/a.png?w=600&h=300',
      );
    });

    test('协议相对地址按 HTTPS 下载，相同地址只下载一次', () async {
      var fetchCount = 0;
      final renderer = TxtContentRenderer(
        fetchImage: (uri, maxBytes) async {
          fetchCount++;
          expect(uri.scheme, 'https');
          return pngBytes;
        },
      );
      const tag = '<img src="//cdn.example.com/a.png">';

      await renderer.renderParagraphs(tag);
      final paragraphs = await renderer.renderParagraphs(tag);

      expect(fetchCount, 1);
      expect(renderer.images, hasLength(1));
      expect(
        paragraphs,
        [
          '<p class="txt-image"><img src="../images/txt-image-1.png" /></p>',
        ],
      );
    });

    test('远程图片下载失败或不是图片时保留原文且不重复请求', () async {
      var fetchCount = 0;
      final renderer = TxtContentRenderer(
        fetchImage: (uri, maxBytes) async {
          fetchCount++;
          return Uint8List.fromList(utf8.encode('<html>not an image</html>'));
        },
      );
      const tag = '<img src="http://example.com/a.jpg" alt="旧图">';

      expect(
        await renderer.renderParagraphs(tag),
        ['<p>${escapeEpubXml(tag)}</p>'],
      );
      expect(await renderer.renderParagraphs(tag), [
        '<p>${escapeEpubXml(tag)}</p>',
      ]);
      expect(fetchCount, 1);
      expect(renderer.images, isEmpty);
    });

    test('超过图片数量上限的标签保留原文', () async {
      final renderer = offlineRenderer();
      final tag = '<img src="$pngDataUri">';
      for (var i = 0; i < 100; i++) {
        await renderer.renderParagraphs(tag);
      }

      expect(renderer.images, hasLength(100));
      expect(await renderer.renderParagraphs(tag), [
        '<p>${escapeEpubXml(tag)}</p>',
      ]);
      expect(renderer.images, hasLength(100));
    });
  });
}
