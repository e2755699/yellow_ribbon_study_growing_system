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

/// FB-A2 (#33)：特殊疾病、特殊學生選「是」時要出現說明欄。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  tearDown(() async {
    await GetIt.I.reset();
  });

  const diseaseInput = Key('student-special-disease-description-input');
  const studentInput = Key('student-special-student-description-input');

  Finder yesBox(String title) => find
      .descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.byType(Checkbox))
      .first;
  Finder noBox(String title) => find
      .descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.byType(Checkbox))
      .last;

  /// 拖動包住 [target] 的捲動區，直到它完整出現在畫面中。
  Future<void> reveal(WidgetTester tester, Finder target) async {
    final screen = Offset.zero & tester.view.physicalSize;
    final scrollable =
        find.ancestor(of: target, matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 40; i++) {
      final rect = tester.getRect(target);
      // 頁首約佔上方 100pt，目標要在頁首下方才點得到。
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
    testWidgets('special description fields appear, save and hide at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MemoryStudentsRepo()..createResult = 'created-fixture';
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(StudentDetailLoaded(
          detail: StudentDetail.empty().copyWith(
              locationId: 'demo',
              classLocation: '合成據點',
              enrollmentStartDate: '2026-10-02'),
          operate: Operate.create))
        ..sites = const [ClassSite('demo', '合成據點')];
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

      // 預設為「否」，看不到說明欄。
      expect(find.byKey(diseaseInput), findsNothing);
      expect(find.byKey(studentInput), findsNothing);

      await reveal(tester, yesBox('是否有特殊疾病'));
      await tester.tap(yesBox('是否有特殊疾病'));
      await tester.pumpAndSettle();
      expect(find.byKey(diseaseInput), findsOneWidget);
      await tester.enterText(find.byKey(diseaseInput), '  氣喘，需隨身攜帶吸入劑  ');

      await reveal(tester, yesBox('是否為特殊學生'));
      await tester.tap(yesBox('是否為特殊學生'));
      await tester.pumpAndSettle();
      expect(find.byKey(studentInput), findsOneWidget);
      await tester.enterText(find.byKey(studentInput), '需要安排前排座位');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final form = tester.state<StudentDetailMainSectionState>(
          find.byType(StudentDetailMainSection));
      expect(await form.saveForm(), isTrue);
      await tester.pumpAndSettle();
      final saved = repo.students['created-fixture']!;
      expect(saved.hasSpecialDisease, isTrue);
      expect(saved.specialDiseaseDescription, '氣喘，需隨身攜帶吸入劑');
      expect(saved.isSpecialStudent, isTrue);
      expect(saved.specialStudentDescription, '需要安排前排座位');

      // 檢視頁展開「學習與照顧需求」後，顯示已填的說明。
      await tester.scrollUntilVisible(find.text('學習與照顧需求'), 200,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('student-profile-overview')),
                  matching: find.byType(Scrollable))
              .first);
      await reveal(tester, find.text('學習與照顧需求'));
      await tester.tap(find.text('學習與照顧需求'));
      await tester.pumpAndSettle();
      expect(find.text('氣喘，需隨身攜帶吸入劑'), findsOneWidget);
      expect(find.text('需要安排前排座位'), findsOneWidget);

      // 重新編輯：說明仍在；改回「否」時說明欄隱藏。
      await tester.scrollUntilVisible(find.text('編輯資料'), -200,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('student-profile-overview')),
                  matching: find.byType(Scrollable))
              .first);
      await reveal(tester, find.text('編輯資料'));
      await tester.tap(find.text('編輯資料'));
      await tester.pumpAndSettle();
      await reveal(tester, noBox('是否有特殊疾病'));
      expect(find.widgetWithText(TextFormField, '氣喘，需隨身攜帶吸入劑'), findsOneWidget);
      await tester.tap(noBox('是否有特殊疾病'));
      await tester.pumpAndSettle();
      expect(find.byKey(diseaseInput), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  }
}
