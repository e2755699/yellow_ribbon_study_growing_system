import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/system_settings_cubit/system_settings_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_command_failure.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_grade.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/memory_roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/settings/school_year_start_card.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/home_page/home_page_widget.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/system_settings_page.dart';

/// FB-A10 (#51)：管理者設定年級升級日（開學日）。只用合成資料。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  MemoryRosterRepository repo(String role) =>
      MemoryRosterRepository(access: RosterAccess('synthetic', role, ['a']));

  group('cubit', () {
    test('manager loads the default date, edits and saves', () async {
      final r = repo('manager');
      final cubit = SystemSettingsCubit(r, today: '2026-11-30')..start();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.status, SystemSettingsStatus.ready);
      expect(cubit.state.saved, SchoolYearStart.fallback);
      cubit.pick(const SchoolYearStart(8, 30));
      expect(cubit.state.dirty, isTrue);
      expect(await cubit.save(), isTrue);
      expect(r.schoolYearStart, const SchoolYearStart(8, 30));
      expect(cubit.state.dirty, isFalse);
      await cubit.close();
    });

    test('teacher is denied and never sees the editor', () async {
      final cubit = SystemSettingsCubit(repo('teacher'), today: '2026-11-30')
        ..start();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.status, SystemSettingsStatus.denied);
      await cubit.close();
    });

    test('failed save keeps the draft and shows a retry message', () async {
      final r = repo('manager')
        ..schoolYearSaveError = const RosterCommandFailure('unavailable');
      final cubit = SystemSettingsCubit(r, today: '2026-11-30')..start();
      await Future<void>.delayed(Duration.zero);
      cubit.pick(const SchoolYearStart(8, 30));
      expect(await cubit.save(), isFalse);
      expect(cubit.state.draft, const SchoolYearStart(8, 30));
      expect(cubit.state.error, contains('再試一次'));
      expect(r.schoolYearStart, SchoolYearStart.fallback);
      await cubit.close();
    });

    test('another iPad updates the setting live without clobbering a draft',
        () async {
      final r = repo('manager');
      final cubit = SystemSettingsCubit(r, today: '2026-11-30')..start();
      await Future<void>.delayed(Duration.zero);
      r
        ..schoolYearStart = const SchoolYearStart(8, 25)
        ..notify();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.draft, const SchoolYearStart(8, 25));
      cubit.pick(const SchoolYearStart(8, 30));
      r
        ..schoolYearStart = const SchoolYearStart(8, 28)
        ..notify();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.saved, const SchoolYearStart(8, 28));
      expect(cubit.state.draft, const SchoolYearStart(8, 30));
      await cubit.close();
    });
  });

  test('next promotion date skips today and wraps to next year', () {
    const start = SchoolYearStart(9, 1);
    expect(SchoolYearStartCard.nextPromotion('2026-08-31', start),
        DateTime(2026, 9, 1));
    expect(SchoolYearStartCard.nextPromotion('2026-09-01', start),
        DateTime(2027, 9, 1));
  });

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768)
  ]) {
    for (final dark in [false, true]) {
      testWidgets('manager saves the promotion date at $size dark=$dark',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final r = repo('manager');
        final cubit = SystemSettingsCubit(r, today: '2026-11-30')..start();
        await tester.pumpWidget(MaterialApp(
            theme:
                SystemTheme(defaultDesignThemes().first, dark).materialTheme(),
            home: BlocProvider.value(
                value: cubit, child: const SystemSettingsPage())));
        await tester.pumpAndSettle();
        expect(find.text('年級升級日（開學日）'), findsOneWidget);
        expect(find.text('每年 9 月 1 日'), findsOneWidget);
        final save = find.byKey(const Key('school-year-start-save'));
        expect(tester.widget<ElevatedButton>(save).onPressed, isNull);
        expect(
            tester
                .getSize(find.byKey(const Key('school-year-start-pick')))
                .height,
            greaterThanOrEqualTo(44));

        // 按鈕會打開日期選擇器；選定的月日交給 Cubit。
        await tester.tap(find.byKey(const Key('school-year-start-pick')));
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
        await tester.pumpAndSettle();
        cubit.pick(const SchoolYearStart(8, 30));
        await tester.pumpAndSettle();
        expect(find.text('每年 8 月 30 日'), findsOneWidget);
        expect(find.text('尚未儲存'), findsOneWidget);

        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(r.schoolYearStart, const SchoolYearStart(8, 30));
        expect(find.text('已儲存'), findsOneWidget);
        expect(find.text('年級升級日已儲存'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        // 關閉訂閱要用真實時間；在測試的假時鐘裡會一直等。
        await tester.runAsync(cubit.close);
      });
    }
  }

  testWidgets('teacher sees a lock message instead of the setting',
      (tester) async {
    final cubit = SystemSettingsCubit(repo('teacher'), today: '2026-11-30')
      ..start();
    await tester.pumpWidget(MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: BlocProvider.value(
            value: cubit, child: const SystemSettingsPage())));
    await tester.pumpAndSettle();
    expect(find.text('只有管理者可以查看與修改系統設定。'), findsOneWidget);
    expect(find.byType(SchoolYearStartCard), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(cubit.close);
  });

  for (final manager in [true, false]) {
    testWidgets('home menu shows 系統設定 only for managers ($manager)',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: HomePageWidget(
              onSignOut: () async {}, managerAccess: Stream.value(manager))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-theme-menu')));
      await tester.pumpAndSettle();
      expect(find.text('系統設定'), manager ? findsOneWidget : findsNothing);
    });
  }
}
