// 完工證明截圖共用工具：只用測試資料，不連 Firebase。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

const evidenceOut = String.fromEnvironment('EVIDENCE_OUT');
const evidenceLabel =
    String.fromEnvironment('EVIDENCE_LABEL', defaultValue: 'after');
const shotKey = Key('evidence-shot');
const evidenceSizes = [Size(1194, 834), Size(834, 1194), Size(507, 768)];

String sizeName(Size size) => '${size.width.toInt()}x${size.height.toInt()}';

Future<void> loadEvidenceFonts() async {
  final cjk = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf')
      .readAsBytesSync();
  await (FontLoader('Roboto')
        ..addFont(Future.value(ByteData.view(cjk.buffer))))
      .load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
      .readAsBytesSync();
  await (FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.buffer))))
      .load();
}

/// 測試環境裡未載入的字型會畫成方塊；截圖前把非圖示文字改用已載入的中文字型。
InlineSpan withCjkFont(InlineSpan span) {
  if (span is! TextSpan) return span;
  final style = span.style;
  return TextSpan(
    text: span.text,
    style: (style?.fontFamily ?? '').contains('Icons')
        ? style
        : (style ?? const TextStyle()).copyWith(fontFamily: 'Roboto'),
    children: span.children?.map(withCjkFont).toList(),
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

Future<void> shot(WidgetTester tester, String name) async {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    paragraph.text = withCjkFont(paragraph.text);
  }
  for (final editable in tester.allRenderObjects.whereType<RenderEditable>()) {
    final text = editable.text;
    if (text != null) editable.text = withCjkFont(text);
  }
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$evidenceOut/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// 把 [target] 拖到距離畫面頂端約 [top] 的位置。
Future<void> placeAt(WidgetTester tester, Finder target, double top) async {
  final scrollable =
      find.ancestor(of: target, matching: find.byType(Scrollable)).first;
  for (var i = 0; i < 40; i++) {
    final delta = tester.getRect(target).top - top;
    if (delta.abs() < 40) return;
    await tester.drag(scrollable, Offset(0, delta > 0 ? -150 : 150),
        warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

Future<void> pumpEvidence(WidgetTester tester, Size size, Widget home) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: ScreenUtilInit(
          designSize: const Size(2360, 1640),
          builder: (_, __) =>
              MaterialApp(debugShowCheckedModeBanner: false, home: home))));
  await tester.pumpAndSettle();
}
