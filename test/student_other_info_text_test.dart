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

/// FB-A11：學生資料「其他」區塊的興趣、學習目標、能力評估、物資及獎助學金，
/// 從只有假選項的下拉選單改成文字欄位。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  tearDown(() async {
    await GetIt.I.reset();
  });

  const interest = Key('student-interest-input'),
      goals = Key('student-learning-goals-input'),
      ability = Key('student-ability-evaluation-input'),
      resources = Key('student-resources-input');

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

  String fieldText(WidgetTester tester, Key key) => tester
      .widget<EditableText>(find.descendant(
          of: find.byKey(key), matching: find.byType(EditableText)))
      .controller
      .text;

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768)
  ]) {
    testWidgets('other info fields take free text and keep old values at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // 合成資料：興趣、能力評估是以前下拉選單存下的假選項。
      final existing = StudentDetail.empty().copyWith(
          id: 'fixture',
          name: '測試學生',
          locationId: 'demo',
          classLocation: '合成據點',
          interest: '選項1',
          abilityEvaluation: '選項2',
          learningGoals: '準備會考',
          resourcesAndScholarships: '');
      final repo = MemoryStudentsRepo()..students['fixture'] = existing;
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(StudentDetailInitial(detail: existing))
        ..sites = const [ClassSite('demo', '合成據點')];
      cubit.emit(StudentDetailLoaded(detail: existing, operate: Operate.edit));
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

      // 四個欄位都是可以打字的文字欄位，沒有下拉選單了。
      for (final key in [interest, goals, ability, resources]) {
        await reveal(tester, find.byKey(key));
        expect(
            find.descendant(
                of: find.byKey(key), matching: find.byType(EditableText)),
            findsOneWidget);
        expect(
            tester.getRect(find.byKey(key)).height, greaterThanOrEqualTo(44));
      }
      expect(find.text('選項1'), findsNothing);
      expect(find.text('選項2'), findsNothing);

      // 假選項顯示成空白，真的文字照原樣顯示。
      expect(fieldText(tester, interest), '');
      expect(fieldText(tester, ability), '');
      expect(fieldText(tester, goals), '準備會考');

      await reveal(tester, find.byKey(interest));
      await tester.enterText(find.byKey(interest), '畫畫、籃球');
      await reveal(tester, find.byKey(resources));
      await tester.enterText(find.byKey(resources), '學期獎助學金');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final form = tester.state<StudentDetailMainSectionState>(
          find.byType(StudentDetailMainSection));
      expect(await form.saveForm(), isTrue);
      await tester.pumpAndSettle();
      final saved = repo.students['fixture']!;
      expect(saved.interest, '畫畫、籃球');
      expect(saved.resourcesAndScholarships, '學期獎助學金');
      expect(saved.learningGoals, '準備會考');
      // 沒填新內容的欄位不改寫原本的值。
      expect(saved.abilityEvaluation, '選項2');

      // 儲存後回到檢視頁：新文字照樣顯示，假選項顯示成尚未填寫。
      final overview = find
          .descendant(
              of: find.byKey(const Key('student-profile-overview')),
              matching: find.byType(Scrollable))
          .first;
      // 這些欄位在預設收合的「學習與照顧需求」裡，先展開。
      await tester.scrollUntilVisible(find.text('學習與照顧需求'), 200,
          scrollable: overview);
      await reveal(tester, find.text('學習與照顧需求'));
      await tester.tap(find.text('學習與照顧需求'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('物資及獎助學金'), 200,
          scrollable: overview);
      expect(find.text('畫畫、籃球'), findsOneWidget);
      expect(find.text('學期獎助學金'), findsOneWidget);
      expect(find.text('選項2'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(cubit.close);
    });
  }

  test('new students start with empty other info, not placeholder options', () {
    final student = StudentDetail.empty();
    expect([
      student.interest,
      student.abilityEvaluation,
      student.learningGoals,
      student.resourcesAndScholarships
    ], everyElement(''));
  });

  test('saved free text keeps an untouched placeholder and accepts new text',
      () {
    expect(StudentDetail.savedFreeText('選項1', ''), '選項1');
    expect(StudentDetail.savedFreeText('選項1', '  '), '選項1');
    expect(StudentDetail.savedFreeText('選項1', '畫畫'), '畫畫');
    expect(StudentDetail.savedFreeText('畫畫', ''), '');
    expect(StudentDetail.savedFreeText(null, null), '');
    expect(StudentDetail.freeText('選項2'), '');
    expect(StudentDetail.freeText('選項一'), '選項一');
  });
}
