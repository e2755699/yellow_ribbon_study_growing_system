import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yellow_ribbon_study_growing_system/admin/gemini_client.dart';
import 'package:yellow_ribbon_study_growing_system/admin/student_overview_demo.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/ai_report.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/memory_roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/repo/roster_repository.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/overview_report_source.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/student_overview_service.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_blocks.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';

// 合成資料：示範據點與示範同學，今天固定為 2026-11-30（星期一）。
final today = DateTime(2026, 11, 30);
final demo = studentOverviewDemo(today: today);
final context = ReportQueryContext(
    today: today,
    sites: demo.sites,
    schools: const ['示範國小', '示範國中'],
    grades: const ['小三', '國一'],
    studentNames: const ['示範同學03']);

http.Response geminiText(String text) => http.Response.bytes(
    utf8.encode(jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': text}
            ]
          }
        }
      ]
    })),
    200);

/// 記錄出席紀錄讀了幾次，確認同一期間共用一次讀取。
class CountingRepository extends MemoryRosterRepository {
  CountingRepository()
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

OverviewReportSource sourceFor(
        RosterRepository repository) =>
    OverviewReportSource(
        service:
            StudentOverviewService(repository, profiles: demo.profileDirectory),
        sites: demo.sites,
        clock: () => DateTime(2026, 11, 30, 9));

AiReportBlock block(String type, Map<String, Object?> props) =>
    AiReportBlock.fromProps(
        AiReportBlockType.values.byName(type), props, context);

Widget host(Widget child,
        {OverviewReportSource? source, ValueChanged<ReportQuery>? onOpen}) =>
    MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: Scaffold(
            body: SingleChildScrollView(
                child: AiReportScope(
                    source: source ?? sourceFor(CountingRepository()),
                    sites: demo.sites,
                    onOpenReport: onOpen,
                    child: child))));

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('Gemini client', () {
    test('T5 請求：系統提示與對話分角色，中文以 ASCII 跳脫，回覆串起所有 part', () async {
      late http.Request sent;
      final client = GeminiClient(
          apiKey: 'test-key',
          projectId: 'test-project',
          model: 'test-model',
          client: MockClient((request) async {
            sent = request;
            return geminiText('好的<a2ui-json>[]</a2ui-json>');
          }));
      final text = await client.generate('系統提示', [
        (fromUser: true, text: '東區上個月'),
        (fromUser: false, text: '前一份報表'),
        (fromUser: true, text: '改成上週'),
      ]);
      expect(text, '好的<a2ui-json>[]</a2ui-json>');
      expect(sent.url.toString(),
          'https://firebasevertexai.googleapis.com/v1beta/projects/test-project/models/test-model:generateContent');
      expect(sent.headers['x-goog-api-key'], 'test-key');
      expect(sent.body.codeUnits.every((c) => c < 0x80), isTrue,
          reason: '中文要跳脫成 \\uXXXX');
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(body['systemInstruction']['parts'][0]['text'], '系統提示');
      expect([for (final c in body['contents']) c['role']],
          ['user', 'model', 'user']);
      expect(body['contents'][2]['parts'][0]['text'], '改成上週');
    });

    test('Google 前端偶發的 HTML 400 與 5xx 重試一次；JSON 400 不重試', () async {
      var calls = 0;
      GeminiClient client(List<http.Response> responses) => GeminiClient(
          apiKey: 'k',
          projectId: 'p',
          retryDelay: Duration.zero,
          client: MockClient((_) async => responses[calls++]));
      calls = 0;
      expect(
          await client([
            http.Response('<h1>Bad Request</h1>', 400),
            geminiText('ok'),
          ]).generate('s', [(fromUser: true, text: 'q')]),
          'ok');
      expect(calls, 2);
      calls = 0;
      await expectLater(
          client([
            http.Response('{"error":{"code":400}}', 400),
            geminiText('不該用到'),
          ]).generate('s', [(fromUser: true, text: 'q')]),
          throwsA(isA<ReportQueryUnavailable>()));
      expect(calls, 1);
      calls = 0;
      await expectLater(
          client([
            http.Response('busy', 503),
            http.Response('busy', 503),
          ]).generate('s', [(fromUser: true, text: 'q')]),
          throwsA(isA<ReportQueryUnavailable>()));
      expect(calls, 2);
    });

    test('T7 逾時、斷線、空回覆都回報無法使用', () async {
      Future<void> fails(MockClient mock) => expectLater(
          GeminiClient(
                  apiKey: 'k',
                  projectId: 'p',
                  client: mock,
                  timeout: const Duration(milliseconds: 10))
              .generate('s', [(fromUser: true, text: 'q')]),
          throwsA(isA<ReportQueryUnavailable>()));
      await fails(MockClient((_) => Completer<http.Response>().future));
      await fails(MockClient((_) async => throw http.ClientException('off')));
      await fails(MockClient((_) async => geminiText('  ')));
    });

    test('ASCII JSON 解回來與原本相同（含 emoji 代理對）', () {
      const value = {'text': '東區 😀 "引號"'};
      final ascii = GeminiClient.asciiJson(value);
      expect(ascii.codeUnits.every((c) => c < 0x80), isTrue);
      expect(jsonDecode(ascii), value);
    });
  });

  group('區塊參數', () {
    test('T6 據點名稱對成 ID；未知據點、未來日期、未知指標、分類名稱都能處理', () {
      final metric = block('metric', {
        'metric': 'unknown',
        'granularity': 'month',
        'anchorDate': '2027-05-01',
        'site': '不存在的據點',
      });
      expect(metric.metric, AiReportMetric.attendanceRate);
      expect(metric.query!.siteId, isNull);
      expect(metric.query!.period.contains(BusinessDate('2026-11-30')), isTrue);
      final table = block('table', {
        'kind': 'leave',
        'category': '病假',
        'granularity': 'month',
        'anchorDate': '2026-11-01',
        'site': '示範東區據點',
        'limit': 5,
      });
      expect(table.query!.kind, ReportQueryKind.leave);
      expect(table.query!.category, 'sick');
      expect(table.query!.siteId, 'demo-east');
      expect(table.limit, 5);
      expect(
          block('trend', {
            'kind': 'alerts',
            'granularity': 'week',
            'anchorDate': '2026-11-30'
          }).query!.kind,
          ReportQueryKind.attendance,
          reason: '圖表區塊不受 kind 影響');
      expect(block('note', {'text': ' 說明 '}).text, '說明');
    });

    test('內容相同的區塊簽章相同，畫面重建時不重新計算', () {
      Map<String, Object?> props() => {
            'metric': 'leave',
            'granularity': 'week',
            'anchorDate': '2026-11-30'
          };
      expect(block('metric', props()).signature,
          block('metric', props()).signature);
      expect(block('metric', props()).signature,
          isNot(block('metric', {...props(), 'metric': 'absent'}).signature));
    });
  });

  group('資料來源', () {
    test('T8 同一期間只讀一次；數字與首頁同條件一致；失敗不留在快取', () async {
      final repo = CountingRepository();
      final source = sourceFor(repo);
      final query = (block('metric', {
        'granularity': 'month',
        'anchorDate': '2026-11-01',
        'site': '示範東區據點',
      })).query!;
      final results = await Future.wait([
        source.overview(query),
        source.overview(query),
        source.overview(query, compare: false)
      ]);
      expect(repo.attendanceReads, demo.sites.length,
          reason: '三個區塊共用一次讀取（每個據點一次）');
      final snapshot = demo.snapshot(fetchedAt: today);
      final expected = StudentOverviewService.build(snapshot,
          period: query.period,
          compare: true,
          asOf: today,
          filter: const OverviewFilter(siteId: 'demo-east'));
      expect(results.first.total.total, expected.total.total);
      expect(results.first.total.present, expected.total.present);
      expect(results.first.total.leaveTotal, expected.total.leaveTotal);
      expect(results.first.previous?.total, expected.previous?.total);

      final broken = CountingRepository()..fail = true;
      final failing = sourceFor(broken);
      await expectLater(failing.overview(query), throwsA(anything));
      broken.fail = false;
      expect((await failing.overview(query)).total.total, expected.total.total,
          reason: '失敗後重試會重新讀取');
      await repo.events.close();
      await broken.events.close();
    });
  });

  group('元件', () {
    testWidgets('每種區塊都用後台元件畫出本機計算的結果；開啟完整報表帶入條件', (tester) async {
      final opened = <ReportQuery>[];
      final period = {'granularity': 'month', 'anchorDate': '2026-11-01'};
      await tester.pumpWidget(host(
          AiReportPageLayout(title: '示範報表', items: [
            AiReportLayoutItem(
                AiReportBlockView(
                    block: block('metric', {...period, 'metric': 'leave'})),
                compact: true),
            AiReportLayoutItem(
                AiReportBlockView(block: block('trend', period))),
            AiReportLayoutItem(
                AiReportBlockView(block: block('leaveShare', period))),
            AiReportLayoutItem(
                AiReportBlockView(block: block('siteComparison', period))),
            AiReportLayoutItem(AiReportBlockView(
                block: block('table', {
              ...period,
              'kind': 'leave',
              'category': 'sick',
              'site': '示範東區據點',
              'limit': 2,
            }))),
            AiReportLayoutItem(AiReportBlockView(
                block: block('openReport', {...period, 'kind': 'leave'}))),
            AiReportLayoutItem(
                AiReportBlockView(block: block('note', {'text': '合成說明'}))),
          ]),
          onOpen: opened.add));
      expect(find.text('正在計算…'), findsWidgets);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('示範報表'), findsOneWidget);
      expect(find.text('請假人次'), findsWidgets);
      expect(find.text('出席趨勢'), findsOneWidget);
      expect(find.text('請假類別比例'), findsOneWidget);
      expect(find.text('各據點出席率'), findsOneWidget);
      expect(find.text('請假紀錄'), findsOneWidget);
      expect(find.textContaining('顯示前 2 筆'), findsOneWidget);
      expect(find.text('合成說明'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('ai-report-open')));
      await tester.tap(find.byKey(const ValueKey('ai-report-open')));
      expect(opened.single.kind, ReportQueryKind.leave);
    });

    testWidgets('區塊讀取失敗顯示重新載入，不影響其他區塊', (tester) async {
      final repo = CountingRepository()..fail = true;
      await tester.pumpWidget(host(
          AiReportBlockView(
              block: block('trend',
                  {'granularity': 'week', 'anchorDate': '2026-11-30'})),
          source: sourceFor(repo)));
      await settle(tester);
      expect(find.text('這個區塊讀取失敗，請檢查連線後重試。'), findsOneWidget);
      repo.fail = false;
      await tester.tap(find.text('重新載入'));
      await settle(tester);
      expect(find.text('出席趨勢'), findsOneWidget);
      expect(find.text('這個區塊讀取失敗，請檢查連線後重試。'), findsNothing);
      unawaited(repo.events.close());
    });

    testWidgets('AI 報表頁：處理中、失敗重試、切換問題', (tester) async {
      Widget page(AiReportView view) => MaterialApp(
          theme:
              SystemTheme(defaultDesignThemes().first, false).materialTheme(),
          home: Scaffold(body: view));
      var retried = 0;
      final selected = <int>[];
      await tester.pumpWidget(page(AiReportView(
          questions: const ['東區上個月請病假的學生'],
          selected: 0,
          busy: true,
          onAsk: (_) {})));
      await tester.pump();
      expect(find.byKey(const ValueKey('ai-report-busy')), findsOneWidget);
      await tester.pumpWidget(page(AiReportView(
          questions: const ['東區上個月請病假的學生'],
          selected: 0,
          message: OverviewAskBar.unavailableMessage,
          onRetry: () => retried++,
          onAsk: (_) {})));
      await tester.tap(find.text('重試'));
      expect(retried, 1);
      await tester.pumpWidget(page(AiReportView(
          questions: const ['東區上個月請病假的學生', '改成上週'],
          selected: 1,
          onSelect: selected.add,
          reply: '這是上週的報表。',
          report: const Text('合成報表'),
          onAsk: (_) {})));
      expect(find.text('接著問'), findsOneWidget);
      expect(find.text('這是上週的報表。'), findsOneWidget);
      expect(find.text('合成報表'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ai-report-question-0')));
      expect(selected, [0]);
    });
  });
}
