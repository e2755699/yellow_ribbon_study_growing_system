import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_page_header.dart';
import '../../../design_system/presentation/components/system_pill_segment.dart';
import '../../../design_system/presentation/components/system_section_card.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import '../../../domain/model/roster/student_overview.dart';
import 'overview_blocks.dart';
import 'overview_controls.dart';
import 'student_overview_view.dart';

/// 首頁四張卡各自的明細報表。
enum OverviewReportKind {
  attendance('出席報表', '每位學生的出缺勤筆數與出席率，可依缺席分類篩選。', Icons.insights_outlined),
  leave('請假報表', '每一筆請假紀錄與原因；不是事假、病假、喪假的原因歸「其他」。', Icons.donut_large_outlined),
  attention('重點關注報表', '關注次數＝無故缺勤＋每日表現「不佳／極差」次數，多的排前面。', Icons.flag_outlined),
  alerts('缺勤警報報表', '連續無故缺勤 3 次以上的學生；請假或出席會中斷連續。',
      Icons.notification_important_outlined);

  const OverviewReportKind(this.title, this.subtitle, this.icon);
  final String title, subtitle;
  final IconData icon;

  /// 報表專屬分類（第一項 null 為全部）。
  List<SystemPillOption<String?>> get categories => switch (this) {
        attendance => const [
            SystemPillOption(value: null, label: '全部'),
            SystemPillOption(value: 'absent', label: '無故缺勤', toneKey: 'error'),
            SystemPillOption(value: 'sick', label: '病假', toneKey: 'info'),
            SystemPillOption(value: 'personal', label: '事假', toneKey: 'info'),
            SystemPillOption(
                value: 'bereavement', label: '喪假', toneKey: 'info'),
            SystemPillOption(value: 'other', label: '其他請假', toneKey: 'info'),
            SystemPillOption(value: 'late', label: '遲到早退', toneKey: 'warning'),
          ],
        leave => [
            const SystemPillOption(value: null, label: '全部'),
            for (final c in LeaveCategory.values)
              SystemPillOption(value: c.name, label: c.label, toneKey: 'info'),
          ],
        attention => const [
            SystemPillOption(value: null, label: '全部'),
            SystemPillOption(value: 'absent', label: '有無故缺勤', toneKey: 'error'),
            SystemPillOption(
                value: 'performance', label: '表現不佳／極差', toneKey: 'warning'),
          ],
        alerts => const [
            SystemPillOption(value: null, label: '全部'),
            SystemPillOption(value: 'ongoing', label: '持續中', toneKey: 'error'),
            SystemPillOption(
                value: 'ended', label: '已回來上課', toneKey: 'success'),
          ],
      };
}

/// 明細報表頁：期間（日／週／月／年）、地區、學校、年級與報表分類篩選＋表格。
class StudentOverviewReportView extends StatelessWidget {
  const StudentOverviewReportView(
      {super.key,
      required this.kind,
      required this.state,
      required this.onGranularity,
      required this.onPrevious,
      required this.onNext,
      required this.onSite,
      required this.onSchool,
      required this.onGrade,
      required this.onCategory,
      required this.onRefresh,
      required this.onClearFilters,
      this.banner});
  final OverviewReportKind kind;
  final StudentOverviewState state;
  final ValueChanged<OverviewGranularity> onGranularity;
  final VoidCallback onPrevious, onNext, onRefresh, onClearFilters;
  final ValueChanged<String?> onSite, onSchool, onGrade, onCategory;

  /// AI 問句帶入時的「AI 理解成」說明（`OverviewAiQueryBanner`，WEB-A3）。
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final overview = state.overview;
    final report =
        overview == null ? null : OverviewReportData.of(kind, overview, state);
    final Widget body;
    if (overview == null) {
      body = Container(
          decoration: ds.cardDecoration,
          child: state.loading
              ? const OverviewNotice(
                  message: '正在讀取報表…', icon: Icons.hourglass_empty, busy: true)
              : OverviewNotice(
                  message: state.error ?? '目前沒有資料。',
                  icon: Icons.cloud_off_outlined,
                  actionLabel: state.sites.isEmpty ? null : '重新載入',
                  onAction: onRefresh));
    } else {
      final filtered = state.siteId != null ||
          state.school != null ||
          state.grade != null ||
          state.category != null;
      body = SystemSectionCard(
          title: report!.title,
          icon: kind.icon,
          child: overview.isEmpty
              ? const OverviewNotice(
                  message: '這段期間沒有點名或表現紀錄。',
                  icon: Icons.event_note_outlined,
                  compact: true)
              : report.rows.isEmpty
                  ? OverviewNotice(
                      message: '沒有符合篩選的資料。',
                      icon: Icons.filter_alt_off_outlined,
                      compact: true,
                      actionLabel: filtered ? '清除篩選' : null,
                      onAction: onClearFilters)
                  : OverviewReportTable(
                      columns: report.columns, rows: report.rows));
    }
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(bottom: gap * 2),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SystemPageHeader(
              title: kind.title,
              subtitle: kind.subtitle,
              action: OverviewPeriodSelector(
                  period: state.period,
                  granularities: OverviewGranularity.values,
                  onGranularity: onGranularity,
                  onPrevious: onPrevious,
                  onNext: onNext,
                  canNext: state.canGoNext),
              filters: [
                OverviewSiteField(state: state, onSite: onSite),
                _SchoolField(state: state, onSchool: onSchool),
                _GradeField(state: state, onGrade: onGrade),
              ]),
          SystemPageInfoBar(
              label: [
                state.scopeLabel,
                state.period.label,
                if (report != null) report.countLabel,
              ].join(' · '),
              trailing:
                  OverviewUpdateStatus(state: state, onRefresh: onRefresh)),
          if (banner != null)
            Padding(padding: EdgeInsets.only(bottom: gap), child: banner),
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: SystemPillSegment<String?>(
                key: const ValueKey('overview-report-category'),
                options: kind.categories,
                selected: state.category,
                onChanged: onCategory,
                dense: true),
          ),
          body,
        ]),
      ),
    );
  }
}

class _SchoolField extends StatelessWidget {
  const _SchoolField({required this.state, required this.onSchool});
  final StudentOverviewState state;
  final ValueChanged<String?> onSchool;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
      key: ValueKey('overview-school-${state.school}-${state.schools.length}'),
      initialValue: state.schools.contains(state.school) ? state.school : null,
      isExpanded: true,
      decoration: InputDecoration(
          labelText: '學校',
          prefixIcon: const Icon(Icons.school_outlined),
          helperText: state.schoolsUnavailable
              ? '學校資料暫時無法讀取'
              : state.schools.isEmpty
                  ? '目前沒有學校資料'
                  : null),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('全部學校')),
        for (final school in state.schools)
          DropdownMenuItem<String?>(
              value: school,
              child: Text(school.isEmpty ? '未填學校' : school,
                  overflow: TextOverflow.ellipsis)),
      ],
      onChanged: state.schools.isEmpty ? null : onSchool);
}

class _GradeField extends StatelessWidget {
  const _GradeField({required this.state, required this.onGrade});
  final StudentOverviewState state;
  final ValueChanged<String?> onGrade;
  @override
  Widget build(BuildContext context) {
    final available = state.grades.isNotEmpty;
    return DropdownButtonFormField<String?>(
        key: ValueKey('overview-grade-${state.grade}-${state.grades.length}'),
        initialValue: state.grades.contains(state.grade) ? state.grade : null,
        isExpanded: true,
        decoration: InputDecoration(
            labelText: '年級',
            prefixIcon: const Icon(Icons.stairs_outlined),
            // 期間內的學生都沒填年級時停用並說明，不假裝可用。
            helperText: available ? null : '學生資料尚未填年級'),
        disabledHint: const Text('全部年級'),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('全部年級')),
          for (final grade in state.grades)
            DropdownMenuItem<String?>(value: grade, child: Text(grade)),
        ],
        onChanged: available ? onGrade : null);
  }
}

/// 明細表的標題、筆數與欄列；明細頁與 AI 報表（WEB-A4）共用，分類取 `state.category`。
class OverviewReportData {
  const OverviewReportData(
      this.title, this.countLabel, this.columns, this.rows);
  final String title, countLabel;
  final List<OverviewColumn> columns;
  final List<List<Widget>> rows;

  static Widget _n(int value) => OverviewCellText('$value', bold: value > 0);

  static OverviewCellText _student(OverviewStudent s) =>
      OverviewCellText(s.name,
          subtitle: '${s.siteName}・${s.schoolLabel}', bold: true);

  static String _md(DateTime d) => '${d.month}/${d.day}（${const [
        '一',
        '二',
        '三',
        '四',
        '五',
        '六',
        '日'
      ][d.weekday - 1]}）';

  static OverviewReportData of(
      OverviewReportKind kind, StudentOverview o, StudentOverviewState state) {
    final category = state.category;
    switch (kind) {
      case OverviewReportKind.attendance:
        int count(OverviewStudent s) => switch (category) {
              'absent' => s.tally.absent,
              'sick' => s.tally.leaveOf(LeaveCategory.sick),
              'personal' => s.tally.leaveOf(LeaveCategory.personal),
              'bereavement' => s.tally.leaveOf(LeaveCategory.bereavement),
              'other' => s.tally.leaveOf(LeaveCategory.other),
              'late' => s.tally.late + s.tally.earlyLeave,
              _ => s.tally.total,
            };
        final students =
            o.students.where((s) => s.tally.total > 0 && count(s) > 0).toList()
              ..sort((a, b) {
                if (category != null) {
                  final c = count(b).compareTo(count(a));
                  if (c != 0) return c;
                }
                final rate = (a.tally.rate ?? 2).compareTo(b.tally.rate ?? 2);
                return rate != 0 ? rate : a.name.compareTo(b.name);
              });
        return OverviewReportData('學生出缺勤明細', '${students.length} 位學生', const [
          OverviewColumn('學生', width: 200),
          OverviewColumn('實到', width: 64, numeric: true),
          OverviewColumn('遲到早退', width: 84, numeric: true),
          OverviewColumn('事假', width: 60, numeric: true),
          OverviewColumn('病假', width: 60, numeric: true),
          OverviewColumn('喪假', width: 60, numeric: true),
          OverviewColumn('其他', width: 60, numeric: true),
          OverviewColumn('無故缺勤', width: 84, numeric: true),
          OverviewColumn('出席率', width: 72, numeric: true),
        ], [
          for (final s in students)
            [
              _student(s),
              _n(s.tally.present),
              _n(s.tally.late + s.tally.earlyLeave),
              _n(s.tally.leaveOf(LeaveCategory.personal)),
              _n(s.tally.leaveOf(LeaveCategory.sick)),
              _n(s.tally.leaveOf(LeaveCategory.bereavement)),
              _n(s.tally.leaveOf(LeaveCategory.other)),
              _n(s.tally.absent),
              OverviewCellText(formatRate(s.tally.rate), bold: true),
            ]
        ]);
      case OverviewReportKind.leave:
        final entries = o.leaveEntries
            .where((e) => category == null || e.category.name == category)
            .toList();
        return OverviewReportData('請假紀錄', '${entries.length} 筆請假', const [
          OverviewColumn('日期', width: 104),
          OverviewColumn('學生', width: 200),
          OverviewColumn('類別', width: 84),
          OverviewColumn('原因', width: 200, flex: 2),
        ], [
          for (final e in entries)
            [
              OverviewCellText(_md(e.date.calendar)),
              _student(e.student),
              OverviewStatusChip(e.category.label),
              OverviewCellText(e.category != LeaveCategory.other
                  ? e.category.label
                  : e.reason.isEmpty
                      ? '（未填原因）'
                      : e.reason),
            ]
        ]);
      case OverviewReportKind.attention:
        final ranked = o.attention;
        final rows = <List<Widget>>[];
        for (var i = 0; i < ranked.length; i++) {
          final s = ranked[i];
          if (category == 'absent' && s.tally.absent == 0) continue;
          if (category == 'performance' && s.lowPerformance == 0) continue;
          rows.add([
            OverviewCellText('${i + 1}', bold: true),
            _student(s),
            _n(s.tally.absent),
            _n(s.poorPerformance),
            _n(s.terriblePerformance),
            OverviewStatusChip('${s.attentionScore}', toneKey: 'warning'),
            OverviewCellText(formatRate(s.tally.rate)),
          ]);
        }
        return OverviewReportData(
            '關注排名',
            '${rows.length} 位學生',
            const [
              OverviewColumn('排名', width: 56, numeric: true),
              OverviewColumn('學生', width: 200),
              OverviewColumn('無故缺勤', width: 84, numeric: true),
              OverviewColumn('表現不佳', width: 84, numeric: true),
              OverviewColumn('表現極差', width: 84, numeric: true),
              OverviewColumn('關注次數', width: 84, numeric: true),
              OverviewColumn('出席率', width: 72, numeric: true),
            ],
            rows);
      case OverviewReportKind.alerts:
        final alerts = o.alerts
            .where((a) =>
                category == null ||
                (category == 'ongoing' && a.ongoing) ||
                (category == 'ended' && !a.ongoing))
            .toList();
        return OverviewReportData('連續無故缺勤', '${alerts.length} 位學生', const [
          OverviewColumn('學生', width: 200),
          OverviewColumn('連續次數', width: 84, numeric: true),
          OverviewColumn('缺勤期間', width: 140),
          OverviewColumn('狀態', width: 120),
        ], [
          for (final a in alerts)
            [
              _student(a.student),
              OverviewCellText('${a.streak} 次', bold: true),
              OverviewCellText(a.rangeLabel),
              OverviewStatusChip(a.ongoing ? '持續中' : '已回來上課',
                  toneKey: a.ongoing ? 'error' : 'success'),
            ]
        ]);
    }
  }
}
