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

/// FB-A1 (#32)：座右銘不再顯示，但既有資料要原樣保留。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  tearDown(() async {
    await GetIt.I.reset();
  });

  const motto = '慢慢來，比較快。';

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768)
  ]) {
    testWidgets('motto is hidden and preserved on save at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MemoryStudentsRepo();
      final student = StudentDetail.empty().copyWith(
          id: 'fixture',
          name: '測試學生',
          motto: motto,
          locationId: 'demo',
          classLocation: '測試據點',
          enrollmentStartDate: '2026-10-02');
      repo.students['fixture'] = student;
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(
          StudentDetailLoaded(detail: student, operate: Operate.view))
        ..sites = const [ClassSite('demo', '測試據點')];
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

      // 檢視頁：看不到座右銘，也看不到留白時的預設句。
      expect(find.byKey(const Key('student-profile-overview')), findsOneWidget);
      expect(find.byKey(const Key('student-motto')), findsNothing);
      expect(find.text(motto), findsNothing);
      expect(find.textContaining('更棒的自己'), findsNothing);
      expect(tester.takeException(), isNull);

      // 編輯頁：沒有座右銘輸入欄。
      await tester.tap(find.text('編輯資料'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('student-motto-input')), findsNothing);
      expect(find.widgetWithText(TextFormField, '座右銘'), findsNothing);

      // 改其他欄位後儲存，既有座右銘原樣保留。
      await tester.enterText(
          find.widgetWithText(TextFormField, '測試學生'), '測試學生（改名）');
      FocusManager.instance.primaryFocus?.unfocus();
      final form = tester.state<StudentDetailMainSectionState>(
          find.byType(StudentDetailMainSection));
      expect(await form.saveForm(), isTrue);
      await tester.pumpAndSettle();
      expect(repo.updatedStudent?.name, '測試學生（改名）');
      expect(repo.updatedStudent?.motto, motto);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  }
}
