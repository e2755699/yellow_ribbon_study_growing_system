import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/student_info/student_identity_card.dart';
import 'package:yellow_ribbon_study_growing_system/main/pages/student_detail_page/student_profile_overview.dart';
import 'package:widgetbook_gallery/gallery_environment.dart';
import 'package:widgetbook_gallery/usecases/student_components.dart';
import 'package:widgetbook_gallery/usecases/roster_components.dart';
import 'package:widgetbook_gallery/usecases/roster_live_preview.dart';
import 'package:widgetbook_gallery/usecases/monthly_reports.dart';
import 'package:widgetbook_gallery/usecases/student_overview.dart' as overview;

void main() {
  testWidgets('changing enrollment mode clears unrelated field validation',
      (tester) async {
    await tester.pumpWidget(const GalleryEnvironment(
        child: MaterialApp(home: Builder(builder: enrollmentChange))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('確認異動'));
    await tester.pumpAndSettle();
    expect(find.text('請選擇據點'), findsOneWidget);
    await tester.tap(find.text('轉換據點'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('核對歷史就讀期間').last);
    await tester.pumpAndSettle();
    expect(find.text('請選擇據點'), findsNothing);
    await tester.tap(find.text('確認異動'));
    await tester.pumpAndSettle();
    expect(find.text('請選擇就讀期間'), findsOneWidget);
    expect(find.text('至少 3 字，請記下核對依據'), findsOneWidget);
  });
  final cases = <String, WidgetBuilder>{
    'login action': loginAction,
    'submitting login': submittingLogin,
    'disabled login': disabledLogin,
    'privacy policy': privacyPolicy,
    'privacy action': privacyAction,
    'disabled privacy action': disabledPrivacyAction,
    'ribbon badges': ribbonBadges,
    'card': identityCard,
    'row': identityRow,
    'long card': identityLong,
    'directory': directoryReady,
    'directory loading': directoryLoading,
    'directory empty': directoryEmpty,
    'directory error': directoryError,
    'cached directory error': directoryCachedError,
    'profile': profileReady,
    'profile empty': profileEmpty,
    'profile loading': profileLoading,
    'profile error': profileError,
    'cached profile error': profileCachedError,
    'long motto': profileLong,
    'section': sectionCard,
    'form': formSection,
    'avatars': avatarDefaults,
    'avatar loading': avatarLoading,
    'avatar error': avatarError,
    'journey': studentJourney,
    'Unmarked attendance': attendanceUnmarked,
    'Readonly attendance': attendanceReadonly,
    'Unassessed performance': performanceUnassessed,
    'Assessed performance': performanceAssessed,
    'Readonly performance': performanceReadonly,
    'Long performance notes': performanceLong,
    'Daily attendance roster': dailyRosterReady,
    'Daily performance roster': dailyRosterPerformance,
    'Roster loading': dailyRosterLoading,
    'Roster empty': dailyRosterEmpty,
    'Roster error': dailyRosterError,
    'Roster saved with new edits': dailyRosterPendingEdits,
    'Roster save rejected': dailyRosterRejected,
    'Roster save unconfirmed': dailyRosterUnconfirmed,
    'Roster save confirmed': dailyRosterSaved,
    'Roster saving': dailyRosterSaving,
    'Orphan history': dailyRosterOrphan,
    'Editable record text': recordTextEditable,
    'Readonly record text': recordTextReadonly,
    'New enrollment fields': enrollmentNew,
    'Unknown enrollment start': enrollmentUnknown,
    'Enrollment saving': enrollmentSaving,
    'Transfer archive and correction': enrollmentChange,
    'Final attendance rate': statisticsFinal,
    'Provisional attendance rate': statisticsPending,
    'Insufficient historical evidence': statisticsUnknown,
    'Monthly history and growth': historyReady,
    'History loading': historyLoading,
    'History error': historyError,
    'History empty': historyEmpty,
    'Live roster': liveRoster,
    'Attendance chips': attendanceChips,
    'Disabled student actions': identityDisabled,
    'Monthly report ready': monthlyReady,
    'Monthly report loading': monthlyLoading,
    'Monthly report empty': monthlyEmpty,
    'Monthly report error': monthlyError,
    'Monthly report offline': monthlyOffline,
    'Monthly report exporting': monthlyExporting,
    'Monthly table markers': monthlyTable,
    'Monthly table long name': monthlyLong,
    'Admin sign in': adminSignIn,
    'Standalone admin chrome': adminChrome,
    'Overview month': overview.overviewMonth,
    'Overview week': overview.overviewWeek,
    'Overview single site': overview.overviewSite,
    'Overview loading': overview.overviewLoading,
    'Overview empty': overview.overviewEmpty,
    'Overview error': overview.overviewError,
    'Overview with AI ask': overview.overviewAsk,
    'Attendance report sick leave': overview.reportAttendance,
    'Leave report': overview.reportLeave,
    'Attention report': overview.reportAttention,
    'Absence alert report year': overview.reportAlerts,
    'Report filtered empty': overview.reportFilteredEmpty,
    'Report from AI question': overview.reportFromAi,
    'Ask idle': overview.askIdle,
    'Ask busy': overview.askBusy,
    'Ask unsupported': overview.askUnsupported,
    'Ask unavailable': overview.askUnavailable,
    'AI query banner': overview.aiBanner,
    'AI report layout': overview.aiLayout,
    'AI block trend': overview.aiBlockTrend,
    'AI block site comparison': overview.aiBlockSites,
    'AI block note': overview.aiBlockNote,
    'AI report busy': overview.aiViewBusy,
    'AI report failed': overview.aiViewFailed,
    'AI report with history': overview.aiViewReport,
    'Metric better': overview.metricBetter,
    'Metric worse': overview.metricWorse,
    'Metric no comparison': overview.metricNone,
    'Daily trend month': overview.trendMonth,
    'Monthly trend year': overview.trendYear,
    'Trend without records': overview.trendEmpty,
    'Attendance legend': overview.legend,
    'Leave share': overview.donut,
    'Leave share single category': overview.donutSingle,
    'Sparkline with gap': overview.sparkline,
    'Period week or month': overview.periodHome,
    'Period day to year': overview.periodReport,
    'Admin navigation demo': overview.navDemo,
    'Admin navigation monthly report': overview.navMonthly,
    'Notice loading': overview.noticeLoading,
    'Notice error retry': overview.noticeError,
    'Report table': overview.table,
    'Cell text with subtitle': overview.cell,
    'Status chips': overview.chips,
    'Site filter all sites': overview.siteField,
    'Update status': overview.updateStatus,
  };
  for (final entry in cases.entries) {
    testWidgets('${entry.key} renders offline in narrow Light and Dark',
        (tester) async {
      tester.view.physicalSize = const Size(507, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(GalleryEnvironment(
          child: MaterialApp(home: Builder(builder: entry.value))));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      if (entry.key == 'cached profile error') {
        expect(find.text('未能載入'), findsNothing);
        expect(find.text('${demoActivity().records.length} 筆'), findsOneWidget);
      }
      await tester.tap(find.text('Light'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text('Dark'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
      'published custom tokens reach card and profile across the journey',
      (tester) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GalleryEnvironment(
        child: MaterialApp(home: Builder(builder: studentJourney))));
    await tester.pumpAndSettle();
    final store =
        GalleryEnvironment.storeOf(tester.element(find.byType(ProductPreview)));
    final custom = store.active
        .duplicate(id: 'test-custom', name: '自訂驗證主題')
        .copyWith(light: {
      ...store.active.light,
      'primary': '#235F43'
    }, metrics: {
      ...store.active.metrics,
      'radiusMedium': 30,
      'titleSize': 24
    });
    store.acceptPublished(custom);
    store.select(custom.id);
    await tester.pumpAndSettle();
    final cardTheme =
        SystemTheme.of(tester.element(find.byType(StudentIdentityCard).first));
    expect(cardTheme.definition.id, custom.id);
    expect(cardTheme.metric('radiusMedium'), 30);
    expect(cardTheme.color('primary'), const Color(0xFF235F43));
    await tester.tap(find.text('林小禾'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentProfileOverview), findsOneWidget);
    final profileTheme =
        SystemTheme.of(tester.element(find.byType(StudentProfileOverview)));
    expect(profileTheme.definition.id, custom.id);
    expect(profileTheme.metric('titleSize'), 24);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentIdentityCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
