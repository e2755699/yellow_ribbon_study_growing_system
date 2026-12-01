import 'package:flutter/material.dart';
import '../../../design_system/presentation/system_theme.dart';
import 'overview_blocks.dart';

/// 首頁「用一句話找報表」輸入列（WEB-A3）。
///
/// 只負責輸入與顯示狀態；送出後由頁面開啟 AI 報表（WEB-A4）。
class OverviewAskBar extends StatefulWidget {
  const OverviewAskBar(
      {super.key,
      required this.onAsk,
      this.busy = false,
      this.message,
      this.messageTone = 'info',
      this.onDismissMessage,
      this.examples = defaultExamples,
      this.initialText,
      this.title = '用一句話找報表'});
  final ValueChanged<String> onAsk;

  /// AI 解讀中：輸入與送出停用、按鈕顯示進度。
  final bool busy;

  /// 做不到的原因（info）或服務失敗（warning）。
  final String? message;
  final String messageTone;
  final VoidCallback? onDismissMessage;
  final List<String> examples;

  /// Widgetbook 與測試預填文字用。
  final String? initialText;
  final String title;

  static const defaultExamples = ['東區上個月請病假的學生', '今年誰最需要關注', '這週有誰連續缺課'];
  static const maxLength = 200;

  /// AI 服務無法使用時的說明（WEB-A3／A4 共用）。
  static const unavailableMessage = 'AI 暫時無法使用，請稍後重試，或改用首頁卡片的「查看報表」。';

  @override
  State<OverviewAskBar> createState() => _OverviewAskBarState();
}

class _OverviewAskBarState extends State<OverviewAskBar> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _controller
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  bool get _canSubmit => !widget.busy && _controller.text.trim().isNotEmpty;

  void _submit() {
    if (_canSubmit) widget.onAsk(_controller.text.trim());
  }

  void _example(String text) {
    if (widget.busy) return;
    _controller.text = text;
    widget.onAsk(text);
  }

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final field = TextField(
        key: const ValueKey('overview-ask-field'),
        controller: _controller,
        enabled: !widget.busy,
        maxLength: OverviewAskBar.maxLength,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
            hintText: '例如：${widget.examples.first}',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _controller.text.isEmpty || widget.busy
                ? null
                : IconButton(
                    key: const ValueKey('overview-ask-clear'),
                    tooltip: '清除',
                    onPressed: _controller.clear,
                    icon: const Icon(Icons.close)),
            counterText: ''));
    final button = FilledButton.icon(
        key: const ValueKey('overview-ask-submit'),
        onPressed: _canSubmit ? _submit : null,
        style: FilledButton.styleFrom(minimumSize: const Size(132, 48)),
        icon: widget.busy
            ? SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: ds.color('secondaryText')))
            : const Icon(Icons.auto_awesome),
        label: Text(widget.busy ? 'AI 解讀中…' : '找報表'));
    return Container(
      decoration: ds.cardDecoration,
      padding: EdgeInsets.all(gap),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          DecoratedBox(
              decoration: BoxDecoration(
                  color: ds.surfaceTone(100), shape: BoxShape.circle),
              child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(Icons.auto_awesome,
                      size: 20, color: ds.brandTone(700)))),
          SizedBox(width: gap * .75),
          Expanded(
              child: Text(widget.title,
                  style: TextStyle(
                      fontSize: ds.metric('bodySize'),
                      fontWeight: FontWeight.w700,
                      color: ds.color('primaryText')))),
        ]),
        SizedBox(height: gap * .75),
        LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 560
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: field),
                    SizedBox(width: gap),
                    button,
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [field, SizedBox(height: gap / 2), button])),
        SizedBox(height: gap * .75),
        Wrap(
            spacing: gap / 2,
            runSpacing: gap / 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('試試：',
                  style: TextStyle(
                      fontSize: ds.metric('labelSize'),
                      color: ds.color('secondaryText'))),
              for (final example in widget.examples)
                ActionChip(
                    key: ValueKey('overview-ask-example-$example'),
                    label: Text(example),
                    onPressed: widget.busy ? null : () => _example(example)),
            ]),
        if (widget.message != null) ...[
          SizedBox(height: gap * .75),
          _AskMessage(
              message: widget.message!,
              toneKey: widget.messageTone,
              onDismiss: widget.onDismissMessage),
        ],
        SizedBox(height: gap * .75),
        Text('只會把問題文字送給 AI，學生姓名會先在瀏覽器內遮蔽；資料仍依你的帳號權限查詢。',
            style: TextStyle(
                fontSize: ds.metric('labelSize'),
                color: ds.color('secondaryText'),
                height: 1.5)),
      ]),
    );
  }
}

class _AskMessage extends StatelessWidget {
  const _AskMessage(
      {required this.message, required this.toneKey, this.onDismiss});
  final String message, toneKey;
  final VoidCallback? onDismiss;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return Container(
      key: const ValueKey('overview-ask-message'),
      padding: EdgeInsets.only(left: gap),
      decoration: BoxDecoration(
          color: ds.statusSurface(toneKey), borderRadius: ds.cardRadius),
      child: Row(children: [
        Icon(
            toneKey == 'warning'
                ? Icons.cloud_off_outlined
                : Icons.info_outline,
            size: 20,
            color: ds.color('primaryText')),
        SizedBox(width: gap / 2),
        Expanded(
            child: Padding(
                padding: EdgeInsets.symmetric(vertical: gap / 2),
                child: Text(message,
                    style: TextStyle(
                        fontSize: ds.metric('bodySize'),
                        color: ds.color('primaryText'))))),
        if (onDismiss != null)
          IconButton(
              tooltip: '關閉',
              onPressed: onDismiss,
              icon: const Icon(Icons.close)),
      ]),
    );
  }
}

/// 明細頁上方的「AI 理解成」說明：原問句與 AI 帶入的篩選。從 AI 報表（WEB-A4）
/// 的「開啟完整報表」進來時沒有問句，標題改為「從 AI 報表開啟」。
class OverviewAiQueryBanner extends StatelessWidget {
  const OverviewAiQueryBanner(
      {super.key,
      required this.question,
      required this.labels,
      this.onDismiss});
  final String question;
  final List<String> labels;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return Container(
      key: const ValueKey('overview-ai-banner'),
      padding: EdgeInsets.fromLTRB(gap, gap * .75, gap / 2, gap * .75),
      decoration: BoxDecoration(
          color: ds.surfaceTone(50),
          borderRadius: ds.cardRadius,
          border: Border.fromBorderSide(ds.cardBorder)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.only(top: 2),
            child:
                Icon(Icons.auto_awesome, size: 20, color: ds.brandTone(700))),
        SizedBox(width: gap * .75),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(question.isEmpty ? '從 AI 報表開啟' : '「$question」',
                style: TextStyle(
                    fontSize: ds.metric('bodySize'),
                    fontWeight: FontWeight.w700,
                    color: ds.color('primaryText'))),
            SizedBox(height: gap / 2),
            Wrap(
                spacing: gap / 2,
                runSpacing: gap / 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('AI 理解成',
                      style: TextStyle(
                          fontSize: ds.metric('labelSize'),
                          color: ds.color('secondaryText'))),
                  for (final label in labels) OverviewStatusChip(label),
                ]),
            SizedBox(height: gap / 2),
            Text('不對的話，直接用下方篩選調整，或回首頁換個問法。',
                style: TextStyle(
                    fontSize: ds.metric('labelSize'),
                    color: ds.color('secondaryText'))),
          ]),
        ),
        if (onDismiss != null)
          IconButton(
              tooltip: '關閉',
              onPressed: onDismiss,
              icon: const Icon(Icons.close)),
      ]),
    );
  }
}
