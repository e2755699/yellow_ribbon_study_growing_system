import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/attendance_status.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/attendance/attendance_record_card.dart';

/// FB-A4 (#35)：請假原因改成事假／病假／喪假／其他。
class _Harness {
  AttendanceStatus? status;
  String reason;
  _Harness(this.status, this.reason);

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, setState) => SingleChildScrollView(
                    child: AttendanceRecordCard.data(
                        studentName: '測試學生',
                        status: status,
                        leaveReason: reason,
                        onStatusChanged: (next) => setState(() {
                              status = next;
                              // 與正式流程相同：離開請假時清掉原因。
                              if (next != AttendanceStatus.leave) reason = '';
                            }),
                        onReasonChanged: (value) =>
                            setState(() => reason = value)))))));
    await tester.pumpAndSettle();
  }
}

void main() {
  Finder pill(String label) => find.widgetWithText(InkWell, label);

  testWidgets('preset reason is stored with one tap', (tester) async {
    final h = _Harness(AttendanceStatus.leave, '');
    await h.pump(tester);
    for (final label in ['事假', '病假', '喪假', '其他']) {
      expect(pill(label), findsOneWidget, reason: label);
    }
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(pill('病假'));
    await tester.pumpAndSettle();
    expect(h.reason, '病假');
    expect(find.byType(TextFormField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('其他 shows a text field and stores the typed reason',
      (tester) async {
    final h = _Harness(AttendanceStatus.leave, '病假');
    await h.pump(tester);
    await tester.tap(pill('其他'));
    await tester.pumpAndSettle();
    expect(h.reason, '');
    await tester.enterText(find.byType(TextFormField), '家庭旅遊');
    await tester.pumpAndSettle();
    expect(h.reason, '家庭旅遊');
    expect(find.byType(TextFormField), findsOneWidget);
    // 改回預設原因時收起輸入欄。
    await tester.tap(pill('事假'));
    await tester.pumpAndSettle();
    expect(h.reason, '事假');
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('old free-text reason shows as 其他 with the original text',
      (tester) async {
    final h = _Harness(AttendanceStatus.leave, '家庭活動');
    await h.pump(tester);
    expect(find.widgetWithText(TextFormField, '家庭活動'), findsOneWidget);
    expect(h.reason, '家庭活動');
  });

  testWidgets('leaving 請假 clears the reason', (tester) async {
    final h = _Harness(AttendanceStatus.leave, '病假');
    await h.pump(tester);
    await tester.tap(pill('出席'));
    await tester.pumpAndSettle();
    expect(h.status, AttendanceStatus.attend);
    expect(h.reason, '');
    expect(pill('病假'), findsNothing);
  });

  testWidgets('read-only card cannot change the reason', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: const Scaffold(
            body: AttendanceRecordCard.data(
                studentName: '測試學生',
                status: AttendanceStatus.leave,
                leaveReason: '病假'))));
    await tester.pumpAndSettle();
    await tester.tap(pill('事假'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
