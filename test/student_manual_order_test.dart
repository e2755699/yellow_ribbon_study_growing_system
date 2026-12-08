import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_cubit/student_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_command_failure.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_detail.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/memory_roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/students_repo.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/daily_roster_service.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/roster_policy.dart';
import 'package:yellow_ribbon_study_growing_system/domain/utils/stroke_order.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/student_info/student_order_editor.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/student_info_page/student_info_page_widget.dart';

/// FB-A9 (#40)：據點的手動學生順序。沒調整過照年級、筆畫；調整後照手動順序，
/// 新加入的學生排最後；可恢復；學生資料與每日名冊共用，所有 iPad 即時同步。
class _Students implements StudentsRepo {
  _Students(this.students);
  List<StudentDetail> students;
  @override
  Stream<List<StudentDetail>> watch() => Stream.value(students);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

StudentDetail student(String id, String name, {String site = 'a'}) =>
    StudentDetail.empty()
        .copyWith(id: id, name: name, locationId: site, school: '合成國小');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/firebase_analytics'),
            (_) async => null);
    // 學生資料頁開啟時會記錄 screen_view。這幾個測試在 runAsync 裡跑真的事件迴圈，
    // 沒有回應的 pigeon 通道錯誤會在 CI 落到測試裡，所以回一個成功的空回應。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
            'dev.flutter.pigeon.firebase_analytics_platform_interface.'
            'FirebaseAnalyticsHostApi.logEvent',
            (_) async => const StandardMessageCodec().encodeMessage([null]));
  });
  tearDown(() => GetIt.I.reset());

  group('ordering', () {
    test('manual ids go first, new students keep grade/stroke order at the end',
        () {
      final sorted = ['a', 'b', 'c', 'd', 'e'];
      expect(StudentOrder.applyManual(sorted, const [], (s) => s), sorted);
      // 'x' 已不在名冊（轉走），'d' 'e' 是之後新加入的。
      expect(StudentOrder.applyManual(sorted, ['c', 'x', 'a', 'b'], (s) => s),
          ['c', 'a', 'b', 'd', 'e']);
      expect(StudentOrder.applyManual(sorted, ['b', 'b', 'a'], (s) => s),
          ['b', 'a', 'c', 'd', 'e']);
    });

    test('daily roster follows the manual order of its own site', () {
      final enrollments = [
        for (final id in ['s1', 's2', 's3'])
          Enrollment('e$id',
              studentId: id,
              locationId: 'l',
              startDate: BusinessDate('2026-01-01'),
              endDateExclusive: BusinessDate('9999-12-31')),
      ];
      final students = [
        const StudentSummary('s1', '丁一', grade: 1, gradeSchoolYear: 115),
        const StudentSummary('s2', '王二', grade: 2, gradeSchoolYear: 115),
        const StudentSummary('s3', '林三', grade: 3, gradeSchoolYear: 115),
      ];
      List<String> ids(List<String> manual) => RosterPolicy.members(
              BusinessDate('2026-10-01'), 'l', enrollments, students,
              manualOrder: manual)
          .map((m) => m.student.id)
          .toList();
      expect(ids(const []), ['s1', 's2', 's3']);
      expect(ids(['s3', 's1']), ['s3', 's1', 's2']);
    });

    test('daily roster updates live when another iPad saves an order',
        () async {
      final repo = MemoryRosterRepository(
          access: RosterAccess('t', 'teacher', ['l']),
          students: const [
            StudentSummary('s1', '丁一'),
            StudentSummary('s2', '王二'),
          ],
          enrollments: [
            for (final id in ['s1', 's2'])
              Enrollment('e$id',
                  studentId: id,
                  locationId: 'l',
                  startDate: BusinessDate('2026-01-01'),
                  endDateExclusive: BusinessDate('9999-12-31')),
          ]);
      addTearDown(repo.dispose);
      final rosters = <List<String>>[];
      final sub = DailyRosterService(repo)
          .watch(BusinessDate('2026-10-01'), 'l')
          .listen(
              (r) => rosters.add([for (final m in r.members) m.student.id]));
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(rosters.last, ['s1', 's2']);
      await repo.saveManualOrder('l', ['s2', 's1']);
      await pumpEventQueue();
      expect(rosters.last, ['s2', 's1']);
      await repo.saveManualOrder('l', const []);
      await pumpEventQueue();
      expect(rosters.last, ['s1', 's2']);
    });
  });

  group('students cubit', () {
    late MemoryRosterRepository roster;
    setUp(() {
      roster = MemoryRosterRepository(
          access: RosterAccess('t', 'teacher', ['a', 'b']),
          sites: const [ClassSite('a', '甲據點'), ClassSite('b', '乙據點')]);
      GetIt.I.registerSingleton<StudentsRepo>(_Students([
        student('s1', '丁一'),
        student('s2', '王二'),
        student('s3', '林三'),
        student('s4', '李四', site: 'b'),
      ]));
    });

    test('order applies to the selected site only and can be reset', () async {
      roster.manualOrders['a'] = ['s3', 's1'];
      final cubit = StudentsCubit(StudentsState([]), roster: roster);
      addTearDown(cubit.close);
      await cubit.load();
      await pumpEventQueue();
      List<String?> visible() =>
          cubit.state.visibleStudents.map((s) => s.id).toList();
      // 全部據點：兩個據點，不套用手動順序。
      expect(cubit.state.orderLocationId, '');
      expect(visible(), ['s1', 's2', 's3', 's4']);
      cubit.selectLocation('a');
      await pumpEventQueue();
      expect(cubit.state.usesManualOrder, isTrue);
      expect(visible(), ['s3', 's1', 's2']);
      cubit.selectLocation('b');
      await pumpEventQueue();
      expect(cubit.state.usesManualOrder, isFalse);
      expect(visible(), ['s4']);
      cubit.selectLocation('a');
      await pumpEventQueue();
      expect(await cubit.resetOrder(), isTrue);
      await pumpEventQueue();
      expect(roster.manualOrders['a'], isEmpty);
      expect(visible(), ['s1', 's2', 's3']);
    });

    test('a teacher with one site can reorder without picking it', () async {
      roster.access = RosterAccess('t', 'teacher', ['a']);
      roster.sites = const [ClassSite('a', '甲據點')];
      // 只有一個據點的帳號，學生資料本來就只有這個據點的學生。
      GetIt.I.unregister<StudentsRepo>();
      GetIt.I.registerSingleton<StudentsRepo>(_Students(
          [student('s1', '丁一'), student('s2', '王二'), student('s3', '林三')]));
      final cubit = StudentsCubit(StudentsState([]), roster: roster);
      addTearDown(cubit.close);
      await cubit.load();
      await pumpEventQueue();
      expect(cubit.state.canReorder, isTrue);
      expect(cubit.state.orderLocationId, 'a');
      expect(await cubit.saveOrder(['s2', 's3', 's1']), isTrue);
      await pumpEventQueue();
      expect(cubit.state.visibleStudents.map((s) => s.id), ['s2', 's3', 's1']);
    });

    test('a failed save reports false and keeps the old order', () async {
      roster.manualOrderSaveError = const RosterCommandFailure('unavailable');
      final cubit = StudentsCubit(StudentsState([]), roster: roster);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.selectLocation('a');
      await pumpEventQueue();
      expect(await cubit.saveOrder(['s3', 's2', 's1']), isFalse);
      expect(cubit.state.visibleStudents.map((s) => s.id), ['s1', 's2', 's3']);
    });
  });

  // The cubits subscribe inside runAsync, so their updates arrive on the real
  // event loop; let it run before pumping frames.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> drag(WidgetTester tester, String id, double dy) async {
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(Key('student-order-handle-$id'))));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, dy / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768),
  ]) {
    testWidgets('drag, save and reset the order on the student list at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final roster = MemoryRosterRepository(
          access: RosterAccess('t', 'teacher', ['a']),
          sites: const [ClassSite('a', '甲據點')]);
      GetIt.I.registerSingleton<RosterRepository>(roster,
          dispose: (_) => roster.dispose());
      GetIt.I.registerSingleton<StudentsRepo>(_Students([
        student('s1', '丁一'),
        student('s2', '王二'),
        student('s3', '林三'),
      ]));
      final cubit = StudentsCubit(StudentsState([]), roster: roster);
      // 另一台 iPad：同一份資料，各自的 cubit。
      final other = StudentsCubit(StudentsState([]), roster: roster);
      await tester.runAsync(() async {
        await cubit.load();
        await other.load();
      });
      await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(2360, 1640),
          builder: (_, __) => MaterialApp(
              theme: SystemTheme(defaultDesignThemes().first, false)
                  .materialTheme(),
              home: BlocProvider.value(
                  value: cubit, child: const StudentInfoPageWidget()))));
      await settle(tester);

      final open = find.byKey(const Key('student-order-open'));
      expect(open, findsOneWidget);
      expect(tester.getSize(open).height, greaterThanOrEqualTo(44));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('調整「甲據點」的學生順序'), findsOneWidget);
      // 還沒調整過：沒有「恢復」，順序沒變不能儲存。
      expect(find.byKey(const Key('student-order-reset')), findsNothing);
      expect(
          tester
              .widget<ElevatedButton>(
                  find.byKey(const Key('student-order-save')))
              .onPressed,
          isNull);
      expect(tester.getSize(find.byKey(const Key('student-order-handle-s3'))),
          const Size(56, 56));

      // 把林三拖到最前面。
      await drag(tester, 's3', -160);
      await tester.tap(find.byKey(const Key('student-order-save')));
      await settle(tester);
      expect(find.byType(StudentOrderEditor), findsNothing);
      expect(roster.manualOrders['a'], ['s3', 's1', 's2']);
      expect(cubit.state.visibleStudents.map((s) => s.id), ['s3', 's1', 's2']);
      expect(other.state.visibleStudents.map((s) => s.id), ['s3', 's1', 's2']);
      expect(find.textContaining('自訂順序'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 儲存失敗：留在對話框、保留調整、顯示錯誤。
      roster.manualOrderSaveError = const RosterCommandFailure('unavailable');
      await tester.tap(open);
      await tester.pumpAndSettle();
      await drag(tester, 's2', -160);
      await tester.tap(find.byKey(const Key('student-order-save')));
      await tester.pumpAndSettle();
      expect(find.text(StudentOrderEditor.saveFailed), findsOneWidget);
      expect(find.byType(StudentOrderEditor), findsOneWidget);
      expect(roster.manualOrders['a'], ['s3', 's1', 's2']);

      // 恢復依年級、筆畫排序。
      roster.manualOrderSaveError = null;
      await tester.tap(find.byKey(const Key('student-order-reset')));
      await settle(tester);
      expect(find.byType(StudentOrderEditor), findsNothing);
      expect(roster.manualOrders['a'], isEmpty);
      expect(cubit.state.visibleStudents.map((s) => s.id), ['s1', 's2', 's3']);
      expect(find.textContaining('自訂順序'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await cubit.close();
        await other.close();
      });
    });
  }

  test('an account with several sites reorders only after picking one', () {
    final state = StudentsState(
        [student('s1', '丁一'), student('s4', '李四', site: 'b')],
        sites: const [ClassSite('a', '甲據點'), ClassSite('b', '乙據點')],
        canReorder: true);
    expect(state.orderLocationId, '');
    expect(state.copy(locationId: 'a').orderLocationId, 'a');
  });
}
