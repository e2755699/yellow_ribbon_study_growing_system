import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../model/roster/roster_models.dart';
import '../../model/roster/student_overview.dart';
import '../../model/student/student_grade.dart';
import '../../repo/roster_repository.dart';
import '../../service/student_overview_service.dart';
import '../../utils/subscription_failure.dart';

class StudentOverviewState {
  const StudentOverviewState(
      {required this.period,
      required this.today,
      this.sites = const [],
      this.siteId,
      this.school,
      this.grade,
      this.category,
      this.overview,
      this.loading = true,
      this.refreshing = false,
      this.error,
      this.updatedAt,
      this.schools = const [],
      this.grades = const [],
      this.schoolsUnavailable = false});
  final OverviewPeriod period;

  /// 台灣日期的今天；未來日期不可切換、趨勢圖不畫未來。
  final DateTime today;
  final List<ClassSite> sites;

  /// null 表示全部授權據點。學校 '' 表示「未填學校」。
  final String? siteId, school, grade;

  /// 明細報表的分類篩選（例：病假、無故缺勤）；首頁不使用。
  final String? category;
  final StudentOverview? overview;
  final bool loading, refreshing;
  final String? error;
  final DateTime? updatedAt;
  final List<String> schools, grades;

  /// 學生主檔讀取失敗，學校篩選暫時停用。
  final bool schoolsUnavailable;

  bool get canGoNext => !period.next.start.isAfter(today);
  ClassSite? get site => sites.where((s) => s.id == siteId).firstOrNull;
  String get scopeLabel => site?.name ?? '全部據點';
}

/// 後台學生概況（首頁與明細報表共用）。
///
/// 權限與據點清單維持訂閱（量小且攸關權限）；出席與表現紀錄在進入時抓一次，
/// 之後每 [interval] 重抓，分頁隱藏時由畫面呼叫 [pause] 暫停（D11）。
class StudentOverviewCubit extends Cubit<StudentOverviewState> {
  StudentOverviewCubit(this.repository,
      {StudentProfileDirectory? profiles,
      this.compare = false,
      OverviewGranularity granularity = OverviewGranularity.week,
      OverviewPeriod? initialPeriod,
      String? initialSiteId,
      String? initialSchool,
      String? initialGrade,
      String? initialCategory,
      DateTime Function()? clock,
      this.interval = const Duration(minutes: 15)})
      : _clock = clock ?? DateTime.now,
        service = StudentOverviewService(repository, profiles: profiles),
        _initialSiteId = initialSiteId,
        super(_initial(granularity, clock ?? DateTime.now, initialCategory,
            initialPeriod, initialSchool, initialGrade));

  final RosterRepository repository;
  final StudentOverviewService service;

  /// 首頁需要上一期的比較值，因此一次讀取兩期。
  final bool compare;
  final Duration interval;
  final DateTime Function() _clock;
  final String? _initialSiteId;
  StreamSubscription<RosterAccess?>? _accessSub;
  StreamSubscription<List<ClassSite>>? _sitesSub;
  RosterAccess? _access;
  OverviewSnapshot? _snapshot;
  Map<String, StudentProfileFacts>? _profiles;
  Timer? _timer;
  int _request = 0;
  bool _paused = false;

  /// [period] 由首頁帶入明細頁，讓明細沿用首頁正在看的那一期；
  /// 學校、年級、分類由 AI 問句（WEB-A3）帶入，之後照常可改。
  static StudentOverviewState _initial(
      OverviewGranularity g,
      DateTime Function() clock,
      String? category,
      OverviewPeriod? period,
      String? school,
      String? grade) {
    final today = BusinessDate.today(clock()).calendar;
    return StudentOverviewState(
        period: period ?? OverviewPeriod(g, today),
        today: today,
        school: school,
        grade: grade,
        category: category);
  }

  /// 最近一次抓到的學生姓名；AI 問句送出前用來在本機遮蔽姓名（WEB-A3）。
  Iterable<String> get studentNames =>
      _snapshot?.names.values ?? const <String>[];

  void _emit(StudentOverviewState next) {
    if (!isClosed) emit(next);
  }

  StudentOverviewState _copy(
          {OverviewPeriod? period,
          List<ClassSite>? sites,
          String? Function()? siteId,
          String? Function()? school,
          String? Function()? grade,
          String? Function()? category,
          StudentOverview? Function()? overview,
          bool? loading,
          bool? refreshing,
          String? Function()? error,
          DateTime? updatedAt,
          List<String>? schools,
          List<String>? grades,
          bool? schoolsUnavailable}) =>
      StudentOverviewState(
          period: period ?? state.period,
          today: BusinessDate.today(_clock()).calendar,
          sites: sites ?? state.sites,
          siteId: siteId != null ? siteId() : state.siteId,
          school: school != null ? school() : state.school,
          grade: grade != null ? grade() : state.grade,
          category: category != null ? category() : state.category,
          overview: overview != null ? overview() : state.overview,
          loading: loading ?? state.loading,
          refreshing: refreshing ?? state.refreshing,
          error: error != null ? error() : state.error,
          updatedAt: updatedAt ?? state.updatedAt,
          schools: schools ?? state.schools,
          grades: grades ?? state.grades,
          schoolsUnavailable: schoolsUnavailable ?? state.schoolsUnavailable);

  void start() {
    _accessSub = repository.watchAccess().listen((access) {
      if (isClosed) return;
      _access = access;
      _request++;
      _timer?.cancel();
      _snapshot = null;
      _sitesSub?.cancel();
      if (access == null) {
        _emit(_copy(
            sites: const [],
            overview: () => null,
            loading: false,
            refreshing: false,
            error: () => '尚未取得據點權限，請確認帳號已獲授權。'));
        return;
      }
      _emit(_copy(overview: () => null, loading: true, error: () => null));
      _listenSites(access);
    }, onError: _fail);
  }

  void _listenSites(RosterAccess access) {
    _sitesSub = repository.watchSites().listen((sites) {
      if (isClosed || _access != access) return;
      final allowed =
          sites.where((s) => access.locationIds.contains(s.id)).toList();
      final previousIds = state.sites.map((s) => s.id).join('|');
      final wanted = state.siteId ?? _initialSiteId;
      final siteId = allowed.any((s) => s.id == wanted) ? wanted : null;
      _emit(_copy(sites: allowed, siteId: () => siteId));
      if (allowed.isEmpty) {
        _emit(_copy(
            overview: () => null, loading: false, error: () => '目前沒有可瀏覽的據點。'));
      } else if (_snapshot == null ||
          allowed.map((s) => s.id).join('|') != previousIds) {
        refresh();
      } else {
        _recompute();
      }
    }, onError: _fail);
  }

  /// 立即抓最新資料。[reloadProfiles] 會一併重讀學校等主檔欄位
  /// （主檔很少變動，定時更新時沿用前次結果以節省讀取）。
  Future<void> refresh({bool reloadProfiles = false}) async {
    final sites = state.sites;
    if (sites.isEmpty || _access == null || isClosed) return;
    final id = ++_request;
    _timer?.cancel();
    final period = state.period;
    _emit(_copy(loading: state.overview == null, refreshing: true));
    try {
      final snapshot = await service.fetch(
          sites: sites,
          // 含缺勤警報回看：跨週／跨月仍在持續的連續缺勤也要算進來。
          from: StudentOverviewService.fetchStart(period, compare: compare),
          to: period.to,
          knownProfiles: reloadProfiles ? null : _profiles,
          clock: _clock);
      if (id != _request || isClosed) return;
      _snapshot = snapshot;
      _profiles = snapshot.profilesFailed ? null : snapshot.profiles;
      _recompute(updatedAt: snapshot.fetchedAt, clearError: true);
    } catch (error) {
      if (id != _request || isClosed) return;
      _fail(error);
    } finally {
      if (id == _request && !isClosed) _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (_paused || isClosed) return;
    _timer = Timer(interval, refresh);
  }

  void _recompute({DateTime? updatedAt, bool clearError = false}) {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final overview = StudentOverviewService.build(snapshot,
        period: state.period,
        compare: compare,
        asOf: state.today,
        filter: OverviewFilter(
            siteId: state.siteId, school: state.school, grade: state.grade));
    final ids = {
      ...snapshot.attendance.map((r) => r.studentId),
      ...snapshot.performance.map((r) => r.studentId)
    };
    final schools =
        {for (final id in ids) snapshot.profiles[id]?.school ?? ''}.toList()
          ..sort((a, b) => a.isEmpty
              ? 1
              : b.isEmpty
                  ? -1
                  : a.compareTo(b));
    final grades = {
      for (final id in ids)
        if (snapshot.profiles[id]?.grade case final grade?) grade
    }.toList()
      ..sort((a, b) => _gradeOrder(a).compareTo(_gradeOrder(b)));
    _emit(_copy(
        overview: () => overview,
        loading: false,
        refreshing: false,
        updatedAt: updatedAt,
        error: clearError ? () => null : null,
        schools: snapshot.profilesFailed ? const [] : schools,
        grades: grades,
        schoolsUnavailable: snapshot.profilesFailed));
  }

  /// 年級依小一～高三排序；其他文字（例如「請更新年級」）排最後。
  static int _gradeOrder(String grade) {
    final index = StudentGrade.labels.indexOf(grade);
    return index < 0 ? StudentGrade.labels.length : index;
  }

  void _fail(Object error) {
    final denied = clearsSubscriptionData(error);
    if (denied) _snapshot = null;
    _emit(_copy(
        loading: false,
        refreshing: false,
        overview: denied ? () => null : null,
        error: () => denied ? '已失去資料存取權限，請重新登入或聯絡管理者。' : '資料讀取失敗，請檢查連線後重試。'));
  }

  void _changePeriod(OverviewPeriod period) {
    if (period == state.period) return;
    _request++;
    _snapshot = null;
    _emit(_copy(period: period, overview: () => null, loading: true));
    refresh();
  }

  void selectGranularity(OverviewGranularity granularity) {
    if (granularity == state.period.granularity) return;
    // 換粒度時以目前期間的最後一天為準，避免「本月」跳到別的月份。
    final anchor = state.period.to.calendar.isAfter(state.today)
        ? state.today
        : state.period.to.calendar;
    _changePeriod(OverviewPeriod(granularity, anchor));
  }

  void previousPeriod() => _changePeriod(state.period.previous);

  void nextPeriod() {
    if (state.canGoNext) _changePeriod(state.period.next);
  }

  void selectSite(String? siteId) {
    if (siteId != null && !state.sites.any((s) => s.id == siteId)) return;
    _emit(_copy(siteId: () => siteId));
    _recompute();
  }

  void selectSchool(String? school) {
    _emit(_copy(school: () => school));
    _recompute();
  }

  void selectGrade(String? grade) {
    _emit(_copy(grade: () => grade));
    _recompute();
  }

  void selectCategory(String? category) =>
      _emit(_copy(category: () => category));

  /// 分頁隱藏時暫停定時更新。
  void pause() {
    _paused = true;
    _timer?.cancel();
  }

  /// 分頁回到前景：超過更新間隔就立即重抓，否則排定剩餘時間。
  void resume() {
    if (!_paused) return;
    _paused = false;
    final updated = state.updatedAt;
    final elapsed = updated == null ? interval : _clock().difference(updated);
    if (elapsed >= interval) {
      refresh();
    } else {
      _timer?.cancel();
      _timer = Timer(interval - elapsed, refresh);
    }
  }

  /// 從明細報表或月報回到首頁：直接抓最新（D11「離開再進來」）。
  Future<void> reenter() {
    _paused = false;
    return refresh(reloadProfiles: true);
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _accessSub?.cancel();
    await _sitesSub?.cancel();
    return super.close();
  }
}
