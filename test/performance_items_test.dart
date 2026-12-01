import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/homework_status.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/roster/performance_record_card.dart';

/// FB-A12 (#66)：每日表現改成整體表現、課業完成度、學習態度、情緒表現、
/// 人際互動、活動參與，加上備註與品格標籤；四科不再顯示，舊分數保留。
void main() {
  Future<void> pumpCard(WidgetTester tester, Map<String, dynamic> values,
      {double width = 600}) async {
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: Scaffold(
            body: SingleChildScrollView(
                child: Center(
                    child: SizedBox(
                        width: width,
                        child: StatefulBuilder(
                            builder: (context, setState) =>
                                PerformanceRecordCard(
                                    studentName: '測試學生',
                                    values: values,
                                    onChanged: (field, value) => setState(
                                        () => values[field] = value)))))))));
    await tester.pumpAndSettle();
  }

  Finder pill(String segment, String label) => find.descendant(
      of: find.byKey(Key('performance-$segment')), matching: find.text(label));

  testWidgets('items appear in the agreed order', (tester) async {
    tester.view.physicalSize = const Size(1194, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpCard(tester, {});
    final order = ['整體表現', '課業完成度', '學習態度', '情緒表現', '人際互動', '活動參與', '備註'];
    final tops = [
      for (final label in order) tester.getTopLeft(find.text(label).first).dy
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]), reason: order[i]);
    }
    for (final status in HomeworkStatus.values) {
      expect(pill('homeworkStatus', status.label), findsOneWidget);
    }
    expect(find.text('數學'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('homework and ratings can be chosen and cleared', (tester) async {
    tester.view.physicalSize = const Size(1194, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final values = <String, dynamic>{'mathPerformanceRating': 3};
    await pumpCard(tester, values);

    await tester.tap(pill('homeworkStatus', '缺帶'));
    await tester.pumpAndSettle();
    expect(values['homeworkStatus'], 'notBrought');
    expect(
        tester
            .getSize(find
                .ancestor(
                    of: pill('homeworkStatus', '缺帶'),
                    matching: find.byType(InkWell))
                .first)
            .height,
        greaterThanOrEqualTo(44));

    for (final (key, score) in [
      ('learningAttitudeRating', 4),
      ('emotionRating', 5),
      ('interactionRating', 2),
      ('participationRating', 1),
    ]) {
      await tester.tap(pill(key, '$score'));
      await tester.pumpAndSettle();
      expect(values[key], score, reason: key);
    }

    await tester.tap(pill('homeworkStatus', '未選'));
    await tester.tap(pill('learningAttitudeRating', '未評'));
    await tester.pumpAndSettle();
    expect(values['homeworkStatus'], isNull);
    expect(values['learningAttitudeRating'], isNull);
    // 舊的四科分數不顯示、也不被改動。
    expect(values['mathPerformanceRating'], 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unknown homework value is flagged and kept', (tester) async {
    final values = <String, dynamic>{'homeworkStatus': 'legacy-text'};
    await pumpCard(tester, values);
    expect(find.text('舊值待核對：legacy-text'), findsOneWidget);
    expect(values['homeworkStatus'], 'legacy-text');
  });

  testWidgets('read-only card shows saved choices', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: const Scaffold(
            body: SingleChildScrollView(
                child: PerformanceRecordCard(studentName: '測試學生', values: {
          'homeworkStatus': 'allDone',
          'emotionRating': 5
        })))));
    await tester.pumpAndSettle();
    expect(pill('homeworkStatus', '全部完成'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [280.0, 460.0]) {
    testWidgets('fits a narrow card $width wide', (tester) async {
      await pumpCard(tester, {}, width: width);
      expect(tester.takeException(), isNull);
      expect(
          tester
              .getSize(find.byKey(const Key('performance-homeworkStatus')))
              .width,
          lessThanOrEqualTo(width));
    });
  }
}
