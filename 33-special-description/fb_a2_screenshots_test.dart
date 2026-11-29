// 完工證明截圖（FB-A2 #33），只用測試資料，不連 Firebase。
// flutter test --no-pub tool/evidence/fb_a2_screenshots_test.dart \
//   --dart-define=EVIDENCE_OUT=<資料夾> --dart-define=EVIDENCE_LABEL=after
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
import '../../test/domain/bloc/student_detail_cubit_test.dart'
    show MemoryStudentsRepo;

const out = String.fromEnvironment('EVIDENCE_OUT');
const label = String.fromEnvironment('EVIDENCE_LABEL', defaultValue: 'after');
const shotKey = Key('evidence-shot');

Future<void> loadFonts() async {
  final cjk = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf')
      .readAsBytesSync();
  final families = [
    'FlutterTest',
    'Ahem',
    'Roboto',
    'Inter',
    'Readex Pro',
    'ReadexPro_regular',
    for (final w in [100, 200, 300, 400, 500, 600, 700, 800, 900])
      'ReadexPro_$w',
  ];
  for (final family in families) {
    await (FontLoader(family)..addFont(Future.value(ByteData.view(cjk.buffer))))
        .load();
  }
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
      .readAsBytesSync();
  await (FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.buffer))))
      .load();
}

/// 測試環境裡未載入的字型會畫成方塊；截圖前把非圖示文字改用已載入的中文字型。
InlineSpan withCjkFont(InlineSpan span) {
  if (span is! TextSpan) return span;
  final style = span.style;
  return TextSpan(
    text: span.text,
    style: (style?.fontFamily ?? '').contains('Icons')
        ? style
        : (style ?? const TextStyle()).copyWith(fontFamily: 'Roboto'),
    children: span.children?.map(withCjkFont).toList(),
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

Future<void> shot(WidgetTester tester, String name) async {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    paragraph.text = withCjkFont(paragraph.text);
  }
  for (final editable in tester.allRenderObjects.whereType<RenderEditable>()) {
    final text = editable.text;
    if (text != null) editable.text = withCjkFont(text);
  }
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Finder yesBox(String title) => find
    .descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.byType(Checkbox))
    .first;

/// 把 [target] 拖到距離畫面頂端約 [top] 的位置。
Future<void> placeAt(WidgetTester tester, Finder target, double top) async {
  final scrollable =
      find.ancestor(of: target, matching: find.byType(Scrollable)).first;
  for (var i = 0; i < 40; i++) {
    final delta = tester.getRect(target).top - top;
    if (delta.abs() < 40) return;
    await tester.drag(scrollable, Offset(0, delta > 0 ? -150 : 150),
        warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
    await loadFonts();
  });
  tearDown(() async => GetIt.I.reset());

  for (final size in [
    const Size(1194, 834),
    const Size(834, 1194),
    const Size(507, 768)
  ]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('evidence $name $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MemoryStudentsRepo()..createResult = 'evidence-fixture';
      GetIt.I.registerSingleton<StudentsRepo>(repo);
      final cubit = StudentDetailCubit(StudentDetailLoaded(
          detail: StudentDetail.empty().copyWith(
              locationId: 'demo',
              classLocation: '測試據點',
              enrollmentStartDate: '2026-11-29'),
          operate: Operate.create))
        ..sites = const [ClassSite('demo', '測試據點')];
      await tester.pumpWidget(RepaintBoundary(
          key: shotKey,
          child: ScreenUtilInit(
              designSize: const Size(2360, 1640),
              builder: (_, __) => MaterialApp(
                    debugShowCheckedModeBanner: false,
                    home: BlocProvider.value(
                        value: cubit,
                        child: BlocProvider(
                            create: (_) =>
                                StudentActivityCubit(() async => [])..load(),
                            child: const StudentDetailPageWidget())),
                  ))));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, '名字'), '測試學生');

      await placeAt(tester, yesBox('是否有特殊疾病'), size.height * .3);
      await tester.tap(yesBox('是否有特殊疾病'), warnIfMissed: false);
      await tester.pumpAndSettle();
      const disease = Key('student-special-disease-description-input');
      if (find.byKey(disease).evaluate().isNotEmpty) {
        await tester.enterText(find.byKey(disease), '氣喘，需隨身攜帶吸入劑（測試資料）');
      }
      await placeAt(tester, yesBox('是否為特殊學生'), size.height * .45);
      await tester.tap(yesBox('是否為特殊學生'), warnIfMissed: false);
      await tester.pumpAndSettle();
      const special = Key('student-special-student-description-input');
      if (find.byKey(special).evaluate().isNotEmpty) {
        await tester.enterText(find.byKey(special), '需要安排前排座位（測試資料）');
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await placeAt(tester, yesBox('是否有特殊疾病'), size.height * .3);
      await shot(tester, '$name-$label');

      if (label == 'after') {
        final form = tester.state<StudentDetailMainSectionState>(
            find.byType(StudentDetailMainSection));
        await form.saveForm();
        await tester.pumpAndSettle();
        final overview = find
            .descendant(
                of: find.byKey(const Key('student-profile-overview')),
                matching: find.byType(Scrollable))
            .first;
        await tester.scrollUntilVisible(find.text('學習與照顧需求'), 200,
            scrollable: overview);
        await placeAt(tester, find.text('學習與照顧需求'), size.height * .2);
        await tester.tap(find.text('學習與照顧需求'), warnIfMissed: false);
        await tester.pumpAndSettle();
        await placeAt(tester, find.text('特殊疾病'), size.height * .3);
        await shot(tester, '$name-overview');
      }
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  }
}
