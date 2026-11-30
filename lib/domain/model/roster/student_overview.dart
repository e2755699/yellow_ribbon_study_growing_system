import 'roster_models.dart';

/// 後台學生概況（WEB-A2）的期間、統計與排名模型。
///
/// 全部是不可變的計算結果：畫面、明細報表與 Widgetbook 都讀同一份，
/// 不另寫一套統計。計算規則見 `StudentOverviewService.build`。

enum OverviewGranularity {
  day('日', '前一天'),
  week('週', '上週'),
  month('月', '上個月'),
  year('年', '去年');

  const OverviewGranularity(this.label, this.previousLabel);
  final String label;

  /// 比較值的說明文字，例如「較上週」。
  final String previousLabel;
}

/// 一段日曆期間。週從星期一開始；所有日期以台灣日曆日表示。
class OverviewPeriod {
  OverviewPeriod(this.granularity, DateTime anchor)
      : start = _startOf(granularity, anchor);

  final OverviewGranularity granularity;

  /// 期間第一天（當地午夜）。
  final DateTime start;

  static DateTime _startOf(OverviewGranularity g, DateTime d) => switch (g) {
        OverviewGranularity.day => DateTime(d.year, d.month, d.day),
        OverviewGranularity.week =>
          DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday)),
        OverviewGranularity.month => DateTime(d.year, d.month),
        OverviewGranularity.year => DateTime(d.year),
      };

  DateTime get endExclusive => switch (granularity) {
        OverviewGranularity.day =>
          DateTime(start.year, start.month, start.day + 1),
        OverviewGranularity.week =>
          DateTime(start.year, start.month, start.day + 7),
        OverviewGranularity.month => DateTime(start.year, start.month + 1),
        OverviewGranularity.year => DateTime(start.year + 1),
      };

  /// 查詢用的第一天與最後一天（兩端都包含）。
  BusinessDate get from => BusinessDate.fromCalendar(start);
  BusinessDate get to => BusinessDate.fromCalendar(
      DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1));

  OverviewPeriod get previous => OverviewPeriod(
      granularity,
      switch (granularity) {
        OverviewGranularity.day =>
          DateTime(start.year, start.month, start.day - 1),
        OverviewGranularity.week =>
          DateTime(start.year, start.month, start.day - 7),
        OverviewGranularity.month => DateTime(start.year, start.month - 1),
        OverviewGranularity.year => DateTime(start.year - 1),
      });

  OverviewPeriod get next => OverviewPeriod(granularity, endExclusive);

  bool contains(BusinessDate date) =>
      date.compareTo(from) >= 0 && date.compareTo(to) <= 0;

  /// 期間內每一天。年度期間的長條圖改以月份彙整，見 [buckets]。
  List<DateTime> get days => [
        for (var d = start;
            d.isBefore(endExclusive);
            d = DateTime(d.year, d.month, d.day + 1))
          d
      ];

  /// 趨勢圖的分組：年度以月為單位，其餘以日為單位。
  List<OverviewBucket> get buckets => granularity == OverviewGranularity.year
      ? [
          for (var m = 1; m <= 12; m++)
            OverviewBucket(
                DateTime(start.year, m), DateTime(start.year, m + 1), '$m月')
        ]
      : [
          for (final d in days)
            OverviewBucket(
                d,
                DateTime(d.year, d.month, d.day + 1),
                granularity == OverviewGranularity.week
                    ? _weekday(d)
                    : '${d.day}')
        ];

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  static String _weekday(DateTime d) => _weekdays[d.weekday - 1];
  static String _md(DateTime d) => '${d.month}/${d.day}';

  String get label {
    final last =
        DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);
    return switch (granularity) {
      OverviewGranularity.day =>
        '${start.year}/${_md(start)}（${_weekday(start)}）',
      OverviewGranularity.week => '${start.year}/${_md(start)} – ${_md(last)}',
      OverviewGranularity.month => '${start.year} 年 ${start.month} 月',
      OverviewGranularity.year => '${start.year} 年',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is OverviewPeriod &&
      other.granularity == granularity &&
      other.start == start;
  @override
  int get hashCode => Object.hash(granularity, start);
  @override
  String toString() => '${granularity.name}:${from.value}';
}

class OverviewBucket {
  const OverviewBucket(this.start, this.endExclusive, this.label);
  final DateTime start, endExclusive;
  final String label;
  bool contains(BusinessDate date) {
    final d = date.calendar;
    return !d.isBefore(start) && d.isBefore(endExclusive);
  }
}

/// 請假類別。原因恰為事假／病假／喪假才分類，其他文字與空白一律「其他」（FB-A4）。
enum LeaveCategory {
  personal('事假', 'info'),
  sick('病假', 'accent3'),
  bereavement('喪假', 'accent1'),
  other('其他', 'secondaryText');

  const LeaveCategory(this.label, this.toneKey);
  final String label;

  /// 圖表使用的 SystemTheme 色 key。
  final String toneKey;

  static LeaveCategory fromReason(Object? reason) {
    final text = (reason is String ? reason : '').trim();
    for (final category in values) {
      if (category != other && category.label == text) return category;
    }
    return other;
  }
}

/// 出缺勤筆數。`absent` 含舊資料的校車缺席。
class AttendanceTally {
  const AttendanceTally(
      {this.attend = 0,
      this.late = 0,
      this.earlyLeave = 0,
      this.leave = const {},
      this.absent = 0});
  final int attend, late, earlyLeave, absent;
  final Map<LeaveCategory, int> leave;

  int get present => attend + late + earlyLeave;
  int get leaveTotal => leave.values.fold(0, (a, b) => a + b);
  int leaveOf(LeaveCategory category) => leave[category] ?? 0;
  int get total => present + leaveTotal + absent;

  /// 出席率＝實到 ÷ 有出缺席紀錄數；沒有紀錄時為 null（不補缺席）。
  double? get rate => total == 0 ? null : present / total;

  AttendanceTally operator +(AttendanceTally other) => AttendanceTally(
          attend: attend + other.attend,
          late: late + other.late,
          earlyLeave: earlyLeave + other.earlyLeave,
          absent: absent + other.absent,
          leave: {
            for (final c in LeaveCategory.values)
              if (leaveOf(c) + other.leaveOf(c) > 0)
                c: leaveOf(c) + other.leaveOf(c)
          });
}

String formatRate(double? rate) =>
    rate == null ? '—' : '${(rate * 100).round()}%';

/// 一位學生在期間內的統計。
class OverviewStudent {
  const OverviewStudent(
      {required this.id,
      required this.name,
      required this.siteId,
      required this.siteName,
      this.school = '',
      this.grade,
      this.tally = const AttendanceTally(),
      this.poorPerformance = 0,
      this.terriblePerformance = 0});
  final String id, name, siteId, siteName, school;
  final String? grade;
  final AttendanceTally tally;
  final int poorPerformance, terriblePerformance;

  String get schoolLabel => school.isEmpty ? '未填學校' : school;
  int get lowPerformance => poorPerformance + terriblePerformance;

  /// 關注次數＝無故缺勤＋每日表現「不佳／極差」次數（D4）。
  int get attentionScore => tally.absent + lowPerformance;

  /// 例：「無故缺勤 2 次・表現不佳 3 次」。
  String get attentionReason => [
        if (tally.absent > 0) '無故缺勤 ${tally.absent} 次',
        if (poorPerformance > 0) '表現不佳 $poorPerformance 次',
        if (terriblePerformance > 0) '表現極差 $terriblePerformance 次',
      ].join('・');
}

/// 連續無故缺勤 3 次以上的警報（D5）。
class AbsenceAlert {
  const AbsenceAlert(
      {required this.student,
      required this.streak,
      required this.first,
      required this.last,
      required this.ongoing});
  final OverviewStudent student;
  final int streak;
  final BusinessDate first, last;

  /// 連續缺勤包含該生期間內最後一筆點名，表示尚未回來上課。
  final bool ongoing;

  String get rangeLabel {
    String md(BusinessDate d) => '${d.calendar.month}/${d.calendar.day}';
    return first == last ? md(first) : '${md(first)} – ${md(last)}';
  }
}

class LeaveEntry {
  const LeaveEntry(
      {required this.date,
      required this.student,
      required this.category,
      required this.reason});
  final BusinessDate date;
  final OverviewStudent student;
  final LeaveCategory category;
  final String reason;
}

class SiteAttendance {
  const SiteAttendance(
      {required this.site, required this.tally, required this.studentCount});
  final ClassSite site;
  final AttendanceTally tally;
  final int studentCount;
}

class OverviewTrendPoint {
  const OverviewTrendPoint(this.bucket, this.tally);
  final OverviewBucket bucket;
  final AttendanceTally tally;
}

/// 一次計算的完整結果。
class StudentOverview {
  const StudentOverview(
      {required this.period,
      required this.students,
      required this.total,
      required this.trend,
      required this.siteRows,
      required this.leaveEntries,
      required this.alerts,
      this.previous,
      this.previousTrend = const [],
      this.recordCount = 0});
  final OverviewPeriod period;

  /// 依篩選後、期間內有紀錄的學生，依姓名排序。
  final List<OverviewStudent> students;
  final AttendanceTally total;

  /// 上一期合計；首頁比較用，明細報表為 null。
  final AttendanceTally? previous;
  final List<OverviewTrendPoint> trend, previousTrend;

  /// 各據點出席（不受據點篩選影響，讓首頁永遠能比較所有據點）。
  final List<SiteAttendance> siteRows;
  final List<LeaveEntry> leaveEntries;
  final List<AbsenceAlert> alerts;
  final int recordCount;

  bool get isEmpty => recordCount == 0;

  /// 關注次數大於 0 的學生，次數多者在前；同分出席率低者在前。
  List<OverviewStudent> get attention {
    final rows = students.where((s) => s.attentionScore > 0).toList()
      ..sort((a, b) {
        final score = b.attentionScore.compareTo(a.attentionScore);
        if (score != 0) return score;
        final ar = a.tally.rate ?? 2, br = b.tally.rate ?? 2;
        final rate = ar.compareTo(br);
        return rate != 0 ? rate : a.name.compareTo(b.name);
      });
    return rows;
  }

  List<OverviewStudent> get topAttention => attention.take(5).toList();
}
