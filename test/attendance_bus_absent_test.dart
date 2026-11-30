import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/attendance_status.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/attendance/attendance_record_card.dart';

/// FB-A3 (#34)：點名不再提供「校車缺席」，舊紀錄仍可顯示並改成其他狀態。
void main() {
  Future<AttendanceStatus?> Function() pumpCard(
      WidgetTester tester, AttendanceStatus? initial) {
    AttendanceStatus? status = initial;
    return () async {
      await tester.pumpWidget(MaterialApp(
          theme:
              SystemTheme(defaultDesignThemes().first, false).materialTheme(),
          home: Scaffold(
              body: StatefulBuilder(
                  builder: (context, setState) => SingleChildScrollView(
                      child: AttendanceRecordCard.data(
                          studentName: '測試學生',
                          status: status,
                          onStatusChanged: (next) =>
                              setState(() => status = next)))))));
      await tester.pumpAndSettle();
      return status;
    };
  }

  test('new records offer every status except bus absence', () {
    final labels = [
      for (final option in AttendanceRecordCard.optionsFor(null)) option.label
    ];
    expect(labels, ['未點名', '出席', '遲到', '早退', '請假', '缺席']);
    expect(
        AttendanceRecordCard.optionsFor(AttendanceStatus.attend)
            .map((o) => o.value),
        isNot(contains(AttendanceStatus.busAbsent)));
    expect(AttendanceRecordCard.statusOptions.map((o) => o.value),
        isNot(contains(AttendanceStatus.busAbsent)));
  });

  test('an old bus-absence record still lists that status', () {
    expect(
        AttendanceRecordCard.optionsFor(AttendanceStatus.busAbsent)
            .map((o) => o.value),
        contains(AttendanceStatus.busAbsent));
  });

  testWidgets('card hides bus absence for a normal record', (tester) async {
    await pumpCard(tester, null)();
    expect(find.text('校車缺席'), findsNothing);
    expect(find.widgetWithText(InkWell, '缺席'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('old bus-absence record shows it and can change to attend',
      (tester) async {
    await pumpCard(tester, AttendanceStatus.busAbsent)();
    // 狀態標籤與選項都顯示「校車缺席」。
    expect(find.text('校車缺席'), findsWidgets);
    await tester.tap(find.widgetWithText(InkWell, '出席'));
    await tester.pumpAndSettle();
    // 改成出席後，「校車缺席」選項就不再出現。
    expect(find.text('校車缺席'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
