import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/attendance_status.dart';
import 'package:go_router/go_router.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/class_location.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/performance_rating.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/roster/performance_record_card.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/daily_attendance/student_daily_attendance_info.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/yb_layout.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/attendance/attendance_record_card.dart';

void main() {
  testWidgets('performance card fits split view and retains edited remarks',
      (tester) async {
    final values = <String, dynamic>{
      'performanceRating': PerformanceRating.average.name
    };
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: Center(
                    child: SizedBox(
      width: 340,
      child: PerformanceRecordCard(
          studentName: '測試學生的較長姓名測試學生',
          values: values,
          onChanged: (field, value) => values[field] = value),
    ))))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), '今日專心上課');
    await tester.pumpAndSettle();
    expect(values['remarks'], '今日專心上課');
    expect(
        tester
                .widget<TextFormField>(find.byType(TextFormField))
                .controller
                ?.text ??
            tester
                .widget<TextFormField>(find.byType(TextFormField))
                .initialValue,
        '今日專心上課');
    expect(tester.takeException(), isNull);
  });
  for (final confirm in [false, true]) {
    testWidgets('failed save keeps draft page (confirmation: $confirm)',
        (tester) async {
      var saves = 0;
      var saveSucceeds = false;
      final scaffoldKey = GlobalKey<ScaffoldState>();
      final router = GoRouter(initialLocation: '/edit', routes: [
        GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('home destination'))),
        GoRoute(
            path: '/edit',
            builder: (_, __) => YbLayout(
                  scaffoldKey: scaffoldKey,
                  title: '編輯',
                  showSaveConfirmation: confirm,
                  onBeforeExit: () async {
                    saves++;
                    return saveSucceeds;
                  },
                  child: const Text('unsaved draft'),
                )),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      if (confirm) {
        await tester.tap(find.byTooltip('返回'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(saves, 0);
      }
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      if (confirm) {
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();
      }
      expect(find.text('unsaved draft'), findsOneWidget);
      expect(saves, 1);
      saveSucceeds = true;
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      if (confirm) {
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();
      }
      expect(find.text('home destination'), findsOneWidget);
      expect(saves, 2);
      expect(tester.takeException(), isNull);
    });
  }

  for (final dark in [false, true]) {
    testWidgets(
        'attendance leave reason and status pills work in narrow card dark=$dark',
        (tester) async {
      final record = StudentDailyAttendanceRecord('fixture', '測試學生的較長姓名',
          ClassLocation.values.first, AttendanceStatus.leave);
      addTearDown(record.attendanceStatusNotifier.dispose);
      addTearDown(record.leaveReasonNotifier.dispose);
      await tester.pumpWidget(MaterialApp(
          theme: SystemTheme(defaultDesignThemes().first, dark).materialTheme(),
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Center(
                      child: SizedBox(
            width: 300,
            child: AttendanceRecordCard(record,
                attendStatusNotifier: record.attendanceStatusNotifier),
          ))))));
      await tester.pumpAndSettle();
      // 請假原因：選「其他」才出現輸入欄（FB-A4 #35）。
      await tester.tap(find.widgetWithText(InkWell, '其他'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '家庭活動');
      expect(record.leaveReasonNotifier.value, '家庭活動');
      // 狀態膠囊：一次點擊即切換，請假以外收起原因欄。
      await tester.tap(find.widgetWithText(InkWell, '出席'));
      await tester.pumpAndSettle();
      expect(record.attendanceStatusNotifier.value, AttendanceStatus.attend);
      expect(find.byType(TextFormField), findsNothing);
      await tester.tap(find.widgetWithText(InkWell, '缺席'));
      await tester.pumpAndSettle();
      expect(record.attendanceStatusNotifier.value, AttendanceStatus.absent);
      // 每個狀態選項的觸控範圍至少 44 logical pixels。
      // 校車缺席依 FB-A3（#34）不再列出，只檢查畫面上實際提供的選項。
      for (final status in AttendanceStatus.values
          .where((s) => s != AttendanceStatus.busAbsent)) {
        final size = tester.getSize(find.widgetWithText(InkWell, status.label));
        expect(size.height, greaterThanOrEqualTo(44), reason: status.label);
        expect(size.width, greaterThanOrEqualTo(44), reason: status.label);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
