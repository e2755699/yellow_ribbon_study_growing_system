import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_section_card.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import '../../../domain/model/roster/ai_report.dart';
import '../../../domain/model/roster/report_query.dart';
import '../../../domain/model/roster/roster_models.dart';
import '../../../domain/model/roster/student_overview.dart';
import '../../../domain/service/overview_report_source.dart';
import 'overview_blocks.dart';
import 'overview_charts.dart';
import 'student_overview_report_view.dart';
import 'student_overview_view.dart';

/// AI 報表頁（WEB-A4）共用的資料來源、據點清單與「開啟完整報表」動作。
class AiReportScope extends InheritedWidget {
  const AiReportScope(
      {super.key,
      required this.source,
      required this.sites,
      this.onOpenReport,
      required super.child});
  final OverviewReportSource source;
  final List<ClassSite> sites;
  final ValueChanged<ReportQuery>? onOpenReport;

  static AiReportScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AiReportScope>();
    assert(scope != null, 'AiReportBlockView 需要放在 AiReportScope 之下');
    return scope!;
  }

  @override
  bool updateShouldNotify(AiReportScope oldWidget) =>
      source != oldWidget.source ||
      sites != oldWidget.sites ||
      onOpenReport != oldWidget.onOpenReport;
}

/// AI 組出的一頁報表：標題、AI 的說明，以及各區塊。
///
/// 連續的摘要數字（[AiReportLayoutItem.compact]）排成一列一到四格，其他區塊滿版。
class AiReportPageLayout extends StatelessWidget {
  const AiReportPageLayout(
      {super.key, required this.title, required this.items});
  final String title;
  final List<AiReportLayoutItem> items;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 960
          ? 4
          : box.maxWidth >= 440
              ? 2
              : 1;
      final children = <Widget>[
        Text(title,
            style: TextStyle(
                fontSize: ds.metric('headingSize') * .8,
                fontWeight: FontWeight.w700,
                color: ds.color('primaryText'))),
      ];
      var i = 0;
      while (i < items.length) {
        children.add(SizedBox(height: gap));
        if (!items[i].compact) {
          children.add(items[i].child);
          i++;
          continue;
        }
        final run = <Widget>[];
        while (i < items.length && items[i].compact) {
          run.add(items[i].child);
          i++;
        }
        // 只有一張數字卡時不拉滿版，至少分兩格，避免小趨勢線被拉得太長。
        final perRow = columns.clamp(1, run.length < 2 ? 2 : run.length);
        for (var r = 0; r < run.length; r += perRow) {
          if (r > 0) children.add(SizedBox(height: gap));
          children
              .add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var j = r; j < r + perRow; j++) ...[
              if (j > r) SizedBox(width: gap),
              Expanded(
                  child: j < run.length ? run[j] : const SizedBox.shrink()),
            ]
          ]));
        }
      }
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    });
  }
}

class AiReportLayoutItem {
  const AiReportLayoutItem(this.child, {this.compact = false});
  final Widget child;

  /// 摘要數字卡：與相鄰的數字卡排在同一列。
  final bool compact;
}

/// 一個由 AI 指定、由後台計算的區塊。
class AiReportBlockView extends StatefulWidget {
  const AiReportBlockView({super.key, required this.block});
  final AiReportBlock block;
  @override
  State<AiReportBlockView> createState() => _AiReportBlockViewState();
}

class _AiReportBlockViewState extends State<AiReportBlockView> {
  Future<StudentOverview>? _data;
  OverviewReportSource? _source;

  bool get _needsData =>
      widget.block.type != AiReportBlockType.note &&
      widget.block.type != AiReportBlockType.openReport;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = AiReportScope.of(context).source;
    if (!identical(source, _source)) {
      _source = source;
      _load();
    }
  }

  @override
  void didUpdateWidget(AiReportBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.block.signature != widget.block.signature) _load();
  }

  void _load() {
    final query = widget.block.query;
    _data = _needsData && query != null
        ? _source!.overview(query,
            compare: widget.block.type == AiReportBlockType.metric)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final scope = AiReportScope.of(context);
    switch (block.type) {
      case AiReportBlockType.note:
        return _Note(text: block.text ?? '');
      case AiReportBlockType.openReport:
        final query = block.query!;
        return Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
              key: const ValueKey('ai-report-open'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: scope.onOpenReport == null
                  ? null
                  : () => scope.onOpenReport!(query),
              icon: const Icon(Icons.open_in_new),
              label: Text('開啟完整報表：${query.kind.title}')),
        );
      default:
        return FutureBuilder<StudentOverview>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _frame(
                    context,
                    OverviewNotice(
                        message: '這個區塊讀取失敗，請檢查連線後重試。',
                        icon: Icons.cloud_off_outlined,
                        compact: true,
                        actionLabel: '重新載入',
                        onAction: () => setState(_load)));
              }
              final overview = snapshot.data;
              if (overview == null) {
                return _frame(
                    context,
                    const OverviewNotice(
                        message: '正在計算…',
                        icon: Icons.hourglass_empty,
                        busy: true,
                        compact: true));
              }
              return _content(context, overview, scope);
            });
    }
  }

  /// 讀取中或失敗時沿用區塊外框，版面不跳動。
  Widget _frame(BuildContext context, Widget child) =>
      widget.block.type == AiReportBlockType.metric
          ? Container(
              decoration: SystemTheme.of(context).cardDecoration, child: child)
          : SystemSectionCard(
              title: _title(widget.block),
              icon: _icon(widget.block),
              child: child);

  Widget _content(
      BuildContext context, StudentOverview overview, AiReportScope scope) {
    final block = widget.block;
    final query = block.query!;
    final caption =
        _Caption(labels: query.labels(scope.sites).skip(1).toList());
    switch (block.type) {
      case AiReportBlockType.metric:
        final tiles = overviewMetricTiles(overview, today: scope.source.today);
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              tiles[block.metric!.index],
              const SizedBox(height: 6),
              caption,
            ]);
      case AiReportBlockType.trend:
        return SystemSectionCard(
            title: _title(block),
            icon: _icon(block),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        caption,
                        const OverviewLegend(items: attendanceLegend),
                      ]),
                  const SizedBox(height: 12),
                  OverviewTrendChart(
                      points: overview.trend, today: scope.source.today),
                ]));
      case AiReportBlockType.leaveShare:
        final t = overview.total;
        return SystemSectionCard(
            title: _title(block),
            icon: _icon(block),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  caption,
                  const SizedBox(height: 12),
                  t.leaveTotal == 0
                      ? const OverviewNotice(
                          message: '這段期間沒有請假紀錄。',
                          icon: Icons.event_available_outlined,
                          compact: true)
                      : OverviewDonutChart(centerLabel: '請假人次', segments: [
                          for (final c in LeaveCategory.values)
                            OverviewDonutSegment(
                                c.label, t.leaveOf(c), c.toneKey)
                        ]),
                ]));
      case AiReportBlockType.siteComparison:
        return SystemSectionCard(
            title: _title(block),
            icon: _icon(block),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  caption,
                  const SizedBox(height: 8),
                  for (final row in overview.siteRows)
                    OverviewSiteRateRow(
                        row: row, selected: row.site.id == query.siteId),
                ]));
      case AiReportBlockType.table:
        final kind = OverviewReportKind.values.byName(query.kind.name);
        final data = OverviewReportData.of(
            kind,
            overview,
            StudentOverviewState(
                period: query.period,
                today: scope.source.today,
                siteId: query.siteId,
                category: query.category));
        final rows = block.limit == null
            ? data.rows
            : data.rows.take(block.limit!).toList();
        return SystemSectionCard(
            title: data.title,
            icon: kind.icon,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Caption(labels: [
                    ...query.labels(scope.sites).skip(1),
                    data.countLabel,
                    if (rows.length < data.rows.length) '顯示前 ${rows.length} 筆',
                  ]),
                  const SizedBox(height: 8),
                  rows.isEmpty
                      ? const OverviewNotice(
                          message: '這段期間沒有符合的資料。',
                          icon: Icons.filter_alt_off_outlined,
                          compact: true)
                      : OverviewReportTable(columns: data.columns, rows: rows),
                ]));
      case AiReportBlockType.note:
      case AiReportBlockType.openReport:
        return const SizedBox.shrink();
    }
  }

  static String _title(AiReportBlock block) => switch (block.type) {
        AiReportBlockType.trend => '出席趨勢',
        AiReportBlockType.leaveShare => '請假類別比例',
        AiReportBlockType.siteComparison => '各據點出席率',
        AiReportBlockType.table => block.query?.kind.title ?? '明細',
        _ => '',
      };

  static IconData _icon(AiReportBlock block) => switch (block.type) {
        AiReportBlockType.trend => Icons.insights_outlined,
        AiReportBlockType.leaveShare => Icons.donut_large_outlined,
        AiReportBlockType.siteComparison => Icons.place_outlined,
        _ => Icons.table_rows_outlined,
      };
}

/// 區塊的計算條件（期間、地區、學校、年級、分類），讓使用者核對 AI 的理解。
class _Caption extends StatelessWidget {
  const _Caption({required this.labels});
  final List<String> labels;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Text(labels.join(' · '),
        style: TextStyle(
            fontSize: ds.metric('labelSize'),
            color: ds.color('secondaryText')));
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return Container(
      padding: EdgeInsets.all(gap),
      decoration: BoxDecoration(
          color: ds.surfaceTone(50),
          borderRadius: ds.cardRadius,
          border: Border.fromBorderSide(ds.cardBorder)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.auto_awesome, size: 20, color: ds.brandTone(700)),
        SizedBox(width: gap * .75),
        Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: ds.metric('bodySize'),
                    color: ds.color('primaryText'),
                    height: 1.5))),
      ]),
    );
  }
}
