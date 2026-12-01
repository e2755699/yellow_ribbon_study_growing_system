import 'dart:async';
import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:yellow_ribbon_study_growing_system/admin/gemini_client.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/report_query.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/overview/overview_ask_bar.dart';
import 'a2ui_reply.dart';
import 'report_catalog.dart';

/// 一個問題與 AI 組出的報表。
class AiReportEntry {
  AiReportEntry(this.question);
  final String question;
  SurfaceModel<ComponentImplementation>? surface;
  String reply = '';
  String? error;
}

/// AI 報表的一次對話（WEB-A4）。
///
/// 問題（姓名先遮蔽）送給 Gemini，a2ui_agent 解析回覆中的 A2UI 訊息，
/// a2ui_core 建立 surface。每個問題建立新的 surface，之前的可切回。
class AiReportSession extends ChangeNotifier {
  AiReportSession({required this.client, required this.context})
    : catalog = buildReportCatalog(context) {
    _agent =
        A2uiGenerator(
          catalogs: [CatalogConfig(catalog)],
          inferenceFormatFactory: const DirectJsonFormatFactory(),
        ).createProcessor(
          A2uiRendererCapabilities.forCatalogIds([
            reportCatalogId,
          ], version: A2uiProtocolVersion.v1_0),
        );
    _state = _agent.createState();
    processor = MessageProcessor<ComponentImplementation>(
      catalogs: [catalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
      validationConfig: ValidationConfig.relaxed,
    );
    processor.model.onSurfaceCreated.subscribe((surface) {
      _current?.surface ??= surface;
    });
  }

  final GeminiClient client;
  final ReportQueryContext context;
  final CatalogImplementation catalog;
  late final A2uiRequestProcessor _agent;
  late final RendererState _state;
  late final MessageProcessor<ComponentImplementation> processor;

  final List<AiReportEntry> entries = [];
  int? selected;
  bool busy = false;
  final List<GeminiTurn> _turns = [];
  AiReportEntry? _current;
  int _surfaceCount = 0;
  bool _disposed = false;

  static const parseFailedMessage = 'AI 這次沒有組出報表，請換個說法再試一次。';

  /// 保留最近幾輪對話，讓追問有上下文又不讓提示詞無限變長。
  static const keptTurns = 6;

  AiReportEntry? get current => selected == null ? null : entries[selected!];

  String get systemPrompt =>
      '${instructions(context.today)}\n\n'
      '${_agent.promptSnippet}';

  Future<void> ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || busy || _disposed) return;
    final entry = AiReportEntry(
      text.length > OverviewAskBar.maxLength
          ? text.substring(0, OverviewAskBar.maxLength)
          : text,
    );
    entries.add(entry);
    selected = entries.length - 1;
    await _run(entry);
  }

  /// 重試失敗的問題。
  Future<void> retry() async {
    final entry = current;
    if (entry == null || entry.surface != null || busy) return;
    entry.error = null;
    entry.reply = '';
    await _run(entry);
  }

  void select(int index) {
    if (index < 0 || index >= entries.length || busy) return;
    selected = index;
    _notify();
  }

  Future<void> _run(AiReportEntry entry) async {
    busy = true;
    _notify();
    try {
      // 回覆無法組成報表時自動再問一次（每次用新的 surfaceId），仍失敗才顯示說明。
      for (var attempt = 1; attempt <= 2 && !_disposed; attempt++) {
        entry
          ..error = null
          ..reply = '';
        // surfaceId 由 App 指定、每次遞增，重試或追問都不會撞到已建立的 surface。
        final userTurn =
            '${ReportQueryParser.maskNames(entry.question, context.studentNames)}'
            '\n\n（這份報表的 surfaceId 用 report-${++_surfaceCount}）';
        final reply = normalizeComponentIds(
          await client.generate(systemPrompt, [
            ..._turns,
            (fromUser: true, text: userTurn),
          ]),
        );
        if (_disposed) return;
        _apply(entry, reply);
        if (entry.surface != null) {
          _turns
            ..add((fromUser: true, text: userTurn))
            ..add((fromUser: false, text: reply));
          if (_turns.length > keptTurns) {
            _turns.removeRange(0, _turns.length - keptTurns);
          }
          return;
        }
      }
    } catch (_) {
      entry.error = OverviewAskBar.unavailableMessage;
    } finally {
      _current = null;
      busy = false;
      _notify();
    }
  }

  /// 解析一份回覆：文字放進 [AiReportEntry.reply]，A2UI 訊息交給 processor。
  void _apply(AiReportEntry entry, String reply) {
    _current = entry;
    try {
      for (final part in _agent.parseResponse(reply, state: _state)) {
        switch (part) {
          case TextPart(:final String text):
            entry.reply += text;
          case A2uiPart(:final List<AgentToRendererMessage> a2ui):
            for (final message in a2ui) {
              processor.processMessages(
                AgentToRendererMessagePayload.of(message),
              );
            }
        }
      }
    } catch (_) {
      entry.error = parseFailedMessage;
    }
    if (entry.surface == null) entry.error ??= parseFailedMessage;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    processor.dispose();
    super.dispose();
  }

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  /// 系統提示詞中的角色與規則；a2ui_agent 另外附上 A2UI 格式與目錄。
  static String instructions(DateTime today) {
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${today.year}-${two(today.month)}-${two(today.day)}';
    return '''
你是學習輔導機構後台的報表助理。使用者用一句話描述想看的報表，你用 A2UI 組出一頁報表。
今天是 $date（星期${_weekdays[today.weekday - 1]}）。一週從星期一開始。

規則：
- 先用一兩句繁體中文說明這份報表看什麼，再輸出一個 A2UI 區塊。每次都用 createSurface 建立新的 surface，surfaceId 用使用者訊息最後指定的值，catalogId 用 $reportCatalogId。根元件 id 為 root、元件為 ReportPage。
- 只用目錄中的元件。元件 id 只能用英文字母、數字與底線（例如 tile_absent），不可有連字號。標題與說明文字不可寫統計數字或學生姓名；所有數字由 App 計算。
- 期間：granularity 為 day／week／month／year；anchorDate 是期間內任一天（YYYY-MM-DD）。「今天」用今天；「本週／這週」week＋今天；「上週」week＋7 天前；「這個月」month＋今天；「上個月」month＋上個月任一天；「今年」year＋今天；指定月份用該月 1 日，未說年份取今天以前最近的那個月。沒提到期間用 month＋今天。
- site、school、grade 只能從選項挑，問題沒提到就省略。category 只填該 kind 有的分類鍵值。
- 依問題挑 2～6 個區塊：出席率或人次用 MetricTile（可並排多個）；趨勢用 AttendanceTrend；請假比例用 LeaveShare；比較據點用 SiteComparison；要名單用 ReportTable（請假名單 kind=leave，出缺勤 attendance，需要關注 attention，連續缺課 alerts）。有 ReportTable 時在最後加一個參數相同的 OpenReport。
- 報表回答不了的問題（成績、作業、家長聯絡、與出缺勤和表現無關）：ReportPage 只放一個 Note，說明做不到並舉一個可以改問的例子。
- 使用者追問（例如「改成上週」「只看病假」）時，沿用上一份報表的區塊，只改被要求的部分，並建立新的 surface。
- 「某位學生」是已遮蔽的姓名；報表沒有單一學生的查詢，改用最接近的報表。''';
  }
}
