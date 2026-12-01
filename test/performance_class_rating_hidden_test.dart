import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/performance_rating.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/roster/performance_record_card.dart';

/// FB-A5 (#36)：每日表現不再顯示「上課表現」；FB-A12 (#66) 四科也不再顯示。既有分數保留。
void main() {
  Future<void> pumpCard(
      WidgetTester tester, Map<String, dynamic> values) async {
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: Scaffold(
            body: SingleChildScrollView(
                child: PerformanceRecordCard(
                    studentName: '測試學生',
                    values: values,
                    onChanged: (field, value) => values[field] = value)))));
    await tester.pumpAndSettle();
  }

  testWidgets('class performance and the four subjects are hidden',
      (tester) async {
    await pumpCard(tester, {});
    for (final retired in ['上課表現', '數學', '國文', '英文', '社會']) {
      expect(find.text(retired), findsNothing, reason: retired);
    }
    expect(find.text('整體表現'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing other fields keeps an old class performance score',
      (tester) async {
    final values = <String, dynamic>{
      'performanceRating': PerformanceRating.average.name,
      'classPerformanceRating': 4,
    };
    await pumpCard(tester, values);
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), '今天作業寫得很快');
    await tester.pumpAndSettle();
    expect(values['remarks'], '今天作業寫得很快');
    expect(values['classPerformanceRating'], 4);
  });

  test('class performance and the four subjects are retired', () {
    expect(PerformanceRecordCard.retiredMetrics, {
      'classPerformanceRating',
      'mathPerformanceRating',
      'chinesePerformanceRating',
      'englishPerformanceRating',
      'socialPerformanceRating',
    });
    // 標籤仍保留，核對修改的對話框與歷史舊資料還用得到。
    expect(PerformanceRecordCard.metrics['classPerformanceRating'], '上課表現');
  });
}
