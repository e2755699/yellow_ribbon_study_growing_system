import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_page_header.dart';
import '../../../design_system/presentation/components/system_section_card.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import '../../../domain/model/roster/student_overview.dart';
import 'overview_blocks.dart';
import 'overview_charts.dart';
import 'overview_controls.dart';
import 'student_overview_report_view.dart';

/// 後台首頁：學生概況 dashboard（WEB-A2）。
///
/// 上方摘要數字 → 中間四張圖表卡 → 每張卡「查看報表」進入明細。
/// 只接收 state 與 callback；資料讀取、定時更新在 [StudentOverviewCubit]。
class StudentOverviewView extends StatelessWidget {
  const StudentOverviewView(
      {super.key,
      required this.state,
      required this.onGranularity,
      required this.onPrevious,
      required this.onNext,
      required this.onSite,
      required this.onRefresh,
      required this.onOpenReport,
      this.navigation,
      this.ask});
  final StudentOverviewState state;
  final ValueChanged<OverviewGranularity> onGranularity;
  final VoidCallback onPrevious, onNext, onRefresh;
  final ValueChanged<String?> onSite;
  final ValueChanged<OverviewReportKind> onOpenReport;

  /// 後台共同導覽列（[AdminNavigationBar]）。
  final Widget? navigation;

  /// 「用一句話找報表」輸入列（`OverviewAskBar`，WEB-A3），放在摘要數字上方。
  final Widget? ask;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final overview = state.overview;
    final Widget body;
    if (overview == null) {
      body = Container(
          decoration: ds.cardDecoration,
          child: state.loading
              ? const OverviewNotice(
                  message: '正在讀取學生概況…', icon: Icons.hourglass_empty, busy: true)
              : OverviewNotice(
                  message: state.error ?? '目前沒有資料。',
                  icon: Icons.cloud_off_outlined,
                  actionLabel: state.sites.isEmpty ? null : '重新載入',
                  onAction: onRefresh));
    } else {
      body = _DashboardBody(
          state: state,
          overview: overview,
          onSite: onSite,
          onOpenReport: onOpenReport);
    }
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(bottom: gap * 2),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (navigation != null) navigation!,
          SystemPageHeader(
              title: '學生概況',
              subtitle: '出席、請假與需要關注的學生，一頁看完。',
              action: OverviewPeriodSelector(
                  period: state.period,
                  granularities: const [
                    OverviewGranularity.week,
                    OverviewGranularity.month
                  ],
                  onGranularity: onGranularity,
                  onPrevious: onPrevious,
                  onNext: onNext,
                  canNext: state.canGoNext),
              filters: [
                OverviewSiteField(state: state, onSite: onSite),
                const SizedBox.shrink(),
              ],
              filterFlex: const [
                2,
                3
              ]),
          SystemPageInfoBar(
              label: _scopeLine(state),
              trailing:
                  OverviewUpdateStatus(state: state, onRefresh: onRefresh)),
          if (ask != null)
            Padding(padding: EdgeInsets.only(bottom: gap), child: ask),
          body,
        ]),
      ),
    );
  }

  static String _scopeLine(StudentOverviewState state) {
    final o = state.overview;
    return [
      state.scopeLabel,
      if (state.siteId == null && state.sites.isNotEmpty)
        '${state.sites.length} 個據點',
      if (o != null) '${o.students.length} 位學生',
      if (o != null) '${o.total.total} 筆點名',
    ].join(' · ');
  }
}

/// 地區（據點）篩選；null 為全部授權據點。
class OverviewSiteField extends StatelessWidget {
  const OverviewSiteField(
      {super.key, required this.state, required this.onSite});
  final StudentOverviewState state;
  final ValueChanged<String?> onSite;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
      key: ValueKey('overview-site-${state.siteId}-${state.sites.length}'),
      initialValue: state.siteId,
      isExpanded: true,
      decoration: const InputDecoration(
          labelText: '地區（據點）', prefixIcon: Icon(Icons.location_on_outlined)),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('全部據點')),
        for (final site in state.sites)
          DropdownMenuItem<String?>(
              value: site.id,
              child: Text(site.name, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: state.sites.isEmpty ? null : onSite);
}

/// 資訊列右側：最後更新時間、自動更新說明、立即更新。
class OverviewUpdateStatus extends StatelessWidget {
  const OverviewUpdateStatus(
      {super.key, required this.state, required this.onRefresh});
  final StudentOverviewState state;
  final VoidCallback onRefresh;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final style = TextStyle(
        fontSize: ds.metric('labelSize'), color: ds.color('secondaryText'));
    final updated = state.updatedAt;
    String hm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          if (state.error != null && state.overview != null) ...[
            Icon(Icons.error_outline, size: 18, color: ds.color('error')),
            Text('更新失敗，顯示 ${updated == null ? '先前' : hm(updated)} 的資料',
                style: style.copyWith(color: ds.color('primaryText'))),
          ] else if (updated != null)
            Text('最後更新 ${hm(updated)}・每 15 分鐘自動更新', style: style),
          if (state.refreshing)
            const SizedBox.square(
                dimension: 44,
                child: Padding(
                    padding: EdgeInsets.all(13),
                    child: CircularProgressIndicator(strokeWidth: 2)))
          else
            TextButton.icon(
                key: const ValueKey('overview-refresh'),
                onPressed: state.sites.isEmpty ? null : onRefresh,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('立即更新')),
        ]);
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody(
      {required this.state,
      required this.overview,
      required this.onSite,
      required this.onOpenReport});
  final StudentOverviewState state;
  final StudentOverview overview;
  final ValueChanged<String?> onSite;
  final ValueChanged<OverviewReportKind> onOpenReport;

  @override
  Widget build(BuildContext context) {
    final gap = SystemTheme.of(context).metric('spaceMedium');
    final tiles = overviewMetricTiles(overview, today: state.today);
    final attendance = _AttendanceCard(
        state: state,
        overview: overview,
        onSite: onSite,
        onOpen: () => onOpenReport(OverviewReportKind.attendance));
    final leave = _LeaveCard(
        overview: overview,
        onOpen: () => onOpenReport(OverviewReportKind.leave));
    final attention = _AttentionCard(
        overview: overview,
        onOpen: () => onOpenReport(OverviewReportKind.attention));
    final alerts = _AlertCard(
        overview: overview,
        onOpen: () => onOpenReport(OverviewReportKind.alerts));
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final columns = w >= 960
          ? 4
          : w >= 440
              ? 2
              : 1;
      Widget pair(Widget a, Widget b, {int fa = 1, int fb = 1}) =>
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: fa, child: a),
            SizedBox(width: gap),
            Expanded(flex: fb, child: b),
          ]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < tiles.length; i += columns) ...[
          if (i > 0) SizedBox(height: gap),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var j = i; j < i + columns; j++) ...[
              if (j > i) SizedBox(width: gap),
              Expanded(
                  child: j < tiles.length ? tiles[j] : const SizedBox.shrink()),
            ]
          ]),
        ],
        SizedBox(height: gap),
        if (w >= 960)
          pair(attendance, leave, fa: 3, fb: 2)
        else ...[
          attendance,
          SizedBox(height: gap),
          leave,
        ],
        SizedBox(height: gap),
        if (w >= 760)
          pair(attention, alerts)
        else ...[
          attention,
          SizedBox(height: gap),
          alerts,
        ],
      ]);
    });
  }
}

/// 摘要數字卡：出席率、實到人次、請假人次、無故缺勤，含與上一期同期比較。
///
/// 首頁與 AI 報表（WEB-A4）共用；[today] 之後的日子不畫進小趨勢線。
List<OverviewMetricTile> overviewMetricTiles(StudentOverview o,
    {required DateTime today}) {
  final previous = o.previous;
  final compareLabel = '較${o.period.granularity.previousLabel}同期';
  String? countDelta(int now, int? before) {
    if (before == null) return null;
    final diff = now - before;
    return diff == 0
        ? '$compareLabel 持平'
        : '$compareLabel ${diff > 0 ? '+' : ''}$diff';
  }

  bool? up(num now, num? before) =>
      before == null || now == before ? null : now > before;
  OverviewDeltaTone tone(num now, num? before, {required bool higherIsBetter}) {
    if (before == null || now == before) return OverviewDeltaTone.neutral;
    return (now > before) == higherIsBetter
        ? OverviewDeltaTone.better
        : OverviewDeltaTone.worse;
  }

  // 只連有點名紀錄的日子（週末、未來不畫），趨勢線才不會被切成好幾段。
  List<double?> series(double? Function(AttendanceTally t) pick) => [
        for (final p in o.trend)
          if (!p.bucket.start.isAfter(today) && p.tally.total > 0) pick(p.tally)
      ];

  final rate = o.total.rate, prevRate = previous?.rate;
  final ratePoints = rate == null || prevRate == null
      ? null
      : ((rate - prevRate) * 100).round();
  return [
    OverviewMetricTile(
        key: const ValueKey('metric-rate'),
        label: '出席率',
        icon: Icons.how_to_reg_outlined,
        toneKey: 'success',
        value: formatRate(rate),
        caption: '實到 ${o.total.present}／${o.total.total} 筆',
        delta: ratePoints == null
            ? null
            : ratePoints == 0
                ? '$compareLabel 持平'
                : '$compareLabel ${ratePoints > 0 ? '+' : ''}$ratePoints 百分點',
        deltaUp: ratePoints == null || ratePoints == 0 ? null : ratePoints > 0,
        deltaTone: ratePoints == null
            ? OverviewDeltaTone.neutral
            : tone(ratePoints, 0, higherIsBetter: true),
        series: series((t) => t.rate)),
    OverviewMetricTile(
        key: const ValueKey('metric-present'),
        label: '實到人次',
        icon: Icons.groups_outlined,
        toneKey: 'success',
        value: '${o.total.present}',
        caption: '含遲到 ${o.total.late}・早退 ${o.total.earlyLeave}',
        delta: countDelta(o.total.present, previous?.present),
        deltaUp: up(o.total.present, previous?.present),
        deltaTone:
            tone(o.total.present, previous?.present, higherIsBetter: true),
        series: series((t) => t.present.toDouble())),
    OverviewMetricTile(
        key: const ValueKey('metric-leave'),
        label: '請假人次',
        icon: Icons.event_busy_outlined,
        toneKey: 'info',
        value: '${o.total.leaveTotal}',
        caption:
            '事假 ${o.total.leaveOf(LeaveCategory.personal)}・病假 ${o.total.leaveOf(LeaveCategory.sick)}',
        delta: countDelta(o.total.leaveTotal, previous?.leaveTotal),
        deltaUp: up(o.total.leaveTotal, previous?.leaveTotal),
        series: series((t) => t.leaveTotal.toDouble())),
    OverviewMetricTile(
        key: const ValueKey('metric-absent'),
        label: '無故缺勤',
        icon: Icons.person_off_outlined,
        toneKey: 'error',
        value: '${o.total.absent}',
        caption: '警報 ${o.alerts.length} 位',
        delta: countDelta(o.total.absent, previous?.absent),
        deltaUp: up(o.total.absent, previous?.absent),
        deltaTone:
            tone(o.total.absent, previous?.absent, higherIsBetter: false),
        series: series((t) => t.absent.toDouble())),
  ];
}

class _ReportButton extends StatelessWidget {
  const _ReportButton({required this.kind, required this.onPressed});
  final OverviewReportKind kind;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => TextButton(
      key: ValueKey('open-report-${kind.name}'),
      onPressed: onPressed,
      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Text('查看報表'),
        SizedBox(width: 2),
        Icon(Icons.chevron_right, size: 20),
      ]));
}

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard(
      {required this.state,
      required this.overview,
      required this.onSite,
      required this.onOpen});
  final StudentOverviewState state;
  final StudentOverview overview;
  final ValueChanged<String?> onSite;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final label = TextStyle(
        fontSize: ds.metric('bodySize'),
        fontWeight: FontWeight.w700,
        color: ds.color('primaryText'));
    return SystemSectionCard(
        title: '班級出席狀況',
        icon: Icons.insights_outlined,
        action: _ReportButton(
            kind: OverviewReportKind.attendance, onPressed: onOpen),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: gap,
              runSpacing: 6,
              children: [
                Text(
                    overview.period.granularity == OverviewGranularity.year
                        ? '每月出席'
                        : '每日出席',
                    style: label),
                const OverviewLegend(items: attendanceLegend),
              ]),
          SizedBox(height: gap),
          OverviewTrendChart(points: overview.trend, today: state.today),
          SizedBox(height: gap * 1.25),
          Text('各據點出席率', style: label),
          SizedBox(height: gap / 2),
          for (final row in overview.siteRows)
            OverviewSiteRateRow(
                row: row,
                selected: row.site.id == state.siteId,
                onTap: () =>
                    onSite(row.site.id == state.siteId ? null : row.site.id)),
        ]));
  }
}

/// 各據點出席率一列（首頁出席卡與 AI 報表共用）。[onTap] 為 null 時不可點。
class OverviewSiteRateRow extends StatelessWidget {
  const OverviewSiteRateRow(
      {super.key, required this.row, this.selected = false, this.onTap});
  final SiteAttendance row;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final rate = row.tally.rate;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: '${row.site.name} 出席率 ${formatRate(rate)}',
      child: Material(
        color: selected ? ds.surfaceTone(50) : ds.color('secondaryBackground'),
        borderRadius: BorderRadius.circular(ds.metric('radiusSmall')),
        child: InkWell(
          key: ValueKey('overview-site-row-${row.site.id}'),
          borderRadius: BorderRadius.circular(ds.metric('radiusSmall')),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Flexible(
                            child: Text(row.site.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: ds.metric('bodySize'),
                                    fontWeight: FontWeight.w600,
                                    color: ds.color('primaryText'))),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.check_circle,
                                size: 18, color: ds.brandTone(700)),
                          ],
                        ]),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            height: 8,
                            child: Stack(children: [
                              Positioned.fill(
                                  child:
                                      ColoredBox(color: ds.surfaceTone(100))),
                              Positioned.fill(
                                  child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: rate ?? 0,
                                      child: ColoredBox(
                                          color: ds.color('success')))),
                            ]),
                          ),
                        ),
                      ]),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 96,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatRate(rate),
                            style: TextStyle(
                                fontSize: ds.metric('bodySize'),
                                fontWeight: FontWeight.w700,
                                color: ds.color('primaryText'))),
                        Text(
                            row.tally.total == 0
                                ? '沒有紀錄'
                                : '${row.studentCount} 位・${row.tally.total} 筆',
                            style: TextStyle(
                                fontSize: ds.metric('labelSize'),
                                color: ds.color('secondaryText'))),
                      ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.overview, required this.onOpen});
  final StudentOverview overview;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final t = overview.total;
    return SystemSectionCard(
        title: '請假類別比例',
        icon: Icons.donut_large_outlined,
        action:
            _ReportButton(kind: OverviewReportKind.leave, onPressed: onOpen),
        child: t.leaveTotal == 0
            ? const OverviewNotice(
                message: '這段期間沒有請假紀錄。',
                icon: Icons.event_available_outlined,
                compact: true)
            : OverviewDonutChart(centerLabel: '請假人次', segments: [
                for (final c in LeaveCategory.values)
                  OverviewDonutSegment(c.label, t.leaveOf(c), c.toneKey)
              ]));
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge(this.rank);
  final int rank;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration:
            BoxDecoration(color: ds.surfaceTone(100), shape: BoxShape.circle),
        child: Text('$rank',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: ds.metric('bodySize'),
                color: ds.brandTone(700))));
  }
}

class _StudentLine extends StatelessWidget {
  const _StudentLine(
      {required this.leading,
      required this.title,
      required this.subtitle,
      required this.detail,
      this.trailing});
  final Widget leading;
  final String title, subtitle, detail;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: ds.metric('bodySize'),
                          fontWeight: FontWeight.w700,
                          color: ds.color('primaryText'))),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: ds.metric('labelSize'),
                          color: ds.brandTone(700))),
                ]),
            const SizedBox(height: 2),
            Text(detail,
                style: TextStyle(
                    fontSize: ds.metric('labelSize'),
                    color: ds.color('secondaryText'))),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.overview, required this.onOpen});
  final StudentOverview overview;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final top = overview.topAttention;
    return SystemSectionCard(
        title: '需要重點關注學生 前 5 位',
        icon: Icons.flag_outlined,
        action: _ReportButton(
            kind: OverviewReportKind.attention, onPressed: onOpen),
        child: top.isEmpty
            ? const OverviewNotice(
                message: '這段期間沒有需要關注的學生。',
                icon: Icons.sentiment_satisfied_alt_outlined,
                compact: true)
            : Column(children: [
                for (var i = 0; i < top.length; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1,
                        color: ds.color('border').withValues(alpha: .25)),
                  _StudentLine(
                      leading: _RankBadge(i + 1),
                      title: top[i].name,
                      subtitle: '${top[i].siteName}・${top[i].schoolLabel}',
                      detail:
                          '${top[i].attentionReason}・出席率 ${formatRate(top[i].tally.rate)}',
                      trailing: OverviewStatusChip(
                          '關注 ${top[i].attentionScore}',
                          toneKey: 'warning')),
                ]
              ]));
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.overview, required this.onOpen});
  final StudentOverview overview;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final alerts = overview.alerts;
    final shown = alerts.take(5).toList();
    return SystemSectionCard(
        title: alerts.isEmpty ? '缺勤警報' : '缺勤警報（${alerts.length} 位）',
        icon: Icons.notification_important_outlined,
        action:
            _ReportButton(kind: OverviewReportKind.alerts, onPressed: onOpen),
        child: alerts.isEmpty
            ? const OverviewNotice(
                message: '沒有連續無故缺勤 3 次以上的學生。',
                icon: Icons.verified_outlined,
                compact: true)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1,
                        color: ds.color('border').withValues(alpha: .25)),
                  _StudentLine(
                      leading: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                              color: ds.statusSurface('error'),
                              shape: BoxShape.circle),
                          child: Icon(Icons.warning_amber_rounded,
                              size: 18, color: ds.color('error'))),
                      title: shown[i].student.name,
                      subtitle:
                          '${shown[i].student.siteName}・${shown[i].student.schoolLabel}',
                      detail:
                          '連續無故缺勤 ${shown[i].streak} 次・${shown[i].rangeLabel}',
                      trailing: OverviewStatusChip(
                          shown[i].ongoing ? '持續中' : '已回來上課',
                          toneKey: shown[i].ongoing ? 'error' : 'success')),
                ],
                if (alerts.length > shown.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('另有 ${alerts.length - shown.length} 位，請查看報表',
                        style: TextStyle(
                            fontSize: ds.metric('labelSize'),
                            color: ds.color('secondaryText'))),
                  ),
              ]));
  }
}
