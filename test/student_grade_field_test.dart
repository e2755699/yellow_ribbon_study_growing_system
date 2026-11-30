import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_activity_cubit/student_activity_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_detial_cubit/student_detail_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_detial_cubit/student_detail_state.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/operate.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_detail.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/students_repo.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/student_detail_page/student_detail_main_section.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/student_detail_page/student_detail_page_widget.dart';
import 'domain/bloc/student_detail_cubit_test.dart' show MemoryStudentsRepo;

/// FB-A8 (#39)：學生表單在「學校」右邊加「年級」，檢視頁顯示年級。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  tearDown(() async {
    await GetIt.I.reset();
  });

  const gradeInput = Key('student-grade-input');
  final overviewScroll = find
      .descendant(
          of: find.byKey(const Key('student-profile-overview')),
          matching: find.byType(Scrollable))
      .first;

  Future<void> reveal(WidgetTester tester, Finder target) async {
    final screen = Offset.zero & tester.view.physicalSize;
    final scrollable =
        find.ancestor(of: target, matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 40; i++) {
      final rect = tester.getRect(target);
      if (rect.top >= 100 && rect.bottom <= screen.height - 120) return;
      await tester.drag(scrollable, Offset(0, rect.top < 100 ? 200 : -200),
          warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    fail('無法把 $target 捲進畫面');
  }

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768)
  ]) {
    testWidgets('grade sits right of school, saves and shows at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MemoryStudentsRepo()
        ..createResult = 'created-fixture'
        ..schoolYear = 115;
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(
          StudentDetailInitial(detail: StudentDetail.empty()))
        ..sites = const [ClassSite('demo', '合成據點')];
      cubit.createStudentDetail(operate: Operate.create);
      cubit.emit(StudentDetailLoaded(
          detail: (cubit.state as StudentDetailLoaded)
              .detail
              .copyWith(locationId: 'demo', classLocation: '合成據點'),
          operate: Operate.create));
      await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(2360, 1640),
          builder: (_, __) => MaterialApp(
                home: BlocProvider.value(
                    value: cubit,
                    child: BlocProvider(
                        create: (_) =>
                            StudentActivityCubit(() async => [])..load(),
                        child: const StudentDetailPageWidget())),
              )));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, '名字'), '測試學生');

      // 年級和學校在同一排，年級在右邊。
      final school = find.widgetWithText(TextFormField, '學校');
      await reveal(tester, find.byKey(gradeInput));
      final schoolRect = tester.getRect(school),
          gradeRect = tester.getRect(find.byKey(gradeInput));
      expect(gradeRect.left, greaterThan(schoolRect.right));
      expect((gradeRect.top - schoolRect.top).abs(), lessThan(4));
      expect(gradeRect.height, greaterThanOrEqualTo(44));
      expect(
          find.descendant(
              of: find.byKey(gradeInput), matching: find.text('未填')),
          findsOneWidget);

      await tester.tap(find.byKey(gradeInput));
      await tester.pumpAndSettle();
      await tester.tap(find.text('小三').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final form = tester.state<StudentDetailMainSectionState>(
          find.byType(StudentDetailMainSection));
      expect(await form.saveForm(), isTrue);
      await tester.pumpAndSettle();
      final saved = repo.students['created-fixture']!;
      expect((saved.grade, saved.gradeSchoolYear), (3, 115));

      // 檢視頁的基本資料顯示年級。
      await tester.scrollUntilVisible(find.text('年級'), 200,
          scrollable: overviewScroll);
      expect(find.text('小三'), findsOneWidget);

      // 再編輯時下拉選單仍是小三。
      await tester.scrollUntilVisible(find.text('編輯資料'), -200,
          scrollable: overviewScroll);
      await reveal(tester, find.text('編輯資料'));
      await tester.tap(find.text('編輯資料'));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(gradeInput));
      expect(
          find.descendant(
              of: find.byKey(gradeInput), matching: find.text('小三')),
          findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  }

  test('a student entered as 小三 last school year shows as 小四', () {
    final student = StudentDetail.empty()
        .copyWith(grade: 3, gradeSchoolYear: 114, schoolYear: 115);
    expect(student.currentGrade, 4);
  });
}
