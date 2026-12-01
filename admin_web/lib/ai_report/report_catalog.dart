import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:json_schema_builder/json_schema_builder.dart'
    hide ValidationResult;
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/ai_report.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_blocks.dart';

/// AI 報表的 A2UI 目錄（WEB-A4）。只有這些元件，畫面一律用後台的正式元件；
/// 不提供按鈕、輸入框、影音等基本元件。
const reportCatalogId =
    'https://yellow-ribbon-growing-admin.web.app/a2ui/report-catalog-v1.json';

/// 目錄元件名稱 → 區塊種類。
const reportBlockTypes = {
  'MetricTile': AiReportBlockType.metric,
  'AttendanceTrend': AiReportBlockType.trend,
  'LeaveShare': AiReportBlockType.leaveShare,
  'SiteComparison': AiReportBlockType.siteComparison,
  'ReportTable': AiReportBlockType.table,
  'OpenReport': AiReportBlockType.openReport,
  'Note': AiReportBlockType.note,
};

/// 依目前帳號可選的據點、學校、年級建立目錄；選項名稱會出現在提示詞中，
/// 不含任何學生資料。
CatalogImplementation buildReportCatalog(ReportQueryContext context) {
  Schema choice(List<String> values, String description) => values.isEmpty
      ? Schema.string(description: description)
      : Schema.string(description: description, enumValues: values);
  final categories = <String, String>{
    for (final kind in ReportQueryKind.values) ...kind.categories,
  };
  Map<String, Schema> scope() => {
    'granularity': Schema.string(
      description: '期間粒度',
      enumValues: ['day', 'week', 'month', 'year'],
    ),
    'anchorDate': Schema.string(description: '期間內任一天，YYYY-MM-DD'),
    'site': choice([for (final s in context.sites) s.name], '地區（據點）；問題沒提到就省略'),
    'school': choice([
      for (final s in context.schools)
        if (s.isNotEmpty) s,
    ], '學校；問題沒提到就省略'),
    'grade': choice(context.grades, '年級；問題沒提到就省略'),
  };
  final kinds = ReportQueryKind.values.map((k) => k.name).toList();
  final kindHelp = ReportQueryKind.values
      .map((k) => '${k.name}=${k.title}（分類：${k.categories.keys.join('／')}）')
      .join('；');
  final category = Schema.string(
    description:
        '分類鍵值，需屬於該 kind：${categories.entries.map((e) => '${e.key}=${e.value}').join('、')}',
  );

  ComponentImplementation block(
    String name,
    String description,
    Map<String, Schema> properties, {
    List<String> required = const ['granularity', 'anchorDate'],
  }) => ComponentImplementation(
    name: name,
    schema: Schema.object(
      description: description,
      properties: properties,
      required: required,
    ),
    builder: (context, node, props, buildChild) => AiReportBlockView(
      block: AiReportBlock.fromProps(reportBlockTypes[name]!, {
        for (final key in props.keys) key: props.value(key),
      }, _contextOf(context)),
    ),
  );

  return CatalogImplementation(
    id: reportCatalogId,
    protocolVersion: A2uiProtocolVersion.v1_0,
    components: [
      ComponentImplementation(
        name: 'ReportPage',
        schema: Schema.object(
          description: '每份報表的根元件（id 為 root）：標題與由上而下的區塊。',
          properties: {
            'title': Schema.string(description: '繁體中文短標題，不含數字以外的統計結果'),
            'children': Schema.fromMap({
              r'$ref': r'common_types.json#/$defs/ChildList',
            }),
          },
          required: ['title', 'children'],
        ),
        builder: (context, node, props, buildChild) => AiReportPageLayout(
          title: props.string('title') ?? 'AI 報表',
          items: [
            for (final child in props.children('children'))
              AiReportLayoutItem(
                KeyedSubtree(
                  key: NodeKey(child.instanceId),
                  child: buildChild(child),
                ),
                compact: child.type == 'MetricTile',
              ),
          ],
        ),
      ),
      block('MetricTile', '一個摘要數字，由 App 從出缺勤紀錄計算；不要自己提供數字。', {
        'metric': Schema.string(
          description: 'attendanceRate=出席率、present=實到人次、leave=請假人次、absent=無故缺勤',
          enumValues: [for (final m in AiReportMetric.values) m.name],
        ),
        ...scope(),
      }),
      block('AttendanceTrend', '每日（年粒度為每月）出席長條圖：實到、請假、無故缺勤。', scope()),
      block('LeaveShare', '請假類別比例（事假、病假、喪假、其他）。', scope()),
      block('SiteComparison', '各據點出席率比較；site 只用來標示重點據點。', scope()),
      block(
        'ReportTable',
        '名單明細表，與後台明細報表相同。kind：$kindHelp',
        {
          'kind': Schema.string(enumValues: kinds),
          'category': category,
          'limit': Schema.integer(description: '最多列數；要「前 N 名」時填 N'),
          ...scope(),
        },
        required: ['kind', 'granularity', 'anchorDate'],
      ),
      block(
        'OpenReport',
        '開啟後台完整明細報表的按鈕，參數與對應的 ReportTable 相同。',
        {
          'kind': Schema.string(enumValues: kinds),
          'category': category,
          ...scope(),
        },
        required: ['kind', 'granularity', 'anchorDate'],
      ),
      block(
        'Note',
        '一段繁體中文說明。報表回答不了時用它說明原因並舉可以改問的例子；不要寫統計數字或學生姓名。',
        {'text': Schema.string()},
        required: ['text'],
      ),
    ],
  );
}

/// 目錄建立後，選項可能隨資料更新（例如學校清單），區塊從畫面上的
/// [AiReportQueryContext] 取最新的核對條件。
ReportQueryContext _contextOf(BuildContext context) =>
    AiReportQueryContext.of(context);

/// 提供區塊核對 AI 參數用的 [ReportQueryContext]。
class AiReportQueryContext extends InheritedWidget {
  const AiReportQueryContext({
    super.key,
    required this.value,
    required super.child,
  });
  final ReportQueryContext value;

  static ReportQueryContext of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AiReportQueryContext>()!.value;

  @override
  bool updateShouldNotify(AiReportQueryContext oldWidget) =>
      value != oldWidget.value;
}
