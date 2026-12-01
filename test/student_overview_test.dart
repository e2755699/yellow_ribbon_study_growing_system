import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/admin/student_overview_demo.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/monthly_attendance_cubit/monthly_attendance_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/ai_report.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/overview_report_source.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/student_overview.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/memory_roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/monthly_attendance_service.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/student_overview_service.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_blocks.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_controls.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/student_overview_report_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/student_overview_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/reports/monthly_attendance_view.dart';

// 合成資料。日期固定在 2026-11（週一為 11/2、9、16、23、30）。
const east = ClassSite('east', '合成東區', order: 1);
const west = ClassSite('west', '合成西區', order: 2);
BusinessDate d(int day, [int month = 11]) => BusinessDate(
    '2026-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}');
DailyRecord att(String sid, BusinessDate date, String status,
        {String site = 'east', String? reason}) =>
    DailyRecord('attendance',
        studentId: sid,
        locationId: site,
        date: date,
        values: {'status': status, if (reason != null) 'leaveReason': reason});
DailyRecord perf(String sid, BusinessDate date, String rating,
        {String site = 'east'}) =>
    DailyRecord('performance',
        studentId: sid,
        locationId: site,
        date: date,
        values: {'performanceRating': rating});

OverviewSnapshot snap(List<DailyRecord> attendance,
        {List<DailyRecord> performance = const [],
        Map<String, StudentProfileFacts> profiles = const {}}) =>
    OverviewSnapshot(
        sites: const [east, west],
        names: const {'a': '合成甲', 'b': '合成乙', 'c': '合成丙', 'e': '合成戊'},
        profiles: profiles,
        attendance: attendance,
        performance: performance,
        fetchedAt: DateTime(2026, 11, 30, 9));

final month = OverviewPeriod(OverviewGranularity.month, DateTime(2026, 11, 15));

class CountingRepository extends MemoryRosterRepository {
  CountingRepository(StudentOverviewDemo demo)
      : super(
            access: RosterAccess(
                'qa', 'manager', demo.sites.map((s) => s.id).toList()),
            sites: demo.sites,
            students: demo.students,
            enrollments: demo.enrollments,
            sessions: demo.sessions,
            records: [...demo.attendance, ...demo.performance]);
  int attendanceReads = 0;
  bool fail = false;
  @override
  Stream<DataSnapshot<List<DailyRecord>>> watchRecords(
      String kind, String locationId,
      {BusinessDate? date,
      String? studentId,
      BusinessDate? from,
      BusinessDate? to,
      int? limit = 100,
      String? beforeDate}) {
    if (kind == 'attendance') attendanceReads++;
    if (fail) return Stream.error(StateError('合成網路錯誤'));
    return super.watchRecords(kind, locationId,
        date: date,
        studentId: studentId,
        from: from,
        to: to,
        limit: limit,
        beforeDate: beforeDate);
  }
}

void main() {
  group('期間', () {
    test('週從星期一開始，月與年的範圍與前後期正確', () {
      final week =
          OverviewPeriod(OverviewGranularity.week, DateTime(2026, 11, 26));
      expect(week.from, d(23));
      expect(week.to, d(29));
      expect(week.previous.from, d(16));
      expect(week.next.from, d(30));
      expect(week.label, '2026/11/23 – 11/29');
      expect(month.from, d(1));
      expect(month.to, d(30));
      expect(month.previous.from, d(1, 10));
      final year =
          OverviewPeriod(OverviewGranularity.year, DateTime(2026, 5, 3));
      expect(year.from, BusinessDate('2026-01-01'));
      expect(year.to, BusinessDate('2026-12-31'));
      expect(year.buckets, hasLength(12));
      final day =
          OverviewPeriod(OverviewGranularity.day, DateTime(2026, 11, 30));
      expect(day.label, '2026/11/30（一）');
      expect(day.contains(d(30)), isTrue);
      expect(day.contains(d(29)), isFalse);
    });
  });

  group('統計規則', () {
    test('出席率＝實到（出席＋遲到＋早退）÷ 有紀錄數，沒有紀錄不補缺席', () {
      final o = StudentOverviewService.build(
          snap([
            att('a', d(2), 'attend'),
            att('a', d(3), 'late'),
            att('a', d(4), 'earlyLeave'),
            att('a', d(5), 'absent'),
            att('b', d(2), 'leave', reason: '病假'),
          ]),
          period: month);
      expect(o.total.present, 3);
      expect(o.total.total, 5);
      expect(o.total.rate, closeTo(.6, 1e-9));
      final a = o.students.firstWhere((s) => s.id == 'a');
      expect(a.tally.rate, closeTo(.75, 1e-9));
      final empty = StudentOverviewService.build(snap(const []), period: month);
      expect(empty.total.rate, isNull);
      expect(empty.isEmpty, isTrue);
    });

    test('請假類別：事假／病假／喪假依原因，其他文字與空白歸其他', () {
      expect(LeaveCategory.fromReason('事假'), LeaveCategory.personal);
      expect(LeaveCategory.fromReason(' 病假 '), LeaveCategory.sick);
      expect(LeaveCategory.fromReason('喪假'), LeaveCategory.bereavement);
      expect(LeaveCategory.fromReason('家庭旅遊'), LeaveCategory.other);
      expect(LeaveCategory.fromReason(''), LeaveCategory.other);
      expect(LeaveCategory.fromReason(null), LeaveCategory.other);
      final o = StudentOverviewService.build(
          snap([
            att('a', d(2), 'leave', reason: '事假'),
            att('a', d(3), 'leave', reason: '家庭旅遊'),
            att('b', d(2), 'leave'),
            att('b', d(3), 'leave', reason: '喪假'),
          ]),
          period: month);
      expect(o.total.leaveOf(LeaveCategory.personal), 1);
      expect(o.total.leaveOf(LeaveCategory.bereavement), 1);
      expect(o.total.leaveOf(LeaveCategory.other), 2);
      expect(o.leaveEntries.map((e) => e.reason), contains('家庭旅遊'));
    });

    test('舊資料的校車缺席算無故缺勤', () {
      final o = StudentOverviewService.build(
          snap([att('a', d(2), 'busAbsent')]),
          period: month);
      expect(o.total.absent, 1);
    });

    test('重點關注：缺勤＋表現不佳／極差次數排序，同分出席率低者在前，0 分不列入', () {
      final o = StudentOverviewService.build(
          snap([
            att('a', d(2), 'absent'),
            att('a', d(3), 'attend'),
            att('b', d(2), 'absent'),
            att('b', d(3), 'absent'),
            att('b', d(4), 'attend'),
            att('b', d(5), 'attend'),
            att('b', d(6), 'attend'),
            att('c', d(2), 'attend'),
            att('e', d(2), 'attend'),
          ], performance: [
            perf('a', d(3), 'poor'),
            perf('c', d(2), 'terrible'),
            perf('c', d(3), 'poor'),
            perf('e', d(2), 'excellent'),
          ]),
          period: month);
      final ranked = o.attention;
      expect(ranked.map((s) => s.id), ['a', 'b', 'c']);
      // 三人都是 2 分：a 出席率 50%、b 60%、c 100%，出席率低者在前。
      expect(ranked.first.attentionReason, '無故缺勤 1 次・表現不佳 1 次');
      expect(ranked.last.attentionReason, '表現不佳 1 次・表現極差 1 次');
      expect(ranked.any((s) => s.id == 'e'), isFalse);
      expect(o.topAttention.length, lessThanOrEqualTo(5));
    });

    test('缺勤警報：連續 3 次無故缺勤才列入，請假或出席中斷，沒紀錄的日子跳過', () {
      final o = StudentOverviewService.build(
          snap([
            // a：2、3 缺，4 請假，5、6、9 缺 → 有一段 3 次（11/5–11/9，跳過週末）
            att('a', d(2), 'absent'),
            att('a', d(3), 'absent'),
            att('a', d(4), 'leave', reason: '病假'),
            att('a', d(5), 'absent'),
            att('a', d(6), 'absent'),
            att('a', d(9), 'absent'),
            att('a', d(10), 'attend'),
            // b：缺、缺、出席、缺 → 沒有警報
            att('b', d(2), 'absent'),
            att('b', d(3), 'absent'),
            att('b', d(4), 'attend'),
            att('b', d(5), 'absent'),
            // c：最後 4 筆連續缺勤（含舊校車缺席）→ 持續中
            att('c', d(23), 'attend'),
            att('c', d(24), 'absent'),
            att('c', d(25), 'busAbsent'),
            att('c', d(26), 'absent'),
            att('c', d(30), 'absent'),
          ]),
          period: month);
      expect(o.alerts.map((a) => a.student.id), ['c', 'a']);
      final c = o.alerts.first;
      expect(c.streak, 4);
      expect(c.ongoing, isTrue);
      expect(c.rangeLabel, '11/24 – 11/30');
      final a = o.alerts.last;
      expect(a.streak, 3);
      expect(a.ongoing, isFalse);
      expect(a.first, d(5));
      expect(a.last, d(9));
    });

    test('缺勤警報跨期間：期間開始前就開始、仍持續的連續缺勤要算進本期', () {
      final week =
          OverviewPeriod(OverviewGranularity.week, DateTime(2026, 11, 30));
      final data = snap([
        // a：11/26、27、30、12/1 連續缺勤，跨過本週（11/30 起）→ 持續中 4 次
        att('a', d(25), 'attend'),
        att('a', d(26), 'absent'),
        att('a', d(27), 'absent'),
        att('a', d(30), 'absent'),
        att('a', d(1, 12), 'absent'),
        // b：上週連缺 3 次後本週回來上課 → 不在本週警報
        att('b', d(24), 'absent'),
        att('b', d(25), 'absent'),
        att('b', d(26), 'absent'),
        att('b', d(30), 'attend'),
      ]);
      final o = StudentOverviewService.build(data, period: week);
      expect(o.alerts.map((a) => a.student.id), ['a']);
      final a = o.alerts.single;
      expect(a.streak, 4);
      expect(a.ongoing, isTrue);
      expect(a.first, d(26));
      expect(a.last, d(1, 12));
      // 出缺勤統計仍只算本週
      expect(o.total.total, 3);
      // 讀取範圍要往前回看，警報才拿得到期間開始前的紀錄
      expect(
          StudentOverviewService.fetchStart(week), BusinessDate('2026-10-30'));
      expect(StudentOverviewService.fetchStart(month, compare: true),
          BusinessDate('2026-10-01'));
    });

    test('上一期只比到相同天數，期間已過完時比整期', () {
      final data = snap([
        att('a', d(2), 'attend'),
        att('a', d(3), 'absent'),
        att('a', d(1, 10), 'attend'),
        att('a', d(2, 10), 'attend'),
        att('a', d(20, 10), 'absent'),
      ]);
      final running = StudentOverviewService.build(data,
          period: month, compare: true, asOf: DateTime(2026, 11, 3));
      expect(running.previous!.total, 2, reason: '10/1–10/3 才算');
      final finished = StudentOverviewService.build(data,
          period: month, compare: true, asOf: DateTime(2026, 12, 15));
      expect(finished.previous!.total, 3);
    });

    test('據點與學校篩選：統計只算篩選範圍，各據點列表仍列出全部據點', () {
      final o = StudentOverviewService.build(
          snap([
            att('a', d(2), 'attend'),
            att('b', d(2), 'absent', site: 'west'),
            att('c', d(2), 'attend', site: 'west'),
          ], profiles: const {
            'a': StudentProfileFacts(school: '合成國小'),
            'b': StudentProfileFacts(school: '合成國小'),
          }),
          period: month,
          filter: const OverviewFilter(siteId: 'west'));
      expect(o.students.map((s) => s.id), ['c', 'b'], reason: '依姓名排序');
      expect(o.siteRows.map((r) => r.site.id), ['east', 'west']);
      expect(o.siteRows.first.tally.total, 1);
      final school = StudentOverviewService.build(
          snap([
            att('a', d(2), 'attend'),
            att('b', d(2), 'absent', site: 'west'),
            att('c', d(2), 'attend', site: 'west'),
          ], profiles: const {
            'a': StudentProfileFacts(school: '合成國小'),
            'b': StudentProfileFacts(school: '合成國小'),
          }),
          period: month,
          filter: const OverviewFilter(school: ''));
      expect(school.students.map((s) => s.id), ['c'], reason: '未填學校');
    });
  });

  group('讀取與定時更新', () {
    test('fetch 讀取每個據點的期間紀錄與姓名，不受預設 100 筆限制', () async {
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final repo = demo.repository();
      final data =
          await StudentOverviewService(repo, profiles: demo.profileDirectory)
              .fetch(sites: demo.sites, from: month.from, to: month.to);
      final expected = demo.attendance.where((r) => month.contains(r.date));
      expect(data.attendance.length, expected.length);
      expect(data.attendance.length, greaterThan(100));
      expect(data.names, hasLength(demo.students.length));
      expect(data.profiles, hasLength(demo.students.length));
      await repo.events.close();
    });

    testWidgets('進入時抓一次，之後每 15 分鐘重抓；暫停時不抓，回到前景或重新進入立即抓', (tester) async {
      var now = DateTime(2026, 11, 30, 9);
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final repo = CountingRepository(demo);
      final cubit = StudentOverviewCubit(repo,
          profiles: demo.profileDirectory,
          compare: true,
          granularity: OverviewGranularity.month,
          clock: () => now)
        ..start();
      Future<void> advance(Duration by) async {
        now = now.add(by);
        await tester.pump(by);
        await tester.pump();
      }

      await tester.pump();
      final perFetch = demo.sites.length;
      expect(repo.attendanceReads, perFetch);
      expect(cubit.state.overview, isNotNull);
      expect(cubit.state.updatedAt, now);

      await advance(const Duration(minutes: 14));
      expect(repo.attendanceReads, perFetch, reason: '未滿 15 分鐘');
      await advance(const Duration(minutes: 1));
      expect(repo.attendanceReads, perFetch * 2);

      cubit.pause();
      await advance(const Duration(minutes: 40));
      expect(repo.attendanceReads, perFetch * 2, reason: '分頁隱藏時暫停');
      cubit.resume();
      await tester.pump();
      expect(repo.attendanceReads, perFetch * 3, reason: '已超過 15 分鐘，立即補抓');

      cubit.reenter();
      await tester.pump();
      expect(repo.attendanceReads, perFetch * 4, reason: '從明細／月報回來');

      cubit.selectSite('demo-west');
      await tester.pump();
      expect(repo.attendanceReads, perFetch * 4, reason: '換據點只重算，不重抓');
      expect(
          cubit.state.overview!.students.every((s) => s.siteId == 'demo-west'),
          isTrue);

      cubit.previousPeriod();
      await tester.pump();
      expect(repo.attendanceReads, perFetch * 5, reason: '換期間要抓新範圍');
      expect(cubit.state.period.from, d(1, 10));
      expect(cubit.state.canGoNext, isTrue);
      cubit.nextPeriod();
      await tester.pump();
      expect(cubit.state.canGoNext, isFalse, reason: '不能切到未來');
      cubit.nextPeriod();
      expect(cubit.state.period.from, d(1));
      // 假時鐘下不直接 await：關閉用的 microtask 要靠 pump 推進。
      unawaited(cubit.close());
      unawaited(repo.events.close());
      await tester.pump();
    });

    test('更新失敗保留上次資料並顯示錯誤；第一次就失敗顯示重新載入', () async {
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final repo = CountingRepository(demo);
      final cubit = StudentOverviewCubit(repo,
          profiles: demo.profileDirectory,
          clock: () => DateTime(2026, 11, 30, 9))
        ..start();
      await Future<void>.delayed(Duration.zero);
      await pumpEventQueue();
      expect(cubit.state.overview, isNotNull);
      repo.fail = true;
      await cubit.refresh();
      expect(cubit.state.overview, isNotNull, reason: '保留上次資料');
      expect(cubit.state.error, contains('讀取失敗'));
      await cubit.close();

      final failing = CountingRepository(demo)..fail = true;
      final first =
          StudentOverviewCubit(failing, clock: () => DateTime(2026, 11, 30, 9))
            ..start();
      await pumpEventQueue();
      expect(first.state.overview, isNull);
      expect(first.state.loading, isFalse);
      expect(first.state.error, contains('讀取失敗'));
      await first.close();
      await repo.events.close();
      await failing.events.close();
    });

    test('學生主檔讀取失敗時出缺勤照常，學校篩選停用', () async {
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final repo = demo.repository();
      final cubit = StudentOverviewCubit(repo,
          profiles: _FailingProfiles(), clock: () => DateTime(2026, 11, 30, 9))
        ..start();
      await pumpEventQueue();
      expect(cubit.state.overview, isNotNull);
      expect(cubit.state.error, isNull);
      expect(cubit.state.schoolsUnavailable, isTrue);
      expect(cubit.state.schools, isEmpty);
      await cubit.close();
      await repo.events.close();
    });

    test('明細頁沿用首頁帶入的期間與據點', () async {
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final repo = demo.repository();
      final lastWeek =
          OverviewPeriod(OverviewGranularity.week, DateTime(2026, 11, 25));
      final cubit = StudentOverviewCubit(repo,
          profiles: demo.profileDirectory,
          initialPeriod: lastWeek,
          initialSiteId: 'demo-south',
          clock: () => DateTime(2026, 11, 30, 9))
        ..start();
      await pumpEventQueue();
      expect(cubit.state.period, lastWeek);
      expect(cubit.state.siteId, 'demo-south');
      expect(cubit.state.overview!.period.from, d(23));
      await cubit.close();
      await repo.events.close();
    });

    test('沒有權限時不顯示資料', () async {
      final repo = MemoryRosterRepository();
      final cubit = StudentOverviewCubit(repo)..start();
      await pumpEventQueue();
      expect(cubit.state.overview, isNull);
      expect(cubit.state.error, contains('權限'));
      await cubit.close();
      await repo.events.close();
    });
  });

  group('畫面', () {
    final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
    final data = demo.snapshot(fetchedAt: DateTime(2026, 11, 30, 9, 5));
    StudentOverviewState stateFor(OverviewPeriod period,
            {bool compare = true,
            String? siteId,
            String? category,
            bool loading = false,
            String? error,
            bool empty = false}) =>
        StudentOverviewState(
            period: period,
            today: DateTime(2026, 11, 30),
            sites: demo.sites,
            siteId: siteId,
            category: category,
            loading: loading,
            error: error,
            updatedAt: DateTime(2026, 11, 30, 9, 5),
            schools: const ['示範國小', '示範國中', '示範實驗國小', '示範高中', ''],
            overview: loading || error != null
                ? null
                : StudentOverviewService.build(
                    empty
                        ? OverviewSnapshot(
                            sites: demo.sites,
                            names: const {},
                            profiles: const {},
                            attendance: const [],
                            performance: const [],
                            fetchedAt: DateTime(2026, 11, 30))
                        : data,
                    period: period,
                    compare: compare,
                    asOf: DateTime(2026, 11, 30),
                    filter: OverviewFilter(siteId: siteId)));

    Future<void> loadFonts(WidgetTester tester) => tester.runAsync(() async {
          for (final family in ['Roboto', 'OverviewQA']) {
            final font = FontLoader(family)
              ..addFont(Future.value(ByteData.sublistView(
                  await File('assets/fonts/report/NotoSansTC-Regular.ttf')
                      .readAsBytes())));
            await font.load();
          }
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await icons.load();
        });

    Widget host(Widget child, {bool dark = false, GlobalKey? boundary}) {
      final theme =
          SystemTheme(defaultDesignThemes().first, dark).materialTheme();
      // 測試環境的按鈕不繼承 textTheme 字型；補上同一套中文字型，截圖才不會是方框。
      const qa = TextStyle(fontFamily: 'OverviewQA');
      ButtonStyle? font(ButtonStyle? style) =>
          (style ?? const ButtonStyle()).copyWith(
              textStyle: WidgetStateProperty.resolveWith((states) =>
                  (style?.textStyle?.resolve(states) ?? const TextStyle())
                      .merge(qa)));
      return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'OverviewQA'),
              textButtonTheme:
                  TextButtonThemeData(style: font(theme.textButtonTheme.style)),
              outlinedButtonTheme: OutlinedButtonThemeData(
                  style: font(theme.outlinedButtonTheme.style)),
              elevatedButtonTheme: ElevatedButtonThemeData(
                  style: font(theme.elevatedButtonTheme.style)),
              filledButtonTheme: FilledButtonThemeData(
                  style: font(theme.filledButtonTheme.style))),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate
          ],
          locale: const Locale('zh', 'TW'),
          supportedLocales: const [Locale('zh', 'TW')],
          home: RepaintBoundary(
              key: boundary,
              child: Scaffold(
                  body: SafeArea(
                      child: Padding(
                          padding: const EdgeInsets.all(16), child: child)))));
    }

    /// 依頁面內容高度調整畫面後再截圖，整頁可見、不留大片空白。
    Future<void> fitToContent(
        WidgetTester tester, double width, double viewport) async {
      final scrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      final extent = tester
          .state<ScrollableState>(scrollable.first)
          .position
          .maxScrollExtent;
      tester.view.physicalSize = Size(width, viewport + extent);
      await tester.pumpAndSettle();
    }

    Future<void> capture(
            WidgetTester tester, GlobalKey boundary, String name) =>
        tester.runAsync(() async {
          final image = await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/overview-qa/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });

    Widget navigation(AdminSection section) => AdminNavigationBar(
        selected: section,
        onSelect: (_) {},
        demo: true,
        onTheme: () {},
        onExit: () {});

    StudentOverviewView home(StudentOverviewState state,
            {List<Object?>? opened, List<String?>? sites, Widget? ask}) =>
        StudentOverviewView(
            state: state,
            ask: ask,
            navigation: navigation(AdminSection.overview),
            onGranularity: (_) {},
            onPrevious: () {},
            onNext: () {},
            onSite: (id) => sites?.add(id),
            onRefresh: () {},
            onOpenReport: (kind) => opened?.add(kind));

    testWidgets('首頁四張卡與摘要數字：五種尺寸、明暗模式沒有溢位，並存截圖', (tester) async {
      await loadFonts(tester);
      final state = stateFor(month);
      for (final dark in [false, true]) {
        for (final size in const [
          Size(1194, 834),
          Size(834, 1194),
          Size(507, 768),
          Size(1024, 768),
          Size(768, 1024),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          final boundary = GlobalKey();
          await tester
              .pumpWidget(host(home(state), dark: dark, boundary: boundary));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$size dark=$dark');
          expect(find.text('班級出席狀況'), findsOneWidget);
          expect(find.text('請假類別比例'), findsOneWidget);
          expect(find.text('需要重點關注學生 前 5 位'), findsOneWidget);
          expect(find.textContaining('缺勤警報'), findsWidgets);
          expect(find.byKey(const ValueKey('metric-rate')), findsOneWidget);
          await fitToContent(tester, size.width, size.height);
          expect(tester.takeException(), isNull);
          await capture(tester, boundary,
              'after-${dark ? 'dark' : 'light'}-${size.width.toInt()}x${size.height.toInt()}');
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('AI 問句（WEB-A3）：首頁問句列、說明訊息、明細頁 AI 理解成，三尺寸明暗並存截圖',
        (tester) async {
      await loadFonts(tester);
      final state = stateFor(month);
      final query = ReportQuery(
          question: '東區上個月請病假的學生',
          kind: ReportQueryKind.attendance,
          period: month,
          siteId: 'demo-east',
          category: 'sick');
      Future<void> shot(Widget page, String name, Size size,
          {bool dark = false}) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        final boundary = GlobalKey();
        await tester.pumpWidget(host(page, dark: dark, boundary: boundary));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$name $size');
        await fitToContent(tester, size.width, size.height);
        expect(tester.takeException(), isNull, reason: '$name $size fit');
        await capture(tester, boundary,
            'ai-$name-${dark ? 'dark' : 'light'}-${size.width.toInt()}x${size.height.toInt()}');
      }

      for (final dark in [false, true]) {
        for (final size in const [
          Size(1194, 834),
          Size(834, 1194),
          Size(507, 768)
        ]) {
          await shot(home(state), 'before', size, dark: dark);
          await shot(
              home(state, ask: OverviewAskBar(onAsk: (_) {})), 'home', size,
              dark: dark);
          expect(find.text('用一句話找報表'), findsOneWidget);
          await shot(
              StudentOverviewReportView(
                  kind: OverviewReportKind.attendance,
                  state: stateFor(month,
                      compare: false, siteId: 'demo-east', category: 'sick'),
                  onGranularity: (_) {},
                  onPrevious: () {},
                  onNext: () {},
                  onSite: (_) {},
                  onSchool: (_) {},
                  onGrade: (_) {},
                  onCategory: (_) {},
                  onRefresh: () {},
                  onClearFilters: () {},
                  banner: OverviewAiQueryBanner(
                      question: query.question,
                      labels: query.labels(demo.sites),
                      onDismiss: () {})),
              'report',
              size,
              dark: dark);
          expect(find.text('「東區上個月請病假的學生」'), findsOneWidget);
        }
      }
      for (final (name, bar) in [
        (
          'busy',
          OverviewAskBar(onAsk: (_) {}, busy: true, initialText: '今年誰最需要關注')
        ),
        (
          'unsupported',
          OverviewAskBar(
              onAsk: (_) {},
              initialText: '誰數學最好',
              message: '報表沒有成績資料，可以改問「這個月誰的出席率最低」。',
              onDismissMessage: () {})
        ),
        (
          'unavailable',
          OverviewAskBar(
              onAsk: (_) {},
              initialText: '東區上個月請病假的學生',
              message: OverviewAskBar.unavailableMessage,
              messageTone: 'warning',
              onDismissMessage: () {})
        ),
      ]) {
        // 單獨元件沒有捲動容器；進度圈會一直轉，截圖時停住動畫。
        final page = TickerMode(
            enabled: false, child: SingleChildScrollView(child: bar));
        await shot(page, name, const Size(1194, 834));
        await shot(page, name, const Size(507, 768));
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('AI 報表（WEB-A4）：AI 組的報表頁三尺寸明暗並存截圖', (tester) async {
      await loadFonts(tester);
      final repository = demo.repository();
      final source = OverviewReportSource(
          service: StudentOverviewService(repository,
              profiles: demo.profileDirectory),
          sites: demo.sites,
          clock: () => DateTime(2026, 11, 30, 9));
      final queryContext =
          ReportQueryContext(today: DateTime(2026, 11, 30), sites: demo.sites);
      const period = {'granularity': 'month', 'anchorDate': '2026-11-01'};
      AiReportBlockView view(
              AiReportBlockType type, Map<String, Object?> props) =>
          AiReportBlockView(
              block: AiReportBlock.fromProps(type, props, queryContext));
      final layout = AiReportPageLayout(title: '東區上個月病假', items: [
        AiReportLayoutItem(
            view(AiReportBlockType.metric,
                {...period, 'metric': 'leave', 'site': '示範東區據點'}),
            compact: true),
        AiReportLayoutItem(
            view(AiReportBlockType.metric,
                {...period, 'metric': 'absent', 'site': '示範東區據點'}),
            compact: true),
        AiReportLayoutItem(
            view(AiReportBlockType.leaveShare, {...period, 'site': '示範東區據點'})),
        AiReportLayoutItem(view(AiReportBlockType.table, {
          ...period,
          'kind': 'leave',
          'category': 'sick',
          'site': '示範東區據點'
        })),
        AiReportLayoutItem(view(AiReportBlockType.openReport,
            {...period, 'kind': 'leave', 'category': 'sick'})),
      ]);
      Widget page({bool busy = false, String? message}) => AiReportView(
          questions: const ['東區上個月請病假的學生', '改成上週'],
          selected: 0,
          onSelect: (_) {},
          busy: busy,
          message: message,
          onRetry: () {},
          onRefresh: () {},
          reply: '這份報表看東區 11 月的請假，並列出病假名單。',
          onAsk: (_) {},
          report: busy || message != null
              ? null
              : AiReportScope(
                  source: source,
                  sites: demo.sites,
                  onOpenReport: (_) {},
                  child: layout));
      Future<void> shot(Widget child, String name, Size size,
          {bool dark = false}) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        final boundary = GlobalKey();
        await tester.pumpWidget(host(TickerMode(enabled: false, child: child),
            dark: dark, boundary: boundary));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(tester.takeException(), isNull, reason: '$name $size');
        await fitToContent(tester, size.width, size.height);
        expect(tester.takeException(), isNull, reason: '$name $size fit');
        await capture(tester, boundary,
            'ai4-$name-${dark ? 'dark' : 'light'}-${size.width.toInt()}x${size.height.toInt()}');
      }

      for (final dark in [false, true]) {
        for (final size in const [
          Size(1194, 834),
          Size(834, 1194),
          Size(507, 768)
        ]) {
          await shot(page(), 'page', size, dark: dark);
          expect(find.text('東區上個月病假'), findsOneWidget);
          expect(find.text('請假紀錄'), findsOneWidget);
        }
      }
      await shot(page(busy: true), 'busy', const Size(1194, 834));
      await shot(page(message: OverviewAskBar.unavailableMessage), 'failed',
          const Size(507, 768));
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      unawaited(repository.events.close());
    });

    testWidgets('改前：登入後首頁是月出席報表（截圖對照）', (tester) async {
      await loadFonts(tester);
      final repo = demo.repository();
      final report = MonthlyAttendanceService.build(
          month: DateTime(2026, 11),
          site: demo.sites.first,
          students: demo.students,
          enrollments: demo.enrollments,
          records: demo.attendance,
          sessions: demo.sessions);
      await repo.events.close();
      for (final dark in [false, true]) {
        for (final size in const [
          Size(1194, 834),
          Size(834, 1194),
          Size(507, 768)
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          final boundary = GlobalKey();
          await tester.pumpWidget(host(
              MonthlyAttendanceView(
                  state: MonthlyAttendanceState(
                      month: DateTime(2026, 11),
                      sites: demo.sites,
                      siteId: demo.sites.first.id,
                      report: report,
                      loading: false),
                  demo: true,
                  onMonth: (_) {},
                  onSite: (_) {},
                  onDownload: () {},
                  onRetry: () {},
                  onExit: () {},
                  onTheme: () {}),
              dark: dark,
              boundary: boundary));
          await tester.pumpAndSettle();
          await fitToContent(tester, size.width, size.height);
          await capture(tester, boundary,
              'before-${dark ? 'dark' : 'light'}-${size.width.toInt()}x${size.height.toInt()}');
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('查看報表與點據點列會回呼', (tester) async {
      tester.view.physicalSize = const Size(1194, 2400);
      tester.view.devicePixelRatio = 1;
      final opened = <Object?>[], sites = <String?>[];
      await tester.pumpWidget(
          host(home(stateFor(month), opened: opened, sites: sites)));
      await tester.pumpAndSettle();
      for (final kind in OverviewReportKind.values) {
        await tester.tap(find.byKey(ValueKey('open-report-${kind.name}')));
      }
      expect(opened, OverviewReportKind.values);
      await tester
          .tap(find.byKey(const ValueKey('overview-site-row-demo-west')));
      expect(sites, ['demo-west']);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('載入中、空資料、錯誤都有對應畫面', (tester) async {
      tester.view.physicalSize = const Size(834, 1194);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(host(home(stateFor(month, loading: true))));
      await tester.pump();
      expect(find.text('正在讀取學生概況…'), findsOneWidget);
      await tester
          .pumpWidget(host(home(stateFor(month, error: '資料讀取失敗，請檢查連線後重試。'))));
      await tester.pump();
      expect(find.text('資料讀取失敗，請檢查連線後重試。'), findsOneWidget);
      expect(find.text('重新載入'), findsOneWidget);
      await tester.pumpWidget(host(home(stateFor(month, empty: true))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('這段期間沒有請假紀錄。'), findsOneWidget);
      expect(find.text('沒有連續無故缺勤 3 次以上的學生。'), findsOneWidget);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('明細報表：四種報表、分類篩選、年級停用說明，並存截圖', (tester) async {
      await loadFonts(tester);
      final year =
          OverviewPeriod(OverviewGranularity.year, DateTime(2026, 11, 30));
      for (final kind in OverviewReportKind.values) {
        for (final size in const [Size(1194, 834), Size(507, 768)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          final boundary = GlobalKey();
          await tester.pumpWidget(host(
              StudentOverviewReportView(
                  kind: kind,
                  state: stateFor(
                      kind == OverviewReportKind.alerts ? year : month,
                      compare: false),
                  onGranularity: (_) {},
                  onPrevious: () {},
                  onNext: () {},
                  onSite: (_) {},
                  onSchool: (_) {},
                  onGrade: (_) {},
                  onCategory: (_) {},
                  onRefresh: () {},
                  onClearFilters: () {}),
              boundary: boundary));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$kind $size');
          await fitToContent(tester, size.width, size.height);
          expect(find.text(kind.title), findsOneWidget);
          expect(find.text('學生資料尚未填年級'), findsOneWidget);
          await capture(tester, boundary,
              'report-${kind.name}-light-${size.width.toInt()}x${size.height.toInt()}');
        }
      }
      // 出席報表依「病假」篩選：只列有病假的學生，且依病假次數排序。
      tester.view.physicalSize = const Size(1194, 3000);
      final state = stateFor(month, compare: false, category: 'sick');
      await tester.pumpWidget(host(StudentOverviewReportView(
          kind: OverviewReportKind.attendance,
          state: state,
          onGranularity: (_) {},
          onPrevious: () {},
          onNext: () {},
          onSite: (_) {},
          onSchool: (_) {},
          onGrade: (_) {},
          onCategory: (_) {},
          onRefresh: () {},
          onClearFilters: () {})));
      await tester.pumpAndSettle();
      final withSick = state.overview!.students
          .where((s) => s.tally.leaveOf(LeaveCategory.sick) > 0)
          .length;
      expect(find.text('$withSick 位學生', findRichText: true), findsNothing);
      expect(find.textContaining('$withSick 位學生'), findsOneWidget);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}

class _FailingProfiles implements StudentProfileDirectory {
  @override
  Future<Map<String, StudentProfileFacts>> fetch() =>
      Future.error(TimeoutException('合成逾時'));
}
