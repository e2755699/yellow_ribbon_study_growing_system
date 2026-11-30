import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get_it/get_it.dart';
import 'admin/download_pdf.dart';
import 'admin/student_overview_demo.dart';
import 'admin/students_repo_profile_directory.dart';
import 'backend/firebase/firebase_config.dart';
import 'design_system/application/design_system_store.dart';
import 'design_system/data/firebase_design_system_repository.dart';
import 'design_system/data/memory_design_system_repository.dart';
import 'design_system/presentation/components/system_page.dart';
import 'design_system/presentation/system_theme.dart';
import 'design_system/presentation/system_theme_scope.dart';
import 'domain/bloc/monthly_attendance_cubit/monthly_attendance_cubit.dart';
import 'domain/bloc/student_overview_cubit/student_overview_cubit.dart';
import 'domain/model/roster/student_overview.dart';
import 'domain/repo/firebase_roster_repository.dart';
import 'domain/repo/memory_roster_repository.dart';
import 'domain/repo/roster_repository.dart';
import 'domain/repo/students_repo.dart';
import 'domain/service/monthly_attendance_pdf.dart';
import 'domain/service/student_overview_service.dart';
import 'main/components/overview/overview_controls.dart';
import 'main/components/overview/student_overview_report_view.dart';
import 'main/components/overview/student_overview_view.dart';
import 'main/components/reports/admin_login_view.dart';
import 'main/components/reports/monthly_attendance_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Use the bundled CJK font for the standalone web runtime's default family.
  // The regular App entrypoint and its existing typography are unaffected.
  final font = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/fonts/report/NotoSansTC-Regular.ttf'));
  await font.load();
  await initFirebase();
  final demo = Uri.base.queryParameters['demo'] == '1';
  final store = DesignSystemStore(demo
      ? MemoryDesignSystemRepository()
      : FirebaseDesignSystemRepository(
          FirebaseFirestore.instance, FirebaseAuth.instance));
  GetIt.I.registerSingleton<DesignSystemStore>(store);
  await store.start();
  runApp(_AdminApp(store: store, initialDemo: demo));
}

class _AdminApp extends StatefulWidget {
  const _AdminApp({required this.store, required this.initialDemo});
  final DesignSystemStore store;
  final bool initialDemo;
  @override
  State<_AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<_AdminApp> {
  late bool demo = widget.initialDemo;
  bool dark = false;
  void changeDemo(bool value) => setState(() => demo = value);
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) => MaterialApp(
            title: '黃絲帶管理後台',
            debugShowCheckedModeBanner: false,
            theme: SystemTheme(widget.store.active, false).materialTheme(),
            darkTheme: SystemTheme(widget.store.active, true).materialTheme(),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            locale: const Locale('zh', 'TW'),
            supportedLocales: const [Locale('zh', 'TW')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate
            ],
            home: demo
                ? _AdminHome(
                    key: const ValueKey('demo'),
                    demo: true,
                    onTheme: () => setState(() => dark = !dark),
                    onExit: () => changeDemo(false))
                : StreamBuilder<User?>(
                    stream: FirebaseAuth.instance.authStateChanges(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Scaffold(
                            body: Center(child: CircularProgressIndicator()));
                      }
                      if (snapshot.data == null) {
                        return AdminLoginView(
                            onDemo: () => changeDemo(true),
                            onLogin: (email, password) async {
                              try {
                                await FirebaseAuth.instance
                                    .signInWithEmailAndPassword(
                                        email: email, password: password)
                                    .timeout(const Duration(seconds: 60));
                                return null;
                              } on FirebaseAuthException catch (error) {
                                return switch (error.code) {
                                  'invalid-credential' ||
                                  'wrong-password' ||
                                  'user-not-found' =>
                                    '帳號或密碼不正確。',
                                  'too-many-requests' => '登入嘗試次數過多，請稍後重試。',
                                  'network-request-failed' => '網路連線失敗，請檢查連線。',
                                  _ => '無法登入，請確認帳號與連線。'
                                };
                              } catch (_) {
                                return '登入尚未完成，請稍後重試。';
                              }
                            });
                      }
                      return _AdminHome(
                          key: ValueKey(snapshot.data!.uid),
                          demo: false,
                          onTheme: () => setState(() => dark = !dark),
                          onExit: () => FirebaseAuth.instance.signOut());
                    }),
          ));
}

/// 登入後的後台：首頁為學生概況，導覽列可切到月出席報表（WEB-A2）。
///
/// 學生概況在進入時與每 15 分鐘抓一次資料；切到月報或明細報表時暫停，
/// 回到首頁立即重抓。月出席報表沿用原本的即時訂閱，不在本次範圍。
class _AdminHome extends StatefulWidget {
  const _AdminHome(
      {super.key,
      required this.demo,
      required this.onExit,
      required this.onTheme});
  final bool demo;
  final VoidCallback onExit, onTheme;
  @override
  State<_AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<_AdminHome> {
  final _scaffold = GlobalKey<ScaffoldState>();
  late final StudentOverviewDemo? _demo =
      widget.demo ? studentOverviewDemo() : null;
  late final RosterRepository _repository = _demo?.repository() ??
      FirebaseRosterRepository(
          FirebaseFirestore.instance, FirebaseAuth.instance);
  late final StudentProfileDirectory _profiles = _demo?.profileDirectory ??
      StudentsRepoProfileDirectory(StudentsRepo(roster: _repository));
  AdminSection _section = AdminSection.overview;

  /// 明細頁開著時首頁維持暫停，分頁回到前景也不恢復，避免背景重複讀取。
  bool _reportOpen = false;

  @override
  void dispose() {
    if (_repository is FirebaseRosterRepository) {
      (_repository as FirebaseRosterRepository).dispose();
    } else if (_repository is MemoryRosterRepository) {
      (_repository as MemoryRosterRepository).events.close();
    }
    super.dispose();
  }

  Widget _navigation(BuildContext context) => AdminNavigationBar(
      selected: _section,
      demo: widget.demo,
      onTheme: widget.onTheme,
      onExit: widget.onExit,
      onSelect: (section) {
        if (section == _section) return;
        final overview = context.read<StudentOverviewCubit>();
        if (section == AdminSection.overview) {
          overview.reenter();
        } else {
          overview.pause();
        }
        setState(() => _section = section);
      });

  Future<void> _openReport(
      BuildContext context, OverviewReportKind kind) async {
    final overview = context.read<StudentOverviewCubit>();
    overview.pause();
    setState(() => _reportOpen = true);
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => _OverviewReportPage(
            kind: kind,
            repository: _repository,
            profiles: _profiles,
            period: overview.state.period,
            siteId: overview.state.siteId)));
    if (!mounted) return;
    setState(() => _reportOpen = false);
    overview.reenter();
  }

  @override
  Widget build(BuildContext context) => BlocProvider(
      create: (_) => StudentOverviewCubit(_repository,
          profiles: _profiles,
          compare: true,
          granularity: OverviewGranularity.month)
        ..start(),
      child: _OverviewLifecycle(
          active: _section == AdminSection.overview && !_reportOpen,
          child: SystemThemeScope(
              builder: (context) => SystemPage(
                  title: '黃絲帶管理後台',
                  scaffoldKey: _scaffold,
                  showBackButton: false,
                  child: _section == AdminSection.overview
                      ? BlocBuilder<StudentOverviewCubit, StudentOverviewState>(
                          builder: (context, state) {
                          final cubit = context.read<StudentOverviewCubit>();
                          return StudentOverviewView(
                              state: state,
                              navigation: _navigation(context),
                              onGranularity: cubit.selectGranularity,
                              onPrevious: cubit.previousPeriod,
                              onNext: cubit.nextPeriod,
                              onSite: cubit.selectSite,
                              onRefresh: cubit.refresh,
                              onOpenReport: (kind) =>
                                  _openReport(context, kind));
                        })
                      : _monthlyReport(context)))));

  Widget _monthlyReport(BuildContext context) => BlocProvider(
      create: (_) => MonthlyAttendanceCubit(_repository)..start(),
      child: BlocConsumer<MonthlyAttendanceCubit, MonthlyAttendanceState>(
        listenWhen: (previous, current) =>
            previous.exportError != current.exportError &&
            current.exportError != null,
        listener: (context, state) => ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(state.exportError!))),
        builder: (context, state) {
          final cubit = context.read<MonthlyAttendanceCubit>();
          return MonthlyAttendanceView(
              state: state,
              demo: widget.demo,
              navigation: _navigation(context),
              onMonth: cubit.selectMonth,
              onSite: cubit.selectSite,
              onRetry: cubit.retry,
              onDownload: () => cubit.download(
                  (report) async => MonthlyAttendancePdf.build(
                      report,
                      await rootBundle
                          .load('assets/fonts/report/NotoSansTC-Regular.ttf')),
                  downloadPdf));
        },
      ));
}

/// 瀏覽器分頁隱藏時暫停學生概況的定時更新，回到前景時補抓。
class _OverviewLifecycle extends StatefulWidget {
  const _OverviewLifecycle({required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<_OverviewLifecycle> createState() => _OverviewLifecycleState();
}

class _OverviewLifecycleState extends State<_OverviewLifecycle> {
  late final AppLifecycleListener _listener = AppLifecycleListener(
      onHide: () => context.read<StudentOverviewCubit>().pause(),
      onShow: () {
        if (widget.active) context.read<StudentOverviewCubit>().resume();
      });

  @override
  void initState() {
    super.initState();
    _listener; // 只註冊生命週期監聽，不在這裡載入資料。
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 首頁卡片「查看報表」的明細頁；返回時由首頁重抓最新資料。
class _OverviewReportPage extends StatefulWidget {
  const _OverviewReportPage(
      {required this.kind,
      required this.repository,
      required this.profiles,
      required this.period,
      required this.siteId});
  final OverviewReportKind kind;
  final RosterRepository repository;
  final StudentProfileDirectory profiles;

  /// 首頁正在看的期間；明細頁從這一期開始。
  final OverviewPeriod period;
  final String? siteId;
  @override
  State<_OverviewReportPage> createState() => _OverviewReportPageState();
}

class _OverviewReportPageState extends State<_OverviewReportPage> {
  final _scaffold = GlobalKey<ScaffoldState>();
  @override
  Widget build(BuildContext context) => BlocProvider(
      create: (_) => StudentOverviewCubit(widget.repository,
          profiles: widget.profiles,
          initialPeriod: widget.period,
          initialSiteId: widget.siteId)
        ..start(),
      child: _OverviewLifecycle(
          active: true,
          child: SystemThemeScope(
              builder: (context) => SystemPage(
                  title: '黃絲帶管理後台',
                  scaffoldKey: _scaffold,
                  onBack: () => Navigator.of(context).pop(),
                  child:
                      BlocBuilder<StudentOverviewCubit, StudentOverviewState>(
                          builder: (context, state) {
                    final cubit = context.read<StudentOverviewCubit>();
                    return StudentOverviewReportView(
                        kind: widget.kind,
                        state: state,
                        onGranularity: cubit.selectGranularity,
                        onPrevious: cubit.previousPeriod,
                        onNext: cubit.nextPeriod,
                        onSite: cubit.selectSite,
                        onSchool: cubit.selectSchool,
                        onGrade: cubit.selectGrade,
                        onCategory: cubit.selectCategory,
                        onRefresh: cubit.refresh,
                        onClearFilters: () {
                          cubit.selectSite(null);
                          cubit.selectSchool(null);
                          cubit.selectGrade(null);
                          cubit.selectCategory(null);
                        });
                  })))));
}
