import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widgetbook_gallery/usecases/roster_components.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';

Map<String, Object> compareBounds(Rect actual, Map<String, dynamic> expected,
    {double tolerance = 1}) {
  final values = <String, double>{
    'x': actual.left, 'y': actual.top,
    'width': actual.width, 'height': actual.height,
  };
  final deltas = {
    for (final entry in values.entries)
      entry.key: entry.value - (expected[entry.key] as num).toDouble()
  };
  return {'actual': values, 'delta': deltas,
    'pass': deltas.values.every((value) => value.abs() <= tolerance)};
}

void main() {
  test('geometry gate includes exactly one logical pixel, rejects larger errors', () {
    const expected = {'x': 0, 'y': 0, 'width': 100, 'height': 100};
    expect(compareBounds(const Rect.fromLTWH(1, -1, 101, 99), expected)['pass'], true);
    expect(compareBounds(const Rect.fromLTWH(1.01, 0, 100, 100), expected)['pass'], false);
  });

  for (final name in ['ready', 'loading', 'empty', 'error']) {
    testWidgets('real history preview: $name', (tester) async {
      final baseline = jsonDecode(File('test/fixtures/devfest/ready.json').readAsStringSync())
          as Map<String, dynamic>;
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final theme = SystemTheme(defaultDesignThemes().firstWhere((t) => t.id == 'caramel'), false);
      const canvasKey = Key('devfest-canvas');
      await tester.pumpWidget(MaterialApp(
        theme: theme.materialTheme(),
        home: Scaffold(
          backgroundColor: theme.color('secondary'),
          body: RepaintBoundary(
            key: canvasKey,
            child: historyPreviewContent(historyPreviewState(
                loading: name == 'loading', empty: name == 'empty', error: name == 'error')),
          ),
        ),
      ));
      // Loading has an animated progress indicator; do not pumpAndSettle.
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(canvasKey)), const Size(1024, 768));
      if (name == 'ready') expect(find.text('暫算出席率 80.0%'), findsOneWidget);
      if (name == 'loading') expect(find.byType(CircularProgressIndicator), findsOneWidget);
      if (name == 'empty') expect(find.text('這個月份尚無每日紀錄'), findsOneWidget);
      if (name == 'error') expect(find.text('載入失敗，請重試'), findsOneWidget);
      final measured = <String, Object>{};
      if (name == 'ready') {
        final origin = tester.getTopLeft(find.byKey(canvasKey));
        for (final entry in (baseline['geometry'] as Map<String,dynamic>).entries) {
          final target = find.byKey(Key(entry.key));
          if (target.evaluate().length != 1) {
            measured[entry.key] = {'status':'BLOCKED','reason':'missing or nonunique target'};
          } else {
            final rect = tester.getRect(target).shift(-origin);
            measured[entry.key] = compareBounds(rect, entry.value as Map<String,dynamic>);
          }
        }
      }
      final geometryStatus = name != 'ready' || measured.isEmpty ||
          measured.values.any((v) => (v as Map)['status'] == 'BLOCKED')
          ? 'BLOCKED'
          : measured.values.every((v) => (v as Map)['pass'] == true) ? 'PASS' : 'FAIL';
      if (Platform.environment['DEVFEST_CAPTURE'] == '1') {
        await tester.runAsync(() async {
          final output = Directory('build/devfest-evidence')..createSync(recursive: true);
          final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(canvasKey));
          final image = await boundary.toImage(pixelRatio: 1);
          try {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            if (png == null) throw StateError('PNG capture failed');
            File('${output.path}/$name.png').writeAsBytesSync(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
          } finally {
            image.dispose();
          }
          File('${output.path}/$name.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
            'state':name, 'viewport':{'width':1024,'height':768,'dpr':1},
            'geometry':measured,'geometryStatus':geometryStatus,
            'visualStatus':'BLOCKED','overallStatus':geometryStatus == 'FAIL' ? 'FAIL' : 'BLOCKED',
            'reason':'Flutter widget-test font and full node coverage not validated; use browser canvas for visual review.',
          }));
        });
      }
      // A passing harness test is NOT a passing Figma acceptance gate.
      await tester.pumpWidget(const SizedBox());
    });
  }
}
