import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_page_header.dart';
import '../../../design_system/presentation/system_theme.dart';
import 'overview_ask_bar.dart';
import 'overview_blocks.dart';

/// AI 報表頁（WEB-A4）：AI 用後台元件組出的報表，可接著問、切回之前的問題。
///
/// 只接收狀態與 callback；問 AI、解析 A2UI 在後台網站（admin_web）的 session，
/// [report] 是 AI 組出的畫面（A2UI surface）。
class AiReportView extends StatelessWidget {
  const AiReportView(
      {super.key,
      required this.questions,
      required this.onAsk,
      this.selected,
      this.onSelect,
      this.busy = false,
      this.message,
      this.onRetry,
      this.reply,
      this.report,
      this.onRefresh});

  /// 這次開啟後問過的問題，依時間排序。
  final List<String> questions;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final ValueChanged<String> onAsk;

  /// AI 處理中。
  final bool busy;

  /// 失敗說明；有 [onRetry] 時可重試同一個問題。
  final String? message;
  final VoidCallback? onRetry;

  /// AI 對選取問題的一兩句話回覆。
  final String? reply;
  final Widget? report;

  /// 重新讀取資料（AI 的版面不變）。
  final VoidCallback? onRefresh;

  static const followUps = ['改成上週', '加上各據點比較', '只看病假'];

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final Widget body;
    if (report == null && busy) {
      body = Container(
          key: const ValueKey('ai-report-busy'),
          decoration: ds.cardDecoration,
          child: const OverviewNotice(
              message: 'AI 正在組報表…', icon: Icons.auto_awesome, busy: true));
    } else if (report == null && message != null) {
      body = Container(
          key: const ValueKey('ai-report-failed'),
          decoration: ds.cardDecoration,
          child: OverviewNotice(
              message: message!,
              icon: Icons.cloud_off_outlined,
              actionLabel: onRetry == null ? null : '重試',
              onAction: onRetry));
    } else if (report == null) {
      body = Container(
          decoration: ds.cardDecoration,
          child: const OverviewNotice(
              message: '輸入問題，AI 會組出一頁報表。', icon: Icons.auto_awesome));
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (reply != null && reply!.trim().isNotEmpty)
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: Text(reply!.trim(),
                key: const ValueKey('ai-report-reply'),
                style: TextStyle(
                    fontSize: ds.metric('bodySize'),
                    color: ds.color('secondaryText'),
                    height: 1.5)),
          ),
        report!,
      ]);
    }
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(bottom: gap * 2),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SystemPageHeader(
              title: 'AI 報表', subtitle: '用一句話描述想看的報表，AI 用後台的圖表與表格組成一頁。'),
          SystemPageInfoBar(
              label: '只把問題文字送給 AI；數字由後台依你的權限計算',
              trailing: onRefresh == null
                  ? null
                  : TextButton.icon(
                      onPressed: busy ? null : onRefresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('重新整理'))),
          OverviewAskBar(
              key: const ValueKey('ai-report-ask'),
              title: questions.isEmpty ? '用一句話找報表' : '接著問',
              examples: questions.isEmpty
                  ? OverviewAskBar.defaultExamples
                  : followUps,
              busy: busy,
              message: report == null ? null : message,
              messageTone: 'warning',
              onAsk: onAsk),
          if (questions.length > 1) ...[
            SizedBox(height: gap),
            Wrap(spacing: gap / 2, runSpacing: gap / 2, children: [
              for (var i = 0; i < questions.length; i++)
                ChoiceChip(
                    key: ValueKey('ai-report-question-$i'),
                    label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(questions[i],
                            overflow: TextOverflow.ellipsis)),
                    selected: i == selected,
                    onSelected:
                        onSelect == null || busy ? null : (_) => onSelect!(i)),
            ]),
          ],
          SizedBox(height: gap),
          body,
        ]),
      ),
    );
  }
}
