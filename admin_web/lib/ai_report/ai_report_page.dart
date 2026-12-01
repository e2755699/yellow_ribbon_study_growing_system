import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/components/system_page.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme_scope.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/overview_report_source.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/student_overview_service.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_blocks.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/ai_report_view.dart';
import 'ai_report_session.dart';
import 'report_catalog.dart';

/// AI 報表頁（WEB-A4）。對話由開啟這頁的首頁建立並送出第一個問題；
/// 這頁負責顯示、追問、切換問題與重新整理資料。
class AiReportPage extends StatefulWidget {
  const AiReportPage({
    super.key,
    required this.session,
    required this.sites,
    required this.service,
    this.onOpenReport,
    this.clock,
  });
  final AiReportSession session;
  final List<ClassSite> sites;
  final StudentOverviewService service;
  final ValueChanged<ReportQuery>? onOpenReport;
  final DateTime Function()? clock;

  @override
  State<AiReportPage> createState() => _AiReportPageState();
}

class _AiReportPageState extends State<AiReportPage> {
  final _scaffold = GlobalKey<ScaffoldState>();
  late OverviewReportSource _source = _newSource();

  OverviewReportSource _newSource() => OverviewReportSource(
    service: widget.service,
    sites: widget.sites,
    clock: widget.clock,
  );

  @override
  Widget build(BuildContext context) => SystemThemeScope(
    builder: (context) => SystemPage(
      title: '黃絲帶管理後台',
      scaffoldKey: _scaffold,
      onBack: () => Navigator.of(context).pop(),
      child: ListenableBuilder(
        listenable: widget.session,
        builder: (context, _) {
          final session = widget.session;
          final entry = session.current;
          final surface = entry?.surface;
          return AiReportView(
            questions: [for (final e in session.entries) e.question],
            selected: session.selected,
            onSelect: session.select,
            onAsk: session.ask,
            busy: session.busy,
            message: entry?.error,
            onRetry: session.retry,
            reply: entry?.reply,
            onRefresh: () => setState(() => _source = _newSource()),
            report: surface == null
                ? null
                : AiReportQueryContext(
                    value: session.context,
                    child: AiReportScope(
                      source: _source,
                      sites: widget.sites,
                      onOpenReport: widget.onOpenReport,
                      child: A2uiSurface(
                        key: ObjectKey(surface),
                        surface: surface,
                      ),
                    ),
                  ),
          );
        },
      ),
    ),
  );
}
