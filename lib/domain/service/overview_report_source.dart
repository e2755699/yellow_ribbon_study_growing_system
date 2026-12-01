import 'dart:async';
import '../model/roster/report_query.dart';
import '../model/roster/roster_models.dart';
import '../model/roster/student_overview.dart';
import 'student_overview_service.dart';

/// AI 報表頁（WEB-A4）各區塊的資料來源。
///
/// 同一個期間只讀一次（多個區塊共用），學生主檔只讀一次；計算沿用首頁與明細頁的
/// [StudentOverviewService.build]，所以同條件的數字一致。不訂閱即時更新（後台例外），
/// 需要最新資料時呼叫 [clear]。讀取失敗的期間不留在快取，下次重試。
class OverviewReportSource {
  OverviewReportSource(
      {required this.service, required this.sites, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;
  final StudentOverviewService service;
  final List<ClassSite> sites;
  final DateTime Function() _clock;
  final _snapshots = <String, Future<OverviewSnapshot>>{};
  Map<String, StudentProfileFacts>? _profiles;

  DateTime get today => BusinessDate.today(_clock()).calendar;

  /// [query] 的期間與篩選算出的概況；[compare] 時含上一期同期比較。
  Future<StudentOverview> overview(ReportQuery query,
      {bool compare = true}) async {
    final from = StudentOverviewService.fetchStart(query.period, compare: true);
    final key = '${from.value}|${query.period.to.value}';
    final future = _snapshots[key] ??= _fetch(from, query.period.to);
    final OverviewSnapshot snapshot;
    try {
      snapshot = await future;
    } catch (_) {
      if (identical(_snapshots[key], future)) _snapshots.remove(key);
      rethrow;
    }
    return StudentOverviewService.build(snapshot,
        period: query.period,
        compare: compare,
        asOf: today,
        filter: OverviewFilter(
            siteId: query.siteId, school: query.school, grade: query.grade));
  }

  Future<OverviewSnapshot> _fetch(BusinessDate from, BusinessDate to) async {
    final snapshot = await service.fetch(
        sites: sites,
        from: from,
        to: to,
        knownProfiles: _profiles,
        clock: _clock);
    if (!snapshot.profilesFailed) _profiles = snapshot.profiles;
    return snapshot;
  }

  /// 重新整理：下次讀取時重抓所有期間與學生主檔。
  void clear() {
    _snapshots.clear();
    _profiles = null;
  }
}
