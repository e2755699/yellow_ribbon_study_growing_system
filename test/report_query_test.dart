import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yellow_ribbon_study_growing_system/admin/gemini_report_query_interpreter.dart';
import 'package:yellow_ribbon_study_growing_system/admin/student_overview_demo.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/report_ask_cubit/report_ask_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/student_overview.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/student_overview_report_view.dart';

// 合成資料：今天固定為 2026-12-01（星期二）。
const east = ClassSite('east', '合成東區據點', order: 1);
const west = ClassSite('west', '合成西區據點', order: 2);
final today = DateTime(2026, 12, 1);
final context = ReportQueryContext(
    today: today,
    sites: const [east, west],
    schools: const ['合成國小', '合成國中', ''],
    grades: const ['小三', '國一'],
    studentNames: const ['合成甲同學', '合成乙']);

ReportAnswer parse(Map<String, dynamic> json, [String question = '問句']) =>
    ReportQueryParser.parse(question, json, context);

ReportQuery ready(ReportAnswer answer) => (answer as ReportAnswerReady).query;

/// Gemini 回覆的外層格式：candidates[0].content.parts[].text 是 JSON 字串。
http.Response gemini(Map<String, dynamic> answer) => http.Response.bytes(
    utf8.encode(jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': jsonEncode(answer)}
            ]
          }
        }
      ]
    })),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'});

class FakeInterpreter implements ReportQueryInterpreter {
  FakeInterpreter(this.reply);
  final FutureOr<ReportAnswer> Function(String question) reply;
  final asked = <String>[];
  @override
  Future<ReportAnswer> interpret(
      String question, ReportQueryContext context) async {
    asked.add(question);
    return reply(question);
  }
}

Widget host(Widget child) => MaterialApp(
    theme: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
    home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('AI 回覆核對', () {
    test('T1 東區上個月請病假：出席報表・月・上個月・東區・病假', () {
      final q = ready(parse({
        'kind': 'attendance',
        'granularity': 'month',
        'anchorDate': '2026-11-01',
        'site': '合成東區據點',
        'category': 'sick',
      }, '東區上個月請病假的學生'));
      expect(q.kind, ReportQueryKind.attendance);
      expect(q.period.granularity, OverviewGranularity.month);
      expect(q.period.from, BusinessDate('2026-11-01'));
      expect(q.siteId, 'east');
      expect(q.category, 'sick');
      expect(q.question, '東區上個月請病假的學生');
      expect(q.labels(context.sites), ['出席報表', '2026 年 11 月', '合成東區據點', '病假']);
    });

    test('T2／T3 今年與本週：年、週粒度以今天計算', () {
      final year = ready(parse({
        'kind': 'attention',
        'granularity': 'year',
        'anchorDate': '2026-12-01',
      }));
      expect(year.kind, ReportQueryKind.attention);
      expect(year.period.from, BusinessDate('2026-01-01'));
      final week = ready(parse({
        'kind': 'alerts',
        'granularity': 'week',
        'anchorDate': '2026-12-01'
      }));
      expect(week.kind, ReportQueryKind.alerts);
      expect(week.period.from, BusinessDate('2026-11-30'));
    });

    test('T6 對不到的據點／學校／年級／分類一律忽略；未來與錯誤日期改用今天', () {
      final q = ready(parse({
        'kind': 'leave',
        'granularity': 'week',
        'anchorDate': '2027-03-01',
        'site': '不存在的據點',
        'school': '不存在的學校',
        'grade': '高三',
        'category': 'late', // 請假報表沒有遲到分類
      }));
      expect(q.siteId, isNull);
      expect(q.school, isNull);
      expect(q.grade, isNull);
      expect(q.category, isNull);
      expect(q.period.contains(BusinessDate('2026-12-01')), isTrue);
      final bad = ready(parse(
          {'kind': 'leave', 'granularity': 'nonsense', 'anchorDate': '上個月'}));
      expect(bad.period.granularity, OverviewGranularity.month);
      expect(bad.period.contains(BusinessDate('2026-12-01')), isTrue);
      final known = ready(parse({
        'kind': 'attendance',
        'granularity': 'month',
        'anchorDate': '2026-12-01',
        'school': '合成國中',
        'grade': '國一',
      }));
      expect(known.school, '合成國中');
      expect(known.grade, '國一');
    });

    test('T5 做不到：回傳原因；沒給原因用預設說明；不認得的種類視為服務異常', () {
      final answer = parse({
        'kind': 'unsupported',
        'granularity': 'month',
        'anchorDate': '2026-12-01',
        'reason': '報表沒有成績資料，可以改問「這個月誰的出席率最低」。',
      });
      expect((answer as ReportAnswerUnsupported).reason, contains('成績'));
      final silent = parse(
          {'kind': 'unsupported', 'granularity': 'month', 'anchorDate': ''});
      expect((silent as ReportAnswerUnsupported).reason,
          ReportQueryParser.unsupportedFallback);
      expect(() => parse({'kind': 'grades', 'anchorDate': ''}),
          throwsA(isA<ReportQueryUnavailable>()));
    });

    test('T4 姓名遮蔽：長名字先換，單字不換', () {
      expect(
          ReportQueryParser.maskNames(
              '合成甲同學和合成乙這週有沒有來', ['合成乙', '合成甲同學', '甲', '']),
          '某位學生和某位學生這週有沒有來');
    });

    test('分類鍵值與明細頁的分類膠囊一致', () {
      for (final kind in OverviewReportKind.values) {
        final ui = {
          for (final option in kind.categories)
            if (option.value != null) option.value!: option.label
        };
        expect(ReportQueryKind.values.byName(kind.name).categories, ui,
            reason: kind.name);
      }
    });
  });

  group('Gemini（Firebase AI Logic）', () {
    test('T4 送出內容：遮蔽姓名、只有選項名稱，結果正確核對', () async {
      late http.Request sent;
      final interpreter = GeminiReportQueryInterpreter(
          apiKey: 'test-key',
          projectId: 'test-project',
          model: 'test-model',
          client: MockClient((request) async {
            sent = request;
            return gemini({
              'kind': 'leave',
              'granularity': 'month',
              'anchorDate': '2026-11-10',
              'site': '合成西區據點',
              'category': 'personal',
            });
          }));
      final answer = await interpreter.interpret('合成甲同學上個月在西區請事假嗎', context);
      expect(sent.url.toString(),
          'https://firebasevertexai.googleapis.com/v1beta/projects/test-project/models/test-model:generateContent');
      expect(sent.headers['x-goog-api-key'], 'test-key');
      expect(sent.headers['Content-Type'], contains('charset=utf-8'));
      final body = utf8.decode(sent.bodyBytes);
      expect(body, isNot(contains('合成甲同學')));
      expect(body, isNot(contains('合成乙')));
      expect(body, contains('某位學生上個月在西區請事假嗎'));
      expect(body, contains('2026-12-01'));
      final schema = (jsonDecode(body)['generationConfig']['responseSchema']
          as Map)['properties'] as Map;
      expect(schema['site']['enum'], ['合成東區據點', '合成西區據點']);
      expect(schema['school']['enum'], ['合成國小', '合成國中']);
      expect(schema['grade']['enum'], ['小三', '國一']);
      final query = ready(answer);
      expect(query.question, '合成甲同學上個月在西區請事假嗎',
          reason: '畫面顯示使用者原本的問句，只有送出的內容遮蔽');
      expect(query.kind, ReportQueryKind.leave);
      expect(query.siteId, 'west');
      expect(query.category, 'personal');
    });

    test('沒有學校或年級時不送空的選項清單', () {
      final body = GeminiReportQueryInterpreter.requestBody(
          '問句', ReportQueryContext(today: today, sites: const [east]));
      final props =
          body['generationConfig']['responseSchema']['properties'] as Map;
      expect(props['school'], isNot(contains('enum')));
      expect(props['grade'], isNot(contains('enum')));
    });

    test('T7 未開通、伺服器錯誤、格式錯、逾時都回報服務無法使用', () async {
      Future<void> expectUnavailable(MockClient client,
          {Duration timeout = const Duration(seconds: 5)}) async {
        final interpreter = GeminiReportQueryInterpreter(
            apiKey: 'k', projectId: 'p', client: client, timeout: timeout);
        await expectLater(interpreter.interpret('問句', context),
            throwsA(isA<ReportQueryUnavailable>()));
      }

      await expectUnavailable(MockClient((_) async => http.Response(
          '{"error":{"code":400,"message":"genai config not found"}}', 400)));
      await expectUnavailable(
          MockClient((_) async => http.Response('<h1>Bad Request</h1>', 500)));
      await expectUnavailable(MockClient((_) async => http.Response.bytes(
          utf8.encode(
              '{"candidates":[{"content":{"parts":[{"text":"不是 JSON"}]}}]}'),
          200)));
      await expectUnavailable(
          MockClient((_) async => throw http.ClientException('offline')));
      await expectUnavailable(
          MockClient((_) => Completer<http.Response>().future),
          timeout: const Duration(milliseconds: 10));
    });
  });

  group('問句流程（ReportAskCubit）', () {
    final query = ReportQuery(
        question: 'q',
        kind: ReportQueryKind.alerts,
        period: OverviewPeriod(OverviewGranularity.week, today));

    test('翻好就進入 ready，開啟後回到 idle；空白問句不送出', () async {
      final fake = FakeInterpreter((_) => ReportAnswerReady(query));
      final cubit = ReportAskCubit(fake);
      final states = <ReportAskStatus>[];
      final sub = cubit.stream.listen((s) => states.add(s.status));
      await cubit.ask('   ', context);
      expect(fake.asked, isEmpty);
      await cubit.ask(' 這週有誰連續缺課 ', context);
      expect(fake.asked, ['這週有誰連續缺課']);
      expect(cubit.state.query, same(query));
      cubit.opened();
      await Future<void>.delayed(Duration.zero);
      expect(states, [
        ReportAskStatus.asking,
        ReportAskStatus.ready,
        ReportAskStatus.idle
      ]);
      await sub.cancel();
      await cubit.close();
    });

    test('T9 處理中不能重送；過長問句截到 200 字', () async {
      final gate = Completer<ReportAnswer>();
      final fake = FakeInterpreter((_) => gate.future);
      final cubit = ReportAskCubit(fake);
      final first = cubit.ask('x' * 250, context);
      await cubit.ask('第二次', context);
      expect(fake.asked, hasLength(1));
      expect(fake.asked.single, hasLength(ReportAskCubit.maxLength));
      gate.complete(const ReportAnswerUnsupported('做不到'));
      await first;
      expect(cubit.state.status, ReportAskStatus.unsupported);
      expect(cubit.state.message, '做不到');
      cubit.dismiss();
      expect(cubit.state.status, ReportAskStatus.idle);
      await cubit.close();
    });

    test('T7 服務失敗顯示改用查看報表的說明', () async {
      final cubit = ReportAskCubit(FakeInterpreter(
          (_) => throw const ReportQueryUnavailable('HTTP 500')));
      await cubit.ask('上個月出席', context);
      expect(cubit.state.status, ReportAskStatus.failed);
      expect(cubit.state.message, ReportAskCubit.unavailableMessage);
      await cubit.close();
    });
  });

  group('元件', () {
    testWidgets('T9 空白時送出停用；按範例直接送出；處理中全部停用', (tester) async {
      final asked = <String>[];
      await tester.pumpWidget(host(OverviewAskBar(onAsk: asked.add)));
      FilledButton submit() => tester.widget<FilledButton>(
          find.byKey(const ValueKey('overview-ask-submit')));
      expect(submit().onPressed, isNull);
      await tester.enterText(
          find.byKey(const ValueKey('overview-ask-field')), '今年誰最需要關注');
      await tester.pump();
      expect(submit().onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('overview-ask-submit')));
      await tester
          .tap(find.byKey(const ValueKey('overview-ask-example-這週有誰連續缺課')));
      expect(asked, ['今年誰最需要關注', '這週有誰連續缺課']);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('overview-ask-clear')));
      await tester.pump();
      expect(find.byKey(const ValueKey('overview-ask-clear')), findsNothing);
      expect(submit().onPressed, isNull);
      await tester.pumpWidget(host(
          OverviewAskBar(onAsk: asked.add, busy: true, initialText: '處理中的問句')));
      expect(submit().onPressed, isNull);
      expect(find.text('AI 解讀中…'), findsOneWidget);
    });

    testWidgets('T5／T7 顯示說明並可關閉；T8 明細頁顯示 AI 理解的條件', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(host(OverviewAskBar(
          onAsk: (_) {},
          message: ReportAskCubit.unavailableMessage,
          messageTone: 'warning',
          onDismissMessage: () => dismissed++)));
      expect(find.text(ReportAskCubit.unavailableMessage), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('overview-ask-message')),
          matching: find.byIcon(Icons.close)));
      expect(dismissed, 1);
      await tester.pumpWidget(host(const OverviewAiQueryBanner(
          question: '東區上個月請病假的學生',
          labels: ['出席報表', '2026 年 11 月', '合成東區據點', '病假'])));
      expect(find.text('「東區上個月請病假的學生」'), findsOneWidget);
      expect(find.text('病假'), findsOneWidget);
    });
  });

  group('年級篩選（FB-A8 接入）', () {
    testWidgets('示範資料有年級，清單依小一～高三排序；AI 帶入的學校、年級、分類成為明細頁初始篩選', (tester) async {
      final demo = studentOverviewDemo(today: DateTime(2026, 11, 30));
      final cubit = StudentOverviewCubit(demo.repository(),
          profiles: demo.profileDirectory,
          clock: () => DateTime(2026, 11, 30, 9),
          initialPeriod:
              OverviewPeriod(OverviewGranularity.month, DateTime(2026, 11, 1)),
          initialSchool: '示範國小',
          initialGrade: '小三',
          initialCategory: 'sick');
      cubit.start();
      for (var i = 0; i < 20 && cubit.state.overview == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final state = cubit.state;
      expect(state.overview, isNotNull);
      expect(state.school, '示範國小');
      expect(state.grade, '小三');
      expect(state.category, 'sick');
      expect(state.grades, isNotEmpty);
      final order = [
        for (final g in state.grades)
          [
            '小一',
            '小二',
            '小三',
            '小四',
            '小五',
            '小六',
            '國一',
            '國二',
            '國三',
            '高一',
            '高二',
            '高三'
          ].indexOf(g)
      ];
      expect(order, [...order]..sort());
      expect(state.overview!.students, isNotEmpty);
      expect(cubit.studentNames, contains('示範同學01'));
      unawaited(cubit.close());
      await tester.pump();
    });
  });
}
