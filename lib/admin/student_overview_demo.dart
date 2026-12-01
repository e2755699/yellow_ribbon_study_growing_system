import '../domain/model/roster/roster_models.dart';
import '../domain/model/student/student_grade.dart';
import '../domain/repo/memory_roster_repository.dart';
import '../domain/repo/roster_repository.dart';
import '../domain/service/student_overview_service.dart';

/// 後台示範資料（WEB-A2）：四個合成據點、46 位合成學生、跨年度的平日點名與表現。
///
/// 全部由固定公式產生，不來自正式匯出，也不含真實姓名。給客戶 demo、
/// Widgetbook、測試與 PR 截圖使用；月出席報表的示範也共用這份資料。
class StudentOverviewDemo {
  StudentOverviewDemo._(this.sites, this.students, this.enrollments,
      this.sessions, this.attendance, this.performance, this.profiles);

  final List<ClassSite> sites;
  final List<StudentSummary> students;
  final List<Enrollment> enrollments;
  final List<ClassSession> sessions;
  final List<DailyRecord> attendance, performance;
  final Map<String, StudentProfileFacts> profiles;

  MemoryRosterRepository repository() => MemoryRosterRepository(
      access: RosterAccess('demo', 'manager', sites.map((s) => s.id).toList()),
      sites: sites,
      students: students,
      enrollments: enrollments,
      sessions: sessions,
      records: [...attendance, ...performance]);

  StudentProfileDirectory get profileDirectory =>
      FixedStudentProfileDirectory(profiles);

  OverviewSnapshot snapshot({required DateTime fetchedAt}) => OverviewSnapshot(
      sites: sites,
      names: {for (final s in students) s.id: s.name},
      profiles: profiles,
      attendance: attendance,
      performance: performance,
      fetchedAt: fetchedAt);
}

const _sites = [
  ClassSite('demo-east', '示範東區據點', order: 1),
  ClassSite('demo-west', '示範西區據點', order: 2),
  ClassSite('demo-south', '示範南區據點', order: 3),
  ClassSite('demo-north', '示範北區據點', order: 4),
];
const _sizes = [12, 11, 13, 10];
const _schools = ['示範國小', '示範實驗國小', '示範國中', '示範高中', ''];
const _otherReasons = ['家庭活動', '看醫生', '補習', ''];

/// 合成年級：依學校類型給小一～高三之一；沒填學校的同學也沒填年級。
String? _demoGrade(String school, int n) {
  final (first, count) = school.endsWith('國小')
      ? (1, 6)
      : school.endsWith('國中')
          ? (7, 3)
          : school.endsWith('高中')
              ? (10, 3)
              : (0, 0);
  return count == 0 ? null : StudentGrade.label(first + n % count);
}

/// 0–999 的固定亂數；只用 2^53 以內的整數運算，Web 與原生結果相同。
/// 不同 [salt] 以不同次數的乘法同餘產生，避免各欄位之間線性相關。
int _roll(int a, int b, int salt) {
  var seed = (a * 7919 + b * 104729 + 12345) % 2147483647;
  for (var i = 0; i < 3 + salt * 2; i++) {
    seed = seed * 48271 % 2147483647;
  }
  return seed ~/ 1000 % 1000;
}

StudentOverviewDemo studentOverviewDemo({DateTime? today}) {
  final now = today ?? BusinessDate.today().calendar;
  final end = DateTime(now.year, now.month, now.day);
  final start = DateTime(now.year - 1, 9, 1);
  final students = <StudentSummary>[];
  final siteOf = <String, String>{};
  final profiles = <String, StudentProfileFacts>{};
  final enrollments = <Enrollment>[];
  var n = 0;
  for (var s = 0; s < _sites.length; s++) {
    for (var i = 0; i < _sizes[s]; i++) {
      n++;
      final id = 'demo-${n.toString().padLeft(2, '0')}';
      students.add(StudentSummary(id, '示範同學${n.toString().padLeft(2, '0')}'));
      siteOf[id] = _sites[s].id;
      final school = _schools[n % _schools.length];
      profiles[id] =
          StudentProfileFacts(school: school, grade: _demoGrade(school, n));
      enrollments.add(Enrollment('${_sites[s].id}-$id',
          studentId: id,
          locationId: _sites[s].id,
          startDate: BusinessDate.fromCalendar(start),
          endDateExclusive: BusinessDate('2099-01-01')));
    }
  }
  final weekdays = [
    for (var d = start;
        !d.isAfter(end);
        d = DateTime(d.year, d.month, d.day + 1))
      if (d.weekday <= DateTime.friday) d
  ];
  // 刻意安排的連續缺勤：兩位仍在持續、一位已回來上課。
  final planted = <String, Set<int>>{
    'demo-03': {for (var k = 1; k <= 4; k++) weekdays.length - k},
    'demo-27': {for (var k = 1; k <= 3; k++) weekdays.length - k},
    'demo-16': {for (var k = 9; k <= 11; k++) weekdays.length - k},
  };
  final sessions = <ClassSession>[
    for (final site in _sites)
      for (final d in weekdays)
        ClassSession(site.id, BusinessDate.fromCalendar(d), SessionStatus.held)
  ];
  final attendance = <DailyRecord>[], performance = <DailyRecord>[];
  for (var si = 0; si < students.length; si++) {
    final student = students[si];
    final site = siteOf[student.id]!;
    final absentRisk = si % 9 == 4;
    final performanceRisk = si % 11 == 7;
    for (var di = 0; di < weekdays.length; di++) {
      final date = BusinessDate.fromCalendar(weekdays[di]);
      final roll = _roll(si, di, 1);
      final absentCut = absentRisk ? 120 : 22, leaveCut = absentCut + 60;
      String status;
      String? reason;
      if (planted[student.id]?.contains(di) == true) {
        status = 'absent';
      } else if (planted[student.id]?.contains(di - 1) == true &&
          planted[student.id]?.contains(di + 1) != true) {
        status = 'attend';
      } else if (roll < absentCut) {
        status = 'absent';
      } else if (roll < leaveCut) {
        status = 'leave';
        final r = _roll(si, di, 2);
        reason = r < 400
            ? '事假'
            : r < 750
                ? '病假'
                : r < 800
                    ? '喪假'
                    : _otherReasons[r % _otherReasons.length];
      } else if (roll < leaveCut + 30) {
        status = 'late';
      } else if (roll < leaveCut + 48) {
        status = 'earlyLeave';
      } else {
        status = 'attend';
      }
      attendance.add(DailyRecord('attendance',
          studentId: student.id,
          locationId: site,
          date: date,
          nameSnapshot: student.name,
          values: {
            'status': status,
            if (status == 'leave') 'leaveReason': reason ?? ''
          }));
      if (status == 'attend' || status == 'late' || status == 'earlyLeave') {
        final p = _roll(si, di, 3);
        final rating = performanceRisk
            ? (p < 100
                ? 'terrible'
                : p < 330
                    ? 'poor'
                    : p < 700
                        ? 'average'
                        : 'good')
            : (p < 25
                ? 'terrible'
                : p < 90
                    ? 'poor'
                    : p < 330
                        ? 'average'
                        : p < 800
                            ? 'good'
                            : 'excellent');
        performance.add(DailyRecord('performance',
            studentId: student.id,
            locationId: site,
            date: date,
            nameSnapshot: student.name,
            values: {'performanceRating': rating}));
      }
    }
  }
  return StudentOverviewDemo._(
      List.unmodifiable(_sites),
      List.unmodifiable(students),
      List.unmodifiable(enrollments),
      List.unmodifiable(sessions),
      List.unmodifiable(attendance),
      List.unmodifiable(performance),
      Map.unmodifiable(profiles));
}
