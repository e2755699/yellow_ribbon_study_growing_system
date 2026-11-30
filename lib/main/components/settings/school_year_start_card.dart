import 'package:flutter/material.dart';

import '../../../design_system/presentation/components/system_section_card.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/model/student/student_grade.dart';

/// 年級升級日（開學日）設定卡（FB-A10 #51）。
///
/// 只負責畫面；讀取、權限與儲存由頁面的 Cubit 處理，所以 Widgetbook 可以直接用假資料展示。
class SchoolYearStartCard extends StatelessWidget {
  const SchoolYearStartCard(
      {super.key,
      required this.saved,
      required this.draft,
      required this.today,
      this.onChanged,
      this.onSave,
      this.saving = false,
      this.error});

  /// 雲端目前的設定與畫面上的草稿。
  final SchoolYearStart saved, draft;

  /// 台灣日期 `YYYY-MM-DD`，用來算目前學年度與下次升級日。
  final String today;
  final ValueChanged<SchoolYearStart>? onChanged;
  final VoidCallback? onSave;
  final bool saving;
  final String? error;

  bool get _dirty => draft != saved;

  /// [start] 之後（不含今天）第一個升級日。
  static DateTime nextPromotion(String today, SchoolYearStart start) {
    final date = DateTime.parse(today);
    final thisYear = DateTime(date.year, start.month, start.day);
    return thisYear.isAfter(date)
        ? thisYear
        : DateTime(date.year + 1, start.month, start.day);
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pick(BuildContext context) async {
    // 用平年選月日，2 月 29 日選不到，避免平年沒有升級日。
    final chosen = await showDatePicker(
        context: context,
        helpText: '選擇每年的升級日',
        initialDate: DateTime(2027, draft.month, draft.day),
        firstDate: DateTime(2027, 1, 1),
        lastDate: DateTime(2027, 12, 31));
    if (chosen != null) {
      onChanged?.call(SchoolYearStart(chosen.month, chosen.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context);
    final gap = ds.metric('spaceMedium');
    final schoolYear = StudentGrade.schoolYearOf(today, draft);
    final next = nextPromotion(today, draft);
    final secondary = TextStyle(
        color: ds.color('secondaryText'), fontSize: ds.metric('labelSize'));
    final body = TextStyle(
        color: ds.color('primaryText'), fontSize: ds.metric('bodySize'));
    final busy = saving || onChanged == null;
    return SystemSectionCard(
      key: const Key('school-year-start-card'),
      title: '年級升級日（開學日）',
      icon: Icons.school_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('每年到了這一天，所有學生自動升一個年級，老師不用重新填年級。', style: body),
        SizedBox(height: gap),
        Wrap(
            spacing: gap,
            runSpacing: gap / 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                  key: const Key('school-year-start-pick'),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: busy ? null : () => _pick(context),
                  icon: const Icon(Icons.calendar_month),
                  label: Text('每年 ${draft.label}')),
              Text(_dirty ? '尚未儲存' : '已儲存',
                  style: secondary.copyWith(
                      color: _dirty
                          ? ds.color('warning')
                          : ds.color('secondaryText'))),
            ]),
        SizedBox(height: gap / 2),
        Text(
            '依這個日期，今天屬於 $schoolYear 學年度；'
            '下次升級是 ${_date(next)}。',
            style: secondary),
        if (error != null) ...[
          SizedBox(height: gap / 2),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.error_outline, size: 20, color: ds.color('error')),
            SizedBox(width: gap / 2),
            Expanded(
                child: Text(error!,
                    style: secondary.copyWith(color: ds.color('error')))),
          ]),
        ],
        SizedBox(height: gap),
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
              key: const Key('school-year-start-save'),
              onPressed: saving || !_dirty || onSave == null ? null : onSave,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: Text(saving ? '儲存中' : '儲存')),
        ),
      ]),
    );
  }
}
