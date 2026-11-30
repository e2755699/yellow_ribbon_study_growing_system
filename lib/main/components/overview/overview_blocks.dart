import 'package:flutter/material.dart';
import '../../../design_system/presentation/system_theme.dart';
import 'overview_charts.dart';

enum OverviewDeltaTone { better, worse, neutral }

/// 摘要數字卡：名稱、數值、與上一期比較、每日小趨勢線。
///
/// 比較結果同時用箭頭、文字與語意底色表達，不只靠顏色。
class OverviewMetricTile extends StatelessWidget {
  const OverviewMetricTile(
      {super.key,
      required this.label,
      required this.value,
      required this.icon,
      this.toneKey = 'primary',
      this.delta,
      this.deltaTone = OverviewDeltaTone.neutral,
      this.deltaUp,
      this.caption,
      this.series = const []});
  final String label, value, toneKey;
  final IconData icon;

  /// 例：「較上週 +3 百分點」；null 表示沒有可比較的上一期。
  final String? delta;
  final OverviewDeltaTone deltaTone;

  /// 數值方向（上升／下降／持平 null），決定箭頭。
  final bool? deltaUp;

  /// 數值下方的補充，例：「412／486 筆」。
  final String? caption;
  final List<double?> series;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final deltaKey = switch (deltaTone) {
      OverviewDeltaTone.better => 'success',
      OverviewDeltaTone.worse => 'error',
      OverviewDeltaTone.neutral => 'info',
    };
    return Semantics(
      container: true,
      label: [
        label,
        value,
        if (caption != null) caption!,
        if (delta != null) delta!
      ].join('，'),
      child: ExcludeSemantics(
        child: Container(
          decoration: ds.cardDecoration,
          padding: EdgeInsets.fromLTRB(gap, gap, gap, gap * .75),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: ds.surfaceTone(100), shape: BoxShape.circle),
                  child: Icon(icon, size: 20, color: ds.brandTone(700))),
              SizedBox(width: gap * .75),
              Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: ds.metric('bodySize'),
                          fontWeight: FontWeight.w600,
                          color: ds.color('secondaryText')))),
            ]),
            SizedBox(height: gap * .75),
            Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                children: [
                  Text(value,
                      style: TextStyle(
                          fontSize: ds.metric('headingSize'),
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                          color: ds.color('primaryText'))),
                  if (caption != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(caption!,
                          style: TextStyle(
                              fontSize: ds.metric('labelSize'),
                              color: ds.color('secondaryText'))),
                    ),
                ]),
            SizedBox(height: gap * .5),
            if (delta != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: ShapeDecoration(
                    color: ds.statusSurface(deltaKey),
                    shape: const StadiumBorder()),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      deltaUp == null
                          ? Icons.trending_flat
                          : deltaUp!
                              ? Icons.trending_up
                              : Icons.trending_down,
                      size: 16,
                      color: ds.color(deltaKey)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(delta!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: ds.metric('labelSize'),
                            fontWeight: FontWeight.w600,
                            color: ds.color('primaryText'))),
                  ),
                ]),
              )
            else
              Text('沒有上一期資料可比較',
                  style: TextStyle(
                      fontSize: ds.metric('labelSize'),
                      color: ds.color('secondaryText'))),
            SizedBox(height: gap * .5),
            OverviewSparkline(values: series, toneKey: toneKey),
          ]),
        ),
      ),
    );
  }
}

/// 載入、空資料、錯誤的區塊：88px 圓形暖底圖示＋說明＋（重試／清除）外框按鈕。
class OverviewNotice extends StatelessWidget {
  const OverviewNotice(
      {super.key,
      required this.message,
      required this.icon,
      this.busy = false,
      this.actionLabel,
      this.onAction,
      this.compact = false});
  final String message;
  final IconData icon;
  final bool busy, compact;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final size = compact ? 64.0 : 88.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? gap / 2 : gap * 1.5),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(
            dimension: size,
            child: busy
                ? const Center(child: CircularProgressIndicator())
                : DecoratedBox(
                    decoration: BoxDecoration(
                        color: ds.surfaceTone(100), shape: BoxShape.circle),
                    child:
                        Icon(icon, size: size * .4, color: ds.brandTone(700))),
          ),
          SizedBox(height: gap),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: ds.metric('bodySize'),
                  color: ds.color('primaryText'))),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: gap),
            OutlinedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.refresh),
                label: Text(actionLabel!)),
          ],
        ]),
      ),
    );
  }
}

class OverviewColumn {
  const OverviewColumn(this.label,
      {this.width = 96, this.numeric = false, this.flex = 1});
  final String label;
  final double width;
  final bool numeric;
  final int flex;
}

/// 明細報表表格。寬度足夠時欄位依比例延展，不足時固定欄寬並可水平捲動。
class OverviewReportTable extends StatelessWidget {
  const OverviewReportTable(
      {super.key, required this.columns, required this.rows});
  final List<OverviewColumn> columns;
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final minWidth = columns.fold<double>(0, (s, c) => s + c.width);
    final divider = ds.color('border').withValues(alpha: .3);
    Widget line(List<Widget> cells,
            {bool header = false, bool shaded = false}) =>
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
              color: header
                  ? ds.surfaceTone(50)
                  : shaded
                      ? ds.surfaceTone(50).withValues(alpha: .4)
                      : null,
              border: Border(bottom: BorderSide(color: divider))),
          child: Row(children: [
            for (var i = 0; i < columns.length; i++)
              Expanded(
                flex: (columns[i].width * columns[i].flex).round(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Align(
                      alignment: columns[i].numeric
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: cells[i]),
                ),
              ),
          ]),
        );
    final headerStyle = TextStyle(
        fontSize: ds.metric('labelSize'),
        fontWeight: FontWeight.w700,
        color: ds.color('secondaryText'));
    final table =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line([for (final c in columns) Text(c.label, style: headerStyle)],
          header: true),
      for (var i = 0; i < rows.length; i++) line(rows[i], shaded: i.isOdd),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= minWidth) return table;
      return Scrollbar(
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: minWidth, child: table)),
      );
    });
  }
}

/// 表格內的文字儲存格。
class OverviewCellText extends StatelessWidget {
  const OverviewCellText(this.text,
      {super.key, this.subtitle, this.bold = false});
  final String text;
  final String? subtitle;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text,
              style: TextStyle(
                  fontSize: ds.metric('bodySize'),
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: ds.color('primaryText'))),
          if (subtitle != null)
            Text(subtitle!,
                style: TextStyle(
                    fontSize: ds.metric('labelSize'),
                    color: ds.color('secondaryText'))),
        ]);
  }
}

/// 狀態膠囊：語意柔和底＋主要文字色，文字本身說明狀態。
class OverviewStatusChip extends StatelessWidget {
  const OverviewStatusChip(this.label, {super.key, this.toneKey = 'info'});
  final String label, toneKey;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
          color: ds.statusSurface(toneKey), shape: const StadiumBorder()),
      child: Text(label,
          style: TextStyle(
              fontSize: ds.metric('labelSize'),
              fontWeight: FontWeight.w700,
              color: ds.color('primaryText'))),
    );
  }
}
