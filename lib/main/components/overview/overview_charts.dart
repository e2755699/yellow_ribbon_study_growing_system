import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/model/roster/student_overview.dart';

/// 圖表圖例：色塊＋文字，文字一律用文字 token，顏色只標示身分。
class OverviewLegendItem {
  const OverviewLegendItem(this.label, this.toneKey);
  final String label, toneKey;
}

class OverviewLegend extends StatelessWidget {
  const OverviewLegend({super.key, required this.items});
  final List<OverviewLegendItem> items;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return Wrap(spacing: ds.metric('spaceMedium'), runSpacing: 4, children: [
      for (final item in items)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: ds.color(item.toneKey),
                  borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(item.label,
              style: TextStyle(
                  fontSize: ds.metric('labelSize'),
                  color: ds.color('secondaryText'))),
        ])
    ]);
  }
}

const attendanceLegend = [
  OverviewLegendItem('實到', 'success'),
  OverviewLegendItem('請假', 'info'),
  OverviewLegendItem('無故缺勤', 'error'),
];

/// 每日（年度為每月）實到／請假／無故缺勤堆疊長條圖。
///
/// 每根長條有提示說明；未來日期與沒有紀錄的日子不畫長條、不補缺席。
class OverviewTrendChart extends StatelessWidget {
  const OverviewTrendChart(
      {super.key,
      required this.points,
      required this.today,
      this.height = 168});
  final List<OverviewTrendPoint> points;
  final DateTime today;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final maxTotal =
        points.fold<int>(0, (m, p) => math.max(m, p.tally.total)).toDouble();
    final scaleMax = maxTotal == 0 ? 1.0 : _niceCeil(maxTotal);
    final grid = ds.color('border').withValues(alpha: .28);
    final labelStyle =
        TextStyle(fontSize: 12, color: ds.color('secondaryText'), height: 1);
    final every = points.length > 16 ? 5 : 1;
    return Semantics(
      label: '出席趨勢長條圖，共 ${points.length} 組',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
                width: 32,
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${scaleMax.round()}', style: labelStyle),
                      Text('${(scaleMax / 2).round()}', style: labelStyle),
                      Text('0', style: labelStyle),
                    ])),
            const SizedBox(width: 8),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                      for (var i = 0; i < 3; i++)
                        Container(height: 1, color: grid)
                    ])),
                Positioned.fill(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final point in points)
                          Expanded(
                              child: _Bar(
                                  point: point,
                                  scaleMax: scaleMax,
                                  future: point.bucket.start.isAfter(today))),
                      ]),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          const SizedBox(width: 40),
          for (var i = 0; i < points.length; i++)
            Expanded(
                child: Text(
                    i % every == 0 || i == points.length - 1
                        ? points[i].bucket.label
                        : '',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    softWrap: false,
                    style: labelStyle)),
        ]),
      ]),
    );
  }

  static double _niceCeil(double value) {
    final magnitude =
        math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
    for (final step in [1, 2, 2.5, 5, 10]) {
      final candidate = step * magnitude;
      if (candidate >= value) return candidate;
    }
    return 10 * magnitude;
  }
}

class _Bar extends StatelessWidget {
  const _Bar(
      {required this.point, required this.scaleMax, required this.future});
  final OverviewTrendPoint point;
  final double scaleMax;
  final bool future;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final t = point.tally;
    final segments = [
      (t.present, 'success'),
      (t.leaveTotal, 'info'),
      (t.absent, 'error'),
    ].where((s) => s.$1 > 0).toList();
    final message = future
        ? '${point.bucket.label}：尚未到'
        : t.total == 0
            ? '${point.bucket.label}：沒有點名紀錄'
            : '${point.bucket.label}　實到 ${t.present}・請假 ${t.leaveTotal}・無故缺勤 ${t.absent}（出席率 ${formatRate(t.rate)}）';
    return Tooltip(
      message: message,
      child: LayoutBuilder(builder: (context, box) {
        final width = math.min(28.0, math.max(3.0, box.maxWidth * .62));
        final full = box.maxHeight;
        return Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: width,
            height: t.total == 0 ? full : full * t.total / scaleMax,
            child: t.total == 0
                ? Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                        height: 2,
                        color: ds
                            .color('border')
                            .withValues(alpha: future ? .2 : .5)))
                : Column(children: [
                    for (var i = segments.length - 1; i >= 0; i--) ...[
                      Expanded(
                          flex: segments[i].$1,
                          child: Container(
                              decoration: BoxDecoration(
                                  color: ds.color(segments[i].$2),
                                  borderRadius: i == segments.length - 1
                                      ? const BorderRadius.vertical(
                                          top: Radius.circular(4))
                                      : null))),
                      if (i > 0)
                        Container(
                            height: 2, color: ds.color('secondaryBackground')),
                    ]
                  ]),
          ),
        );
      }),
    );
  }
}

/// 環圈圖區段。
class OverviewDonutSegment {
  const OverviewDonutSegment(this.label, this.value, this.toneKey);
  final String label, toneKey;
  final int value;
}

/// 比例環圈圖＋圖例（類別、人次、百分比）。圓心顯示合計。
class OverviewDonutChart extends StatelessWidget {
  const OverviewDonutChart(
      {super.key,
      required this.segments,
      required this.centerLabel,
      this.size = 168});
  final List<OverviewDonutSegment> segments;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final total = segments.fold<int>(0, (s, e) => s + e.value);
    final donut = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _DonutPainter(
            values: [for (final s in segments) s.value.toDouble()],
            colors: [for (final s in segments) ds.color(s.toneKey)],
            track: ds.surfaceTone(100),
            gap: ds.color('secondaryBackground')),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$total',
                style: TextStyle(
                    fontSize: ds.metric('headingSize'),
                    fontWeight: FontWeight.w700,
                    color: ds.color('primaryText'),
                    height: 1.1)),
            Text(centerLabel,
                style: TextStyle(
                    fontSize: ds.metric('labelSize'),
                    color: ds.color('secondaryText'))),
          ]),
        ),
      ),
    );
    final legend = Column(mainAxisSize: MainAxisSize.min, children: [
      for (final s in segments)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: ds.color(s.toneKey),
                    borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 10),
            Expanded(
                child: Text(s.label,
                    style: TextStyle(
                        fontSize: ds.metric('bodySize'),
                        color: ds.color('primaryText')))),
            Text('${s.value}',
                style: TextStyle(
                    fontSize: ds.metric('bodySize'),
                    fontWeight: FontWeight.w700,
                    color: ds.color('primaryText'))),
            SizedBox(
                width: 56,
                child: Text(
                    total == 0 ? '—' : '${(s.value * 100 / total).round()}%',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: ds.metric('labelSize'),
                        color: ds.color('secondaryText')))),
          ]),
        )
    ]);
    return Semantics(
      label: '$centerLabel比例：${[
        for (final s in segments) '${s.label} ${s.value}'
      ].join('、')}',
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < size + 220) {
          return Column(children: [
            donut,
            SizedBox(height: ds.metric('spaceMedium')),
            legend
          ]);
        }
        return Row(children: [
          donut,
          SizedBox(width: ds.metric('spaceLarge')),
          Expanded(child: legend),
        ]);
      }),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(
      {required this.values,
      required this.colors,
      required this.track,
      required this.gap});
  final List<double> values;
  final List<Color> colors;
  final Color track, gap;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 22.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final total = values.fold<double>(0, (a, b) => a + b);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (total == 0) return;
    var angle = -math.pi / 2;
    final nonZero = values.where((v) => v > 0).length;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = values[i] / total * math.pi * 2;
      canvas.drawArc(rect, angle, sweep, false, base..color = colors[i]);
      if (nonZero > 1) {
        // 2px 表面色間隙，相鄰區段不靠顏色差異也分得開。
        final edge = Offset(size.width / 2 + math.cos(angle) * rect.width / 2,
            size.height / 2 + math.sin(angle) * rect.height / 2);
        final dir = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(
            edge - dir * (stroke / 2 + 1),
            edge + dir * (stroke / 2 + 1),
            Paint()
              ..color = gap
              ..strokeWidth = 3);
      }
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.values.join(',') != values.join(',') ||
      old.colors.join(',') != colors.join(',') ||
      old.track != track ||
      old.gap != gap;
}

/// 數字卡裡的小趨勢線；null 表示該日沒有資料，線段會斷開。
class OverviewSparkline extends StatelessWidget {
  const OverviewSparkline(
      {super.key,
      required this.values,
      required this.toneKey,
      this.height = 36});
  final List<double?> values;
  final String toneKey;
  final double height;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    return ExcludeSemantics(
      child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
              painter: _SparkPainter(values, ds.color(toneKey),
                  ds.color(toneKey).withValues(alpha: .12)))),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.line, this.fill);
  final List<double?> values;
  final Color line, fill;
  @override
  void paint(Canvas canvas, Size size) {
    final present = values.whereType<double>().toList();
    if (present.isEmpty) return;
    var lo = present.reduce(math.min), hi = present.reduce(math.max);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    final dx = values.length <= 1 ? 0.0 : size.width / (values.length - 1);
    Offset at(int i) => Offset(values.length <= 1 ? size.width / 2 : i * dx,
        size.height - 3 - (values[i]! - lo) / (hi - lo) * (size.height - 6));
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path? path;
    Offset? last;
    for (var i = 0; i < values.length; i++) {
      if (values[i] == null) {
        if (path != null) canvas.drawPath(path, stroke);
        path = null;
        continue;
      }
      final p = at(i);
      if (path == null) {
        path = Path()..moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
      last = p;
    }
    if (path != null) canvas.drawPath(path, stroke);
    if (last != null) {
      canvas.drawCircle(last, 7, Paint()..color = fill);
      canvas.drawCircle(last, 4, Paint()..color = line);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.values.join(',') != values.join(',') ||
      old.line != line ||
      old.fill != fill;
}
