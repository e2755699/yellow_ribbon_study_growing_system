import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_pill_segment.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/model/roster/student_overview.dart';

/// 期間選擇：粒度膠囊（日／週／月／年）＋前後期切換。
///
/// 未來期間不能前往（[canNext] 為 false 時「下一期」停用）。
class OverviewPeriodSelector extends StatelessWidget {
  const OverviewPeriodSelector(
      {super.key,
      required this.period,
      required this.granularities,
      required this.onGranularity,
      required this.onPrevious,
      required this.onNext,
      required this.canNext});
  final OverviewPeriod period;
  final List<OverviewGranularity> granularities;
  final ValueChanged<OverviewGranularity>? onGranularity;
  final VoidCallback? onPrevious, onNext;
  final bool canNext;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceSmall');
    final navigator = DecoratedBox(
      decoration: ShapeDecoration(
          color: ds.color('secondaryBackground'),
          shape: StadiumBorder(
              side:
                  BorderSide(color: ds.color('border').withValues(alpha: .7)))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            key: const ValueKey('overview-previous-period'),
            tooltip: '上一期',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left)),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 132),
          child: Text(period.label,
              key: const ValueKey('overview-period-label'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: ds.metric('bodySize'),
                  fontWeight: FontWeight.w700,
                  color: ds.color('primaryText'))),
        ),
        IconButton(
            key: const ValueKey('overview-next-period'),
            tooltip: canNext ? '下一期' : '已是最新期間',
            onPressed: canNext ? onNext : null,
            icon: const Icon(Icons.chevron_right)),
      ]),
    );
    return Wrap(
        spacing: gap,
        runSpacing: gap,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SystemPillSegment<OverviewGranularity>(options: [
            for (final g in granularities)
              SystemPillOption(value: g, label: g.label)
          ], selected: period.granularity, onChanged: onGranularity),
          navigator,
        ]);
  }
}

enum AdminSection {
  overview('學生概況', Icons.space_dashboard_outlined),
  monthlyReport('月出席報表', Icons.table_chart_outlined);

  const AdminSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// 後台共同導覽列：品牌、功能切換、示範標示、明暗切換與登出。
class AdminNavigationBar extends StatelessWidget {
  const AdminNavigationBar(
      {super.key,
      required this.selected,
      required this.onSelect,
      this.demo = false,
      this.onTheme,
      this.onExit});
  final AdminSection selected;
  final ValueChanged<AdminSection>? onSelect;
  final bool demo;
  final VoidCallback? onTheme, onExit;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: gap,
          runSpacing: gap / 2,
          children: [
            Wrap(
                spacing: gap,
                runSpacing: gap / 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.spa_outlined, color: ds.brandTone(700)),
                    SizedBox(width: ds.metric('spaceSmall')),
                    Text('黃絲帶 · 管理後台',
                        style: TextStyle(
                            fontSize: ds.metric('titleSize'),
                            fontWeight: FontWeight.w700,
                            color: ds.color('primaryText'))),
                  ]),
                  SystemPillSegment<AdminSection>(options: [
                    for (final s in AdminSection.values)
                      SystemPillOption(value: s, label: s.label, icon: s.icon)
                  ], selected: selected, onChanged: onSelect, dense: true),
                ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (demo)
                Container(
                    margin: EdgeInsets.only(right: gap / 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: ShapeDecoration(
                        color: ds.statusSurface('info'),
                        shape: const StadiumBorder()),
                    child: Text('示範資料',
                        style: TextStyle(
                            color: ds.color('primaryText'),
                            fontWeight: FontWeight.w600,
                            fontSize: ds.metric('labelSize')))),
              if (onTheme != null)
                IconButton(
                    tooltip: '切換明暗模式',
                    onPressed: onTheme,
                    icon: const Icon(Icons.brightness_6_outlined)),
              if (onExit != null)
                TextButton.icon(
                    onPressed: onExit,
                    icon: Icon(demo ? Icons.login : Icons.logout, size: 18),
                    label: Text(demo ? '登入正式資料' : '登出')),
            ]),
          ]),
    );
  }
}
