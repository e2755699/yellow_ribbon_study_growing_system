import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:yellow_ribbon_study_growing_system/admin/student_overview_demo.dart';
import 'package:yellow_ribbon_study_growing_system/domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/ai_report.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/overview_report_source.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/student_overview.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_grade.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/student_overview_service.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_blocks.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_blocks.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_charts.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_controls.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/student_overview_report_view.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/student_overview_view.dart';
import '../gallery_environment.dart';

/// 後台學生概況（WEB-A2）的展示。只用合成資料，不初始化 Firebase。
final _today = DateTime(2026, 11, 30);
final _demo = studentOverviewDemo(today: _today);
final _data = _demo.snapshot(fetchedAt: DateTime(2026, 11, 30, 9, 5));
final _grades = {
  for (final facts in _demo.profiles.values)
    if (facts.grade case final grade?) grade
}.toList()
  ..sort((a, b) =>
      StudentGrade.labels.indexOf(a).compareTo(StudentGrade.labels.indexOf(b)));

StudentOverviewState demoOverviewState(
    {OverviewGranularity granularity = OverviewGranularity.month,
    bool compare = true,
    String? siteId,
    String? category,
    String variant = 'ready'}) {
  final period = OverviewPeriod(granularity, _today);
  final empty = OverviewSnapshot(
      sites: _demo.sites,
      names: const {},
      profiles: const {},
      attendance: const [],
      performance: const [],
      fetchedAt: _today);
  return StudentOverviewState(
      period: period,
      today: _today,
      sites: _demo.sites,
      siteId: siteId,
      category: category,
      loading: variant == 'loading',
      error: variant == 'error' ? '資料讀取失敗，請檢查連線後重試。' : null,
      updatedAt: DateTime(2026, 11, 30, 9, 5),
      schools: const ['示範國小', '示範國中', '示範實驗國小', '示範高中', ''],
      grades: _grades,
      overview: variant == 'loading' || variant == 'error'
          ? null
          : StudentOverviewService.build(variant == 'empty' ? empty : _data,
              period: period,
              compare: compare,
              asOf: _today,
              filter: OverviewFilter(siteId: siteId)));
}

Widget _padded(Widget child) =>
    Padding(padding: const EdgeInsets.all(16), child: child);

Widget _home(StudentOverviewState state, {Widget? ask}) => ProductPreview(
    builder: (_) => _padded(StudentOverviewView(
        ask: ask,
        state: state,
        navigation: AdminNavigationBar(
            selected: AdminSection.overview,
            onSelect: (_) {},
            demo: true,
            onTheme: () {},
            onExit: () {}),
        onGranularity: (_) {},
        onPrevious: () {},
        onNext: () {},
        onSite: (_) {},
        onRefresh: () {},
        onOpenReport: (_) {})));

@widgetbook.UseCase(name: 'Overview month', type: StudentOverviewView)
Widget overviewMonth(BuildContext context) => _home(demoOverviewState());
@widgetbook.UseCase(name: 'Overview week', type: StudentOverviewView)
Widget overviewWeek(BuildContext context) =>
    _home(demoOverviewState(granularity: OverviewGranularity.week));
@widgetbook.UseCase(name: 'Overview single site', type: StudentOverviewView)
Widget overviewSite(BuildContext context) =>
    _home(demoOverviewState(siteId: 'demo-east'));
@widgetbook.UseCase(name: 'Overview loading', type: StudentOverviewView)
Widget overviewLoading(BuildContext context) =>
    _home(demoOverviewState(variant: 'loading'));
@widgetbook.UseCase(name: 'Overview empty', type: StudentOverviewView)
Widget overviewEmpty(BuildContext context) =>
    _home(demoOverviewState(variant: 'empty'));
@widgetbook.UseCase(name: 'Overview error', type: StudentOverviewView)
Widget overviewError(BuildContext context) =>
    _home(demoOverviewState(variant: 'error'));
@widgetbook.UseCase(name: 'Overview with AI ask', type: StudentOverviewView)
Widget overviewAsk(BuildContext context) =>
    _home(demoOverviewState(), ask: OverviewAskBar(onAsk: (_) {}));

Widget _report(OverviewReportKind kind,
        {OverviewGranularity granularity = OverviewGranularity.month,
        String? category,
        String? siteId,
        Widget? banner}) =>
    ProductPreview(
        builder: (_) => _padded(StudentOverviewReportView(
            kind: kind,
            state: demoOverviewState(
                granularity: granularity,
                compare: false,
                category: category,
                siteId: siteId),
            onGranularity: (_) {},
            onPrevious: () {},
            onNext: () {},
            onSite: (_) {},
            onSchool: (_) {},
            onGrade: (_) {},
            onCategory: (_) {},
            onRefresh: () {},
            onClearFilters: () {},
            banner: banner)));

@widgetbook.UseCase(
    name: 'Attendance report sick leave', type: StudentOverviewReportView)
Widget reportAttendance(BuildContext context) =>
    _report(OverviewReportKind.attendance, category: 'sick');
@widgetbook.UseCase(name: 'Leave report', type: StudentOverviewReportView)
Widget reportLeave(BuildContext context) => _report(OverviewReportKind.leave);
@widgetbook.UseCase(name: 'Attention report', type: StudentOverviewReportView)
Widget reportAttention(BuildContext context) =>
    _report(OverviewReportKind.attention);
@widgetbook.UseCase(
    name: 'Absence alert report year', type: StudentOverviewReportView)
Widget reportAlerts(BuildContext context) =>
    _report(OverviewReportKind.alerts, granularity: OverviewGranularity.year);
@widgetbook.UseCase(
    name: 'Report filtered empty', type: StudentOverviewReportView)
Widget reportFilteredEmpty(BuildContext context) =>
    _report(OverviewReportKind.alerts,
        granularity: OverviewGranularity.day, category: 'ended');

Widget _tile(String variant) => ProductPreview(
    builder: (_) => _padded(SizedBox(
        width: 280,
        child: switch (variant) {
          'better' => const OverviewMetricTile(
              label: '出席率',
              value: '91%',
              icon: Icons.how_to_reg_outlined,
              toneKey: 'success',
              caption: '實到 412／452 筆',
              delta: '較上個月同期 +4 百分點',
              deltaUp: true,
              deltaTone: OverviewDeltaTone.better,
              series: [.86, .9, null, .88, .93, .91]),
          'worse' => const OverviewMetricTile(
              label: '無故缺勤',
              value: '18',
              icon: Icons.person_off_outlined,
              toneKey: 'error',
              caption: '警報 3 位',
              delta: '較上週同期 +5',
              deltaUp: true,
              deltaTone: OverviewDeltaTone.worse,
              series: [1, 3, 2, 5, 7]),
          _ => const OverviewMetricTile(
              label: '請假人次',
              value: '0',
              icon: Icons.event_busy_outlined,
              toneKey: 'info'),
        })));

@widgetbook.UseCase(name: 'Metric better', type: OverviewMetricTile)
Widget metricBetter(BuildContext context) => _tile('better');
@widgetbook.UseCase(name: 'Metric worse', type: OverviewMetricTile)
Widget metricWorse(BuildContext context) => _tile('worse');
@widgetbook.UseCase(name: 'Metric no comparison', type: OverviewMetricTile)
Widget metricNone(BuildContext context) => _tile('none');

Widget _trend(OverviewGranularity granularity, {bool empty = false}) =>
    ProductPreview(
        builder: (_) => _padded(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const OverviewLegend(items: attendanceLegend),
                  const SizedBox(height: 16),
                  OverviewTrendChart(
                      today: _today,
                      points: demoOverviewState(
                              granularity: granularity,
                              variant: empty ? 'empty' : 'ready')
                          .overview!
                          .trend),
                ])));

@widgetbook.UseCase(name: 'Daily trend month', type: OverviewTrendChart)
Widget trendMonth(BuildContext context) => _trend(OverviewGranularity.month);
@widgetbook.UseCase(name: 'Monthly trend year', type: OverviewTrendChart)
Widget trendYear(BuildContext context) => _trend(OverviewGranularity.year);
@widgetbook.UseCase(name: 'Trend without records', type: OverviewTrendChart)
Widget trendEmpty(BuildContext context) =>
    _trend(OverviewGranularity.week, empty: true);
@widgetbook.UseCase(name: 'Attendance legend', type: OverviewLegend)
Widget legend(BuildContext context) => ProductPreview(
    builder: (_) => _padded(const OverviewLegend(items: attendanceLegend)));

@widgetbook.UseCase(name: 'Leave share', type: OverviewDonutChart)
Widget donut(BuildContext context) => ProductPreview(
    builder: (_) =>
        _padded(const OverviewDonutChart(centerLabel: '請假人次', segments: [
          OverviewDonutSegment('事假', 18, 'info'),
          OverviewDonutSegment('病假', 14, 'accent3'),
          OverviewDonutSegment('喪假', 2, 'accent1'),
          OverviewDonutSegment('其他', 6, 'secondaryText'),
        ])));
@widgetbook.UseCase(
    name: 'Leave share single category', type: OverviewDonutChart)
Widget donutSingle(BuildContext context) => ProductPreview(
    builder: (_) =>
        _padded(const OverviewDonutChart(centerLabel: '請假人次', segments: [
          OverviewDonutSegment('事假', 0, 'info'),
          OverviewDonutSegment('病假', 3, 'accent3'),
          OverviewDonutSegment('喪假', 0, 'accent1'),
          OverviewDonutSegment('其他', 0, 'secondaryText'),
        ])));
@widgetbook.UseCase(name: 'Sparkline with gap', type: OverviewSparkline)
Widget sparkline(BuildContext context) => ProductPreview(
    builder: (_) => _padded(const SizedBox(
        width: 240,
        child: OverviewSparkline(
            values: [3, 5, null, 4, 6, 8, 7], toneKey: 'success'))));

@widgetbook.UseCase(name: 'Period week or month', type: OverviewPeriodSelector)
Widget periodHome(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewPeriodSelector(
        period: OverviewPeriod(OverviewGranularity.week, _today),
        granularities: const [
          OverviewGranularity.week,
          OverviewGranularity.month
        ],
        onGranularity: (_) {},
        onPrevious: () {},
        onNext: () {},
        canNext: false)));
@widgetbook.UseCase(name: 'Period day to year', type: OverviewPeriodSelector)
Widget periodReport(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewPeriodSelector(
        period: OverviewPeriod(OverviewGranularity.year, DateTime(2025, 6)),
        granularities: OverviewGranularity.values,
        onGranularity: (_) {},
        onPrevious: () {},
        onNext: () {},
        canNext: true)));

@widgetbook.UseCase(name: 'Admin navigation demo', type: AdminNavigationBar)
Widget navDemo(BuildContext context) => ProductPreview(
    builder: (_) => _padded(AdminNavigationBar(
        selected: AdminSection.overview,
        onSelect: (_) {},
        demo: true,
        onTheme: () {},
        onExit: () {})));
@widgetbook.UseCase(
    name: 'Admin navigation monthly report', type: AdminNavigationBar)
Widget navMonthly(BuildContext context) => ProductPreview(
    builder: (_) => _padded(AdminNavigationBar(
        selected: AdminSection.monthlyReport,
        onSelect: (_) {},
        onTheme: () {},
        onExit: () {})));

/// AI 問句（WEB-A3）：合成問句與 AI 理解的條件，不呼叫 AI。
final _aiQuery = ReportQuery(
    question: '東區上個月請病假的學生',
    kind: ReportQueryKind.attendance,
    period: OverviewPeriod(OverviewGranularity.month, DateTime(2026, 11, 1)),
    siteId: 'demo-east',
    category: 'sick');

@widgetbook.UseCase(
    name: 'Report from AI question', type: StudentOverviewReportView)
Widget reportFromAi(BuildContext context) =>
    _report(OverviewReportKind.attendance,
        category: 'sick',
        siteId: 'demo-east',
        banner: OverviewAiQueryBanner(
            question: _aiQuery.question,
            labels: _aiQuery.labels(_demo.sites),
            onDismiss: () {}));

@widgetbook.UseCase(name: 'Ask idle', type: OverviewAskBar)
Widget askIdle(BuildContext context) =>
    ProductPreview(builder: (_) => _padded(OverviewAskBar(onAsk: (_) {})));
@widgetbook.UseCase(name: 'Ask busy', type: OverviewAskBar)
Widget askBusy(BuildContext context) => ProductPreview(
    builder: (_) => _padded(
        OverviewAskBar(onAsk: (_) {}, busy: true, initialText: '今年誰最需要關注')));
@widgetbook.UseCase(name: 'Ask unsupported', type: OverviewAskBar)
Widget askUnsupported(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewAskBar(
        onAsk: (_) {},
        initialText: '誰數學最好',
        message: '報表沒有成績資料，可以改問「這個月誰的出席率最低」。',
        onDismissMessage: () {})));
@widgetbook.UseCase(name: 'Ask unavailable', type: OverviewAskBar)
Widget askUnavailable(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewAskBar(
        onAsk: (_) {},
        initialText: '東區上個月請病假的學生',
        message: OverviewAskBar.unavailableMessage,
        messageTone: 'warning',
        onDismissMessage: () {})));

@widgetbook.UseCase(name: 'AI query banner', type: OverviewAiQueryBanner)
Widget aiBanner(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewAiQueryBanner(
        question: _aiQuery.question,
        labels: _aiQuery.labels(_demo.sites),
        onDismiss: () {})));

@widgetbook.UseCase(name: 'Notice loading', type: OverviewNotice)
Widget noticeLoading(BuildContext context) => ProductPreview(
    builder: (_) => _padded(const OverviewNotice(
        message: '正在讀取學生概況…', icon: Icons.hourglass_empty, busy: true)));
@widgetbook.UseCase(name: 'Notice error retry', type: OverviewNotice)
Widget noticeError(BuildContext context) => ProductPreview(
    builder: (_) => _padded(OverviewNotice(
        message: '資料讀取失敗，請檢查連線後重試。',
        icon: Icons.cloud_off_outlined,
        actionLabel: '重新載入',
        onAction: () {})));

@widgetbook.UseCase(name: 'Report table', type: OverviewReportTable)
Widget table(BuildContext context) => ProductPreview(
    builder: (_) => _padded(const OverviewReportTable(columns: [
          OverviewColumn('學生', width: 200),
          OverviewColumn('無故缺勤', width: 84, numeric: true),
          OverviewColumn('狀態', width: 120),
        ], rows: [
          [
            OverviewCellText('示範同學03', subtitle: '示範東區據點・示範國中', bold: true),
            OverviewCellText('4', bold: true),
            OverviewStatusChip('持續中', toneKey: 'error'),
          ],
          [
            OverviewCellText('這是一位用來確認長姓名顯示的合成學生同學',
                subtitle: '示範西區據點・未填學校', bold: true),
            OverviewCellText('3'),
            OverviewStatusChip('已回來上課', toneKey: 'success'),
          ],
        ])));
@widgetbook.UseCase(name: 'Cell text with subtitle', type: OverviewCellText)
Widget cell(BuildContext context) => ProductPreview(
    builder: (_) => _padded(
        const OverviewCellText('示範同學01', subtitle: '示範東區據點・示範國小', bold: true)));
@widgetbook.UseCase(name: 'Status chips', type: OverviewStatusChip)
Widget chips(BuildContext context) => ProductPreview(
    builder: (_) => _padded(const Wrap(spacing: 8, children: [
          OverviewStatusChip('持續中', toneKey: 'error'),
          OverviewStatusChip('已回來上課', toneKey: 'success'),
          OverviewStatusChip('關注 5', toneKey: 'warning'),
          OverviewStatusChip('病假'),
        ])));
@widgetbook.UseCase(name: 'Site filter all sites', type: OverviewSiteField)
Widget siteField(BuildContext context) => ProductPreview(
    builder: (_) => _padded(SizedBox(
        width: 320,
        child: OverviewSiteField(state: demoOverviewState(), onSite: (_) {}))));
@widgetbook.UseCase(name: 'Update status', type: OverviewUpdateStatus)
Widget updateStatus(BuildContext context) => ProductPreview(
    builder: (_) =>
        _padded(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OverviewUpdateStatus(state: demoOverviewState(), onRefresh: () {}),
          const SizedBox(height: 12),
          OverviewUpdateStatus(
              state: StudentOverviewState(
                  period: OverviewPeriod(OverviewGranularity.month, _today),
                  today: _today,
                  sites: _demo.sites,
                  updatedAt: DateTime(2026, 11, 30, 8, 50),
                  error: '資料讀取失敗，請檢查連線後重試。',
                  overview: demoOverviewState().overview),
              onRefresh: () {}),
        ])));

// AI 報表（WEB-A4）：區塊由示範資料在本機計算，不呼叫 AI。
final _aiSource = OverviewReportSource(
    service: StudentOverviewService(_demo.repository(),
        profiles: _demo.profileDirectory),
    sites: _demo.sites,
    clock: () => DateTime(2026, 11, 30, 9));
final _aiContext = ReportQueryContext(today: _today, sites: _demo.sites);
const _aiPeriod = {'granularity': 'month', 'anchorDate': '2026-11-01'};
AiReportBlock _aiBlock(AiReportBlockType type, Map<String, Object?> props) =>
    AiReportBlock.fromProps(type, props, _aiContext);

/// 正式頁面中區塊放在 AiReportView 的捲動容器內；展示時同樣可捲動。
Widget _aiScope(Widget child) => ProductPreview(
    builder: (_) => SingleChildScrollView(
        child: _padded(AiReportScope(
            source: _aiSource,
            sites: _demo.sites,
            onOpenReport: (_) {},
            child: child))));

AiReportPageLayout _aiLayout() => AiReportPageLayout(title: '東區上個月病假', items: [
      AiReportLayoutItem(
          AiReportBlockView(
              block: _aiBlock(AiReportBlockType.metric,
                  {..._aiPeriod, 'metric': 'leave', 'site': '示範東區據點'})),
          compact: true),
      AiReportLayoutItem(
          AiReportBlockView(
              block: _aiBlock(AiReportBlockType.metric, {
            ..._aiPeriod,
            'metric': 'attendanceRate',
            'site': '示範東區據點'
          })),
          compact: true),
      AiReportLayoutItem(AiReportBlockView(
          block: _aiBlock(
              AiReportBlockType.leaveShare, {..._aiPeriod, 'site': '示範東區據點'}))),
      AiReportLayoutItem(AiReportBlockView(
          block: _aiBlock(AiReportBlockType.table, {
        ..._aiPeriod,
        'kind': 'leave',
        'category': 'sick',
        'site': '示範東區據點'
      }))),
      AiReportLayoutItem(AiReportBlockView(
          block: _aiBlock(AiReportBlockType.openReport,
              {..._aiPeriod, 'kind': 'leave', 'category': 'sick'}))),
    ]);

@widgetbook.UseCase(name: 'AI report layout', type: AiReportPageLayout)
Widget aiLayout(BuildContext context) => _aiScope(_aiLayout());

@widgetbook.UseCase(name: 'AI block trend', type: AiReportBlockView)
Widget aiBlockTrend(BuildContext context) => _aiScope(
    AiReportBlockView(block: _aiBlock(AiReportBlockType.trend, _aiPeriod)));
@widgetbook.UseCase(name: 'AI block site comparison', type: AiReportBlockView)
Widget aiBlockSites(BuildContext context) => _aiScope(AiReportBlockView(
    block: _aiBlock(AiReportBlockType.siteComparison, _aiPeriod)));
@widgetbook.UseCase(name: 'AI block note', type: AiReportBlockView)
Widget aiBlockNote(BuildContext context) => _aiScope(AiReportBlockView(
    block: _aiBlock(
        AiReportBlockType.note, {'text': '報表沒有成績資料，可以改問「這個月誰的出席率最低」。'})));

@widgetbook.UseCase(name: 'AI report busy', type: AiReportView)
Widget aiViewBusy(BuildContext context) => ProductPreview(
    builder: (_) => _padded(AiReportView(
        questions: const ['東區上個月請病假的學生'],
        selected: 0,
        busy: true,
        onAsk: (_) {})));
@widgetbook.UseCase(name: 'AI report failed', type: AiReportView)
Widget aiViewFailed(BuildContext context) => ProductPreview(
    builder: (_) => _padded(AiReportView(
        questions: const ['東區上個月請病假的學生'],
        selected: 0,
        message: OverviewAskBar.unavailableMessage,
        onRetry: () {},
        onAsk: (_) {})));
@widgetbook.UseCase(name: 'AI report with history', type: AiReportView)
Widget aiViewReport(BuildContext context) => ProductPreview(
    builder: (_) => _padded(AiReportView(
        questions: const ['東區上個月請病假的學生', '改成上週'],
        selected: 0,
        onSelect: (_) {},
        reply: '這份報表看東區 11 月的請假與病假名單。',
        onRefresh: () {},
        onAsk: (_) {},
        report: AiReportScope(
            source: _aiSource,
            sites: _demo.sites,
            onOpenReport: (_) {},
            child: _aiLayout()))));
