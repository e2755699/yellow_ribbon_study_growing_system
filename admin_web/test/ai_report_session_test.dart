import 'dart:convert';
import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:admin_web/ai_report/a2ui_reply.dart';
import 'package:admin_web/ai_report/ai_report_page.dart';
import 'package:admin_web/ai_report/ai_report_session.dart';
import 'package:admin_web/ai_report/report_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yellow_ribbon_study_growing_system/admin/gemini_client.dart';
import 'package:yellow_ribbon_study_growing_system/admin/student_overview_demo.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/student_overview_service.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';

// 合成資料：示範據點與示範同學，今天固定為 2026-11-30。
final today = DateTime(2026, 11, 30);
final demo = studentOverviewDemo(today: today);
final queryContext = ReportQueryContext(
  today: today,
  sites: demo.sites,
  schools: const ['示範國小'],
  grades: const ['小三'],
  studentNames: const ['示範同學03'],
);

/// 依使用者訊息最後指定的 surfaceId 回一份 A2UI 報表（格式同 Gemini 實際回覆）。
String reportReply(
  String surfaceId, {
  bool unsupported = false,
  bool hyphenIds = false,
}) {
  final components = unsupported
      ? [
          {
            'component': 'ReportPage',
            'id': 'root',
            'title': '無法提供成績查詢',
            'children': ['n'],
          },
          {'component': 'Note', 'id': 'n', 'text': '報表沒有成績資料，可以改問出缺勤。'},
        ]
      : [
          {
            'component': 'ReportPage',
            'id': 'root',
            'title': '東區上個月病假',
            'children': ['m', 't', 'o'],
          },
          {
            'component': 'MetricTile',
            'id': 'm',
            'metric': 'leave',
            'granularity': 'month',
            'anchorDate': '2026-11-15',
            'site': '示範東區據點',
          },
          {
            'component': 'ReportTable',
            'id': 't',
            'kind': 'leave',
            'category': 'sick',
            'granularity': 'month',
            'anchorDate': '2026-11-15',
            'site': '示範東區據點',
          },
          {
            'component': 'OpenReport',
            'id': 'o',
            'kind': 'leave',
            'category': 'sick',
            'granularity': 'month',
            'anchorDate': '2026-11-15',
            'site': '示範東區據點',
          },
        ];
  if (hyphenIds) {
    final rename = {'m': 'tile-leave', 't': 'table-leave', 'o': 'open-report'};
    for (final c in components) {
      c['id'] = rename[c['id']] ?? c['id']!;
      if (c['children'] case final List<Object?> kids) {
        c['children'] = [for (final k in kids) rename[k] ?? k!];
      }
    }
  }
  final message = [
    {
      'version': '1.0',
      'createSurface': {
        'surfaceId': surfaceId,
        'catalogId': reportCatalogId,
        'components': components,
      },
    },
  ];
  return '這是你要的報表。\n<a2ui-json>\n${jsonEncode(message)}\n</a2ui-json>';
}

http.Response gemini(String text) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': text},
            ],
          },
        },
      ],
    }),
  ),
  200,
);

/// 假的 Gemini：記錄每次請求，依指定的 surfaceId 回覆。
class FakeGemini {
  final requests = <Map<String, dynamic>>[];
  String Function(String surfaceId, String question) reply = (id, _) =>
      reportReply(id);
  int failures = 0;

  GeminiClient client() => GeminiClient(
    apiKey: 'test-key',
    projectId: 'test-project',
    retryDelay: Duration.zero,
    client: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(body);
      if (failures > 0) {
        failures--;
        return http.Response('unavailable', 503);
      }
      final last = body['contents'].last['parts'][0]['text'] as String;
      final id = RegExp(r'report-\d+').firstMatch(last)!.group(0)!;
      return gemini(reply(id, last));
    }),
  );
}

void main() {
  test('T1／T5 問一句：建立 surface 與回覆；送出內容遮蔽姓名、只有選項名稱', () async {
    final fake = FakeGemini();
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await session.ask('示範同學03 上個月在東區請病假嗎');
    final entry = session.current!;
    expect(entry.error, isNull);
    expect(entry.surface, isNotNull);
    expect(entry.reply, contains('這是你要的報表'));
    final sent = jsonEncode(fake.requests.single);
    expect(sent, isNot(contains('示範同學03')));
    final question =
        fake.requests.single['contents'].single['parts'][0]['text'] as String;
    expect(question, startsWith('某位學生 上個月在東區請病假嗎'));
    expect(question, contains('report-1'));
    final system =
        fake.requests.single['systemInstruction']['parts'][0]['text'] as String;
    expect(system, contains('2026-11-30'));
    expect(system, contains('示範東區據點'));
    expect(system, isNot(contains('示範同學')));
    session.dispose();
  });

  test('T3 追問帶著上一輪對話、建立新的 surface，可切回前一份', () async {
    final fake = FakeGemini();
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await session.ask('東區上個月請病假的學生');
    await session.ask('改成上週');
    expect(session.entries, hasLength(2));
    expect(session.entries[1].surface, isNot(same(session.entries[0].surface)));
    final second = fake.requests[1]['contents'] as List;
    expect([for (final c in second) c['role']], ['user', 'model', 'user']);
    expect(second.last['parts'][0]['text'], contains('report-2'));
    session.select(0);
    expect(session.current!.question, '東區上個月請病假的學生');
    session.dispose();
  });

  test('T4 做不到的問題以說明區塊回覆', () async {
    final fake = FakeGemini()
      ..reply = (id, _) => reportReply(id, unsupported: true);
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await session.ask('誰數學最好');
    expect(session.current!.surface, isNotNull);
    expect(session.current!.error, isNull);
    session.dispose();
  });

  test('T7 回覆沒有報表或服務失敗時顯示說明，重試成功', () async {
    final fake = FakeGemini()..reply = (_, __) => '我不確定。';
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await session.ask('東區上個月');
    expect(session.current!.error, AiReportSession.parseFailedMessage);
    fake.reply = (id, _) => reportReply(id);
    await session.retry();
    expect(session.current!.error, isNull);
    expect(session.current!.surface, isNotNull);

    fake.failures = 2;
    await session.ask('西區這週');
    expect(session.current!.error, OverviewAskBar.unavailableMessage);
    expect(session.busy, isFalse);
    session.dispose();
  });

  test('Gemini 偶爾用連字號當元件 id：改成底線並更新參照，解析成功', () {
    final fixed = normalizeComponentIds(
      reportReply('report-1', hyphenIds: true),
    );
    expect(fixed, isNot(contains('"tile-leave"')));
    expect(fixed, contains('"tile_leave"'));
    final agent =
        A2uiGenerator(
          catalogs: [CatalogConfig(buildReportCatalog(queryContext))],
          inferenceFormatFactory: const DirectJsonFormatFactory(),
        ).createProcessor(
          A2uiRendererCapabilities.forCatalogIds([
            reportCatalogId,
          ], version: A2uiProtocolVersion.v1_0),
        );
    expect(
      () => agent.parseResponse(
        reportReply('report-1', hyphenIds: true),
        state: agent.createState(),
      ),
      throwsA(anything),
      reason: '未處理的回覆確實會被 A2UI 拒絕',
    );
    expect(agent.parseResponse(fixed, state: agent.createState()), isNotEmpty);
    const plain = '沒有區塊的回覆';
    expect(normalizeComponentIds(plain), plain);
    const broken = '<a2ui-json>[不是 JSON</a2ui-json>';
    expect(normalizeComponentIds(broken), broken);
  });

  test('連字號 id 的回覆在對話中自動修正；回不出報表時自動再問一次', () async {
    final fake = FakeGemini()
      ..reply = (id, _) => reportReply(id, hyphenIds: true);
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await session.ask('今年誰最需要關注');
    expect(session.current!.surface, isNotNull);
    expect(fake.requests, hasLength(1));

    var calls = 0;
    fake.reply = (id, _) => ++calls == 1 ? '我不確定。' : reportReply(id);
    await session.ask('西區這週');
    expect(session.current!.error, isNull);
    expect(session.current!.surface, isNotNull);
    expect(fake.requests, hasLength(3), reason: '第一次回覆失敗後自動再問一次');
    final retried =
        fake.requests.last['contents'].last['parts'][0]['text'] as String;
    expect(retried, contains('report-3'), reason: '重問用新的 surfaceId');
    session.dispose();
  });

  testWidgets('AI 報表頁畫出 AI 組的區塊，數字由示範資料計算', (tester) async {
    final fake = FakeGemini();
    final session = AiReportSession(
      client: fake.client(),
      context: queryContext,
    );
    await tester.runAsync(() => session.ask('東區上個月請病假的學生'));
    final repository = demo.repository();
    final opened = <ReportQuery>[];
    tester.view.physicalSize = const Size(1194, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
        home: AiReportPage(
          session: session,
          sites: demo.sites,
          service: StudentOverviewService(
            repository,
            profiles: demo.profileDirectory,
          ),
          clock: () => DateTime(2026, 11, 30, 9),
          onOpenReport: opened.add,
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('東區上個月病假'), findsOneWidget);
    expect(find.text('請假人次'), findsWidgets);
    expect(find.text('請假紀錄'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('ai-report-open')));
    await tester.tap(find.byKey(const ValueKey('ai-report-open')));
    expect(opened.single.siteId, 'demo-east');
    expect(opened.single.category, 'sick');
    session.dispose();
    await repository.events.close();
  });
}
