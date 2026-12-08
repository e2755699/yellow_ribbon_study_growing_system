import 'package:flutter/material.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/model/student/student_detail.dart';
import '../../../domain/model/student/student_grade.dart';

/// 調整據點學生順序（FB-A9 #40）。拖曳右側把手排序，儲存後學生資料與
/// 每日出席、表現的名冊都照這個順序，所有 iPad 同步；之後新加入的學生排在最後。
///
/// 畫面只保留調整中的順序；儲存或恢復失敗時留在原地、顯示錯誤，不丟掉調整。
class StudentOrderEditor extends StatefulWidget {
  const StudentOrderEditor(
      {super.key,
      required this.siteName,
      required this.students,
      required this.onSave,
      required this.onCancel,
      this.onReset});
  final String siteName;
  final List<StudentDetail> students;

  /// 回傳 true 代表已儲存。
  final Future<bool> Function(List<String> studentIds) onSave;
  final VoidCallback onCancel;

  /// 目前是手動順序時才提供，回傳 true 代表已恢復依年級、筆畫排序。
  final Future<bool> Function()? onReset;

  static const saveFailed = '順序沒有儲存成功，請檢查網路後再試一次。';

  /// iPad 以對話框顯示；窄視窗（分割畫面）改為全螢幕。
  static Future<void> show(BuildContext context,
      {required String siteName,
      required List<StudentDetail> students,
      required Future<bool> Function(List<String> studentIds) onSave,
      Future<bool> Function()? onReset}) {
    return showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final editor = StudentOrderEditor(
              siteName: siteName,
              students: students,
              onSave: onSave,
              onReset: onReset,
              onCancel: () => Navigator.of(dialogContext).pop());
          final size = MediaQuery.sizeOf(dialogContext);
          if (size.width < 600) return Dialog.fullscreen(child: editor);
          return Dialog(
              child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: 640, maxHeight: size.height * .85),
                  child: editor));
        });
  }

  @override
  State<StudentOrderEditor> createState() => _StudentOrderEditorState();
}

class _StudentOrderEditorState extends State<StudentOrderEditor> {
  late final List<StudentDetail> _order = List.of(widget.students);
  bool _busy = false;
  String? _error;

  bool get _changed {
    for (var i = 0; i < _order.length; i++) {
      if (_order[i].id != widget.students[i].id) return true;
    }
    return false;
  }

  Future<void> _run(Future<bool> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final saved = await action();
    if (!mounted) return;
    if (saved) {
      widget.onCancel();
    } else {
      setState(() {
        _busy = false;
        _error = StudentOrderEditor.saveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    return Material(
        type: MaterialType.transparency,
        child: SafeArea(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Padding(
                  padding: EdgeInsets.fromLTRB(gap * 1.5, gap * 1.5, gap, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('調整「${widget.siteName}」的學生順序',
                            style: TextStyle(
                                fontSize: ds.metric('titleSize'),
                                fontWeight: FontWeight.w700,
                                color: ds.color('primaryText'))),
                        SizedBox(height: gap / 2),
                        Text(
                            '按住右側把手上下拖曳。儲存後，學生資料與每日出席、表現的名冊都會照這個順序，所有 iPad 同步更新；之後新加入的學生排在最後。',
                            style: TextStyle(
                                fontSize: ds.metric('labelSize'),
                                color: ds.color('secondaryText'))),
                      ])),
              SizedBox(height: gap),
              Flexible(
                  child: ReorderableListView.builder(
                      key: const Key('student-order-list'),
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      padding: EdgeInsets.symmetric(horizontal: gap),
                      itemCount: _order.length,
                      onReorderItem: (from, to) {
                        if (_busy) return;
                        setState(() {
                          final item = _order.removeAt(from);
                          _order.insert(to, item);
                          _error = null;
                        });
                      },
                      itemBuilder: (context, index) =>
                          _row(context, index, _order[index]))),
              if (_error != null)
                Padding(
                    padding: EdgeInsets.fromLTRB(gap * 1.5, gap, gap * 1.5, 0),
                    child: Text(_error!,
                        style: TextStyle(
                            fontSize: ds.metric('labelSize'),
                            color: ds.color('error')))),
              Padding(
                  padding: EdgeInsets.all(gap),
                  child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: gap / 2,
                      runSpacing: gap / 2,
                      children: [
                        if (widget.onReset != null)
                          TextButton.icon(
                              key: const Key('student-order-reset'),
                              style: TextButton.styleFrom(
                                  minimumSize: const Size(44, 44)),
                              onPressed:
                                  _busy ? null : () => _run(widget.onReset!),
                              icon: const Icon(Icons.restart_alt_rounded),
                              label: const Text('恢復依年級、筆畫排序')),
                        TextButton(
                            style: TextButton.styleFrom(
                                minimumSize: const Size(44, 44)),
                            onPressed: _busy ? null : widget.onCancel,
                            child: const Text('取消')),
                        ElevatedButton(
                            key: const Key('student-order-save'),
                            style: ElevatedButton.styleFrom(
                                minimumSize: const Size(44, 48)),
                            onPressed: _busy || !_changed
                                ? null
                                : () => _run(() => widget.onSave([
                                      for (final s in _order)
                                        if (s.id != null) s.id!
                                    ])),
                            child: _busy
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Text('儲存順序')),
                      ])),
            ])));
  }

  Widget _row(BuildContext context, int index, StudentDetail student) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final grade = student.currentGrade;
    final detail = [
      if (grade != null && StudentGrade.isValid(grade))
        StudentGrade.label(grade),
      if (student.school.trim().isNotEmpty) student.school.trim(),
    ].join(' · ');
    return Padding(
        key: ValueKey(student.id),
        padding: EdgeInsets.only(bottom: gap / 2),
        child: DecoratedBox(
            decoration: BoxDecoration(
                color: ds.color('secondaryBackground'),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ds.color('border'))),
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(children: [
                  SizedBox(
                      width: 48,
                      child: Text('${index + 1}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: ds.metric('bodySize'),
                              fontWeight: FontWeight.w700,
                              color: ds.brandTone(700)))),
                  Expanded(
                      child: Padding(
                          padding: EdgeInsets.symmetric(vertical: gap / 2),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(student.name,
                                    style: TextStyle(
                                        fontSize: ds.metric('bodySize'),
                                        fontWeight: FontWeight.w600,
                                        color: ds.color('primaryText'))),
                                if (detail.isNotEmpty)
                                  Text(detail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: ds.metric('labelSize'),
                                          color: ds.color('secondaryText'))),
                              ]))),
                  ReorderableDragStartListener(
                      index: index,
                      enabled: !_busy,
                      child: Semantics(
                          label: '拖曳調整 ${student.name} 的順序',
                          child: SizedBox(
                              key: Key('student-order-handle-${student.id}'),
                              width: 56,
                              height: 56,
                              child: Icon(Icons.drag_handle_rounded,
                                  color: ds.color('secondaryText'))))),
                ]))));
  }
}
