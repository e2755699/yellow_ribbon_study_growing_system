// FB-A1 (#32) 完工證明截圖：學生檢視頁與編輯表單，只用測試資料。
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_activity_cubit/student_activity_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_detial_cubit/student_detail_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_detial_cubit/student_detail_state.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/operate.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_detail.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/students_repo.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/student_detail_page/student_detail_page_widget.dart';
import '../../test/domain/bloc/student_detail_cubit_test.dart'
    show MemoryStudentsRepo;
import 'evidence_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
    await loadEvidenceFonts();
  });
  tearDown(() async => GetIt.I.reset());

  for (final size in evidenceSizes) {
    final name = sizeName(size);
    testWidgets('evidence $name $evidenceLabel', (tester) async {
      final repo = MemoryStudentsRepo();
      final student = StudentDetail.empty().copyWith(
          id: 'fixture',
          name: '測試學生',
          motto: '慢慢來，比較快。（測試資料）',
          locationId: 'demo',
          classLocation: '測試據點',
          enrollmentStartDate: '2026-10-02');
      repo.students['fixture'] = student;
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(
          StudentDetailLoaded(detail: student, operate: Operate.view))
        ..sites = const [ClassSite('demo', '測試據點')];
      await pumpEvidence(
          tester,
          size,
          BlocProvider.value(
              value: cubit,
              child: BlocProvider(
                  create: (_) => StudentActivityCubit(() async => [])..load(),
                  child: const StudentDetailPageWidget())));
      await shot(tester, '$name-view-$evidenceLabel');
      await tester.tap(find.text('編輯資料'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await shot(tester, '$name-edit-$evidenceLabel');
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  }
}
