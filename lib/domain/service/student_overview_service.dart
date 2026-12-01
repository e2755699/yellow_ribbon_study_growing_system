import 'dart:async';
import '../model/roster/roster_models.dart';
import '../model/roster/student_overview.dart';
import '../repo/roster_repository.dart';

/// 學生主檔中篩選用的欄位。年級為顯示名稱（小一～高三，超出範圍為「請更新年級」），
/// 沒填為 null。
class StudentProfileFacts {
  const StudentProfileFacts({this.school = '', this.grade});
  final String school;
  final String? grade;
}

/// 學校／年級來源。後台用 Firebase adapter，demo、測試與 Widgetbook 用合成資料。
abstract class StudentProfileDirectory {
  Future<Map<String, StudentProfileFacts>> fetch();
}

class FixedStudentProfileDirectory implements StudentProfileDirectory {
  const FixedStudentProfileDirectory(this.profiles);
  final Map<String, StudentProfileFacts> profiles;
  @override
  Future<Map<String, StudentProfileFacts>> fetch() async => profiles;
}

/// 一次抓取的原始資料；篩選與期間內的統計都從這份資料重新計算，不必重抓。
class OverviewSnapshot {
  const OverviewSnapshot(
      {required this.sites,
      required this.names,
      required this.profiles,
      required this.attendance,
      required this.performance,
      required this.fetchedAt,
      this.profilesFailed = false});
  final List<ClassSite> sites;
  final Map<String, String> names;
  final Map<String, StudentProfileFacts> profiles;
  final List<DailyRecord> attendance, performance;
  final DateTime fetchedAt;

  /// 學生主檔讀取失敗；學校篩選停用，下次更新重試。出缺勤統計不受影響。
  final bool profilesFailed;
}

/// 篩選條件；null 表示全部。
class OverviewFilter {
  const OverviewFilter({this.siteId, this.school, this.grade});
  final String? siteId, school, grade;
}

/// 後台學生概況的讀取與計算（WEB-A2）。
///
/// 後台不適用 App 的即時訂閱規則（使用者 2026-11-30 決定）：[fetch] 只取一次
/// 伺服器確認過的資料，由 Cubit 在進入頁面時與每 15 分鐘呼叫。
class StudentOverviewService {
  const StudentOverviewService(this.repository, {this.profiles});
  final RosterRepository repository;
  final StudentProfileDirectory? profiles;

  /// 取第一筆伺服器確認（非快取）的資料後取消訂閱。
  ///
  /// 不用 `firstWhere`：來源在 listen 當下就同步送出資料時（記憶體 adapter、
  /// 已有快取的共用串流），`firstWhere` 會漏掉那一筆而永遠等不到。
  static Future<T> _once<T>(Stream<DataSnapshot<T>> stream) {
    final completer = Completer<T>();
    StreamSubscription<DataSnapshot<T>>? subscription;
    var settled = false;
    void settle(void Function() complete) {
      if (settled) return;
      settled = true;
      complete();
      subscription?.cancel();
    }

    subscription = stream.listen(
        (snapshot) {
          if (!snapshot.fromCache) {
            settle(() => completer.complete(snapshot.data));
          }
        },
        onError: (Object error, StackTrace stack) =>
            settle(() => completer.completeError(error, stack)),
        onDone: () => settle(() =>
            completer.completeError(StateError('資料來源在回應前結束'))));
    if (settled) subscription.cancel();
    return completer.future;
  }

  /// 讀取每個據點 [from]～[to]（含）的出席與表現紀錄及學生姓名。
  Future<OverviewSnapshot> fetch(
      {required List<ClassSite> sites,
      required BusinessDate from,
      required BusinessDate to,
      Map<String, StudentProfileFacts>? knownProfiles,
      DateTime Function()? clock}) async {
    var profilesFailed = false;
    final profileFuture = knownProfiles != null
        ? Future.value(knownProfiles)
        : (profiles?.fetch() ??
                Future.value(const <String, StudentProfileFacts>{}))
            .catchError((Object _) {
            profilesFailed = true;
            return const <String, StudentProfileFacts>{};
          });
    final perSite = await Future.wait([
      for (final site in sites)
        Future.wait<Object>([
          _once(repository.watchStudents(site.id)),
          _once(repository.watchRecords('attendance', site.id,
              from: from, to: to, limit: null)),
          _once(repository.watchRecords('performance', site.id,
              from: from, to: to, limit: null)),
        ])
    ]);
    final names = <String, String>{};
    final attendance = <DailyRecord>[], performance = <DailyRecord>[];
    for (final result in perSite) {
      for (final student in result[0] as List<StudentSummary>) {
        names[student.id] = student.name;
      }
      attendance.addAll(result[1] as List<DailyRecord>);
      performance.addAll(result[2] as List<DailyRecord>);
    }
    return OverviewSnapshot(
        sites: List.unmodifiable(sites),
        names: names,
        profiles: await profileFuture,
        attendance: List.unmodifiable(attendance),
        performance: List.unmodifiable(performance),
        fetchedAt: (clock ?? DateTime.now)(),
        profilesFailed: profilesFailed);
  }

  /// 依期間與篩選計算概況。沒有紀錄的日子不補缺席；只讀原始紀錄值。
  ///
  /// [compare] 時另算上一期。期間包含 [asOf]（今天）時，上一期只算到相同
  /// 天數（例：本週一～三對上週一～三），避免拿未過完的本期比整個上一期。
  /// 缺勤警報往前多看的天數：跨週／跨月仍在持續的連續缺勤不因期間開始而歸零。
  static const alertLookbackDays = 31;

  /// 讀取範圍要涵蓋的最早日期（含警報回看）。
  static BusinessDate fetchStart(OverviewPeriod period, {bool compare = false}) {
    final lookback = BusinessDate.fromCalendar(DateTime(period.start.year,
        period.start.month, period.start.day - alertLookbackDays));
    final first = compare ? period.previous.from : period.from;
    return lookback.compareTo(first) < 0 ? lookback : first;
  }

  static StudentOverview build(OverviewSnapshot data,
      {required OverviewPeriod period,
      bool compare = false,
      DateTime? asOf,
      OverviewFilter filter = const OverviewFilter()}) {
    final siteNames = {for (final s in data.sites) s.id: s.name};
    String nameOf(String id, Iterable<DailyRecord> rows) =>
        data.names[id] ??
        rows
            .map((r) => r.nameSnapshot)
            .where((n) => n.isNotEmpty)
            .firstOrNull ??
        '歷史學生（姓名待核對）';
    bool profileMatches(String studentId) {
      final facts = data.profiles[studentId];
      final school = facts?.school ?? '';
      if (filter.school != null && school != filter.school) return false;
      if (filter.grade != null && facts?.grade != filter.grade) return false;
      return true;
    }

    bool inScope(DailyRecord r, {bool ignoreSite = false}) =>
        siteNames.containsKey(r.locationId) &&
        (ignoreSite ||
            filter.siteId == null ||
            r.locationId == filter.siteId) &&
        profileMatches(r.studentId);

    List<DailyRecord> recordsIn(OverviewPeriod p, List<DailyRecord> source,
            {bool ignoreSite = false}) =>
        source
            .where(
                (r) => p.contains(r.date) && inScope(r, ignoreSite: ignoreSite))
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    final attendance = recordsIn(period, data.attendance);
    final performance = recordsIn(period, data.performance);

    // 學生：以期間內有出席或表現紀錄者為準；據點取最後一筆出席紀錄的據點。
    final byStudent = <String, List<DailyRecord>>{};
    for (final r in attendance) {
      (byStudent[r.studentId] ??= []).add(r);
    }
    final perfByStudent = <String, List<DailyRecord>>{};
    for (final r in performance) {
      (perfByStudent[r.studentId] ??= []).add(r);
    }
    final ids = {...byStudent.keys, ...perfByStudent.keys};
    final students = <OverviewStudent>[];
    for (final id in ids) {
      final rows = byStudent[id] ?? const <DailyRecord>[];
      final perf = perfByStudent[id] ?? const <DailyRecord>[];
      final latest = (rows.isNotEmpty ? rows : perf).last;
      var poor = 0, terrible = 0;
      for (final r in perf) {
        final rating = r.values['performanceRating'];
        if (rating == 'poor') poor++;
        if (rating == 'terrible') terrible++;
      }
      final facts = data.profiles[id];
      students.add(OverviewStudent(
          id: id,
          name: nameOf(id, [...rows.reversed, ...perf.reversed]),
          siteId: latest.locationId,
          siteName: siteNames[latest.locationId] ?? latest.locationId,
          school: facts?.school ?? '',
          grade: facts?.grade,
          tally: tallyOf(rows),
          poorPerformance: poor,
          terriblePerformance: terrible));
    }
    students.sort((a, b) {
      final name = a.name.compareTo(b.name);
      return name != 0 ? name : a.id.compareTo(b.id);
    });
    final studentById = {for (final s in students) s.id: s};

    // 各據點：不受據點篩選影響，其他篩選仍套用。
    final allSites = recordsIn(period, data.attendance, ignoreSite: true);
    final siteRows = [
      for (final site in [...data.sites]..sort((a, b) => a.order != b.order
          ? a.order.compareTo(b.order)
          : a.name.compareTo(b.name)))
        () {
          final rows = allSites.where((r) => r.locationId == site.id).toList();
          return SiteAttendance(
              site: site,
              tally: tallyOf(rows),
              studentCount: rows.map((r) => r.studentId).toSet().length);
        }()
    ];

    final leaveEntries = [
      for (final r in attendance.reversed)
        if (r.values['status'] == 'leave')
          LeaveEntry(
              date: r.date,
              student: studentById[r.studentId]!,
              category: LeaveCategory.fromReason(r.values['leaveReason']),
              reason: (r.values['leaveReason'] as String? ?? '').trim())
    ];

    // 警報看期間結束前的紀錄（含往前回看），只列與本期重疊的連續缺勤。
    final lookbackFrom = BusinessDate.fromCalendar(DateTime(period.start.year,
        period.start.month, period.start.day - alertLookbackDays));
    final alertRows = <String, List<DailyRecord>>{};
    for (final r in data.attendance) {
      if (!byStudent.containsKey(r.studentId) ||
          r.date.compareTo(lookbackFrom) < 0 ||
          r.date.compareTo(period.to) > 0 ||
          !inScope(r)) {
        continue;
      }
      (alertRows[r.studentId] ??= []).add(r);
    }
    final alerts = <AbsenceAlert>[];
    for (final entry in alertRows.entries) {
      final alert = longestAbsence(entry.value, studentById[entry.key]!,
          notBefore: period.from);
      if (alert != null) alerts.add(alert);
    }
    alerts.sort((a, b) {
      if (a.ongoing != b.ongoing) return a.ongoing ? -1 : 1;
      final streak = b.streak.compareTo(a.streak);
      if (streak != 0) return streak;
      final last = b.last.compareTo(a.last);
      return last != 0 ? last : a.student.name.compareTo(b.student.name);
    });

    List<OverviewTrendPoint> trendOf(
            OverviewPeriod p, List<DailyRecord> rows) =>
        [
          for (final bucket in p.buckets)
            OverviewTrendPoint(
                bucket, tallyOf(rows.where((r) => bucket.contains(r.date))))
        ];

    List<DailyRecord>? previousRows;
    if (compare) {
      previousRows = recordsIn(period.previous, data.attendance);
      final today = asOf == null ? null : BusinessDate.fromCalendar(asOf);
      if (today != null && period.contains(today)) {
        final elapsed = today.calendar.difference(period.start).inDays;
        final start = period.previous.start;
        final cutoff = BusinessDate.fromCalendar(
            DateTime(start.year, start.month, start.day + elapsed));
        previousRows =
            previousRows.where((r) => r.date.compareTo(cutoff) <= 0).toList();
      }
    }
    return StudentOverview(
        period: period,
        students: List.unmodifiable(students),
        total: tallyOf(attendance),
        previous: previousRows == null ? null : tallyOf(previousRows),
        trend: trendOf(period, attendance),
        previousTrend: previousRows == null
            ? const []
            : trendOf(period.previous, previousRows),
        siteRows: List.unmodifiable(siteRows),
        leaveEntries: List.unmodifiable(leaveEntries),
        alerts: List.unmodifiable(alerts),
        recordCount: attendance.length + performance.length);
  }

  /// 依原始狀態計數；未知狀態與空白不計入。舊資料的校車缺席算無故缺勤。
  static AttendanceTally tallyOf(Iterable<DailyRecord> rows) {
    var attend = 0, late = 0, early = 0, absent = 0;
    final leave = <LeaveCategory, int>{};
    for (final r in rows) {
      switch (r.values['status']) {
        case 'attend':
          attend++;
        case 'late':
          late++;
        case 'earlyLeave':
          early++;
        case 'absent':
        case 'busAbsent':
          absent++;
        case 'leave':
          final c = LeaveCategory.fromReason(r.values['leaveReason']);
          leave[c] = (leave[c] ?? 0) + 1;
      }
    }
    return AttendanceTally(
        attend: attend,
        late: late,
        earlyLeave: early,
        absent: absent,
        leave: leave);
  }

  /// 連續無故缺勤 3 次以上才回傳。依紀錄日期排序；請假、出席、遲到、早退
  /// 會中斷連續；沒有紀錄的日子不在清單中，因此自然跳過。
  /// 仍在持續的一段優先（最需要處理）；否則回傳最長、同長取較晚的一段。
  /// [notBefore]：只計最後一次缺勤在這天（含）之後的連續缺勤，
  /// 讓期間開始前就已經開始的連續缺勤仍算進本期。
  static AbsenceAlert? longestAbsence(
      List<DailyRecord> rows, OverviewStudent student,
      {int threshold = 3, BusinessDate? notBefore}) {
    final sorted = rows.where((r) => r.values['status'] != null).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final runs = <AbsenceAlert>[];
    var run = 0;
    BusinessDate? first;
    void close(int lastIndex) {
      if (run >= threshold) {
        runs.add(AbsenceAlert(
            student: student,
            streak: run,
            first: first!,
            last: sorted[lastIndex].date,
            ongoing: lastIndex == sorted.length - 1));
      }
      run = 0;
    }

    for (var i = 0; i < sorted.length; i++) {
      final status = sorted[i].values['status'];
      if (status == 'absent' || status == 'busAbsent') {
        if (run == 0) first = sorted[i].date;
        run++;
      } else if (run > 0) {
        close(i - 1);
      }
    }
    if (run > 0) close(sorted.length - 1);
    if (notBefore != null) {
      runs.removeWhere((r) => r.last.compareTo(notBefore) < 0);
    }
    if (runs.isEmpty) return null;
    final ongoing = runs.where((r) => r.ongoing).firstOrNull;
    if (ongoing != null) return ongoing;
    return runs.reduce((a, b) => b.streak >= a.streak ? b : a);
  }
}
