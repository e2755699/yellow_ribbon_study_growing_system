import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_grade.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/settings/school_year_start_card.dart';
import '../gallery_environment.dart';

/// FB-A10 (#51) 年級升級日設定卡。只用假資料，不連 Firebase。
Widget _card(BuildContext context,
        {SchoolYearStart saved = SchoolYearStart.fallback,
        SchoolYearStart draft = SchoolYearStart.fallback,
        bool saving = false,
        String? error,
        bool editable = true}) =>
    ProductPreview(
        builder: (context) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SchoolYearStartCard(
                saved: saved,
                draft: draft,
                today: '2026-11-30',
                saving: saving,
                error: error,
                onChanged: editable
                    ? (value) => previewAction(context, '改為每年 ${value.label}')
                    : null,
                onSave: editable
                    ? () => previewAction(context, '儲存展示，不連線')
                    : null)));

@widgetbook.UseCase(name: 'Saved default date', type: SchoolYearStartCard)
Widget savedDefault(BuildContext context) => _card(context);

@widgetbook.UseCase(name: 'Unsaved change', type: SchoolYearStartCard)
Widget unsavedChange(BuildContext context) =>
    _card(context, draft: const SchoolYearStart(8, 30));

@widgetbook.UseCase(name: 'Saving', type: SchoolYearStartCard)
Widget saving(BuildContext context) =>
    _card(context, draft: const SchoolYearStart(8, 30), saving: true);

@widgetbook.UseCase(name: 'Save failed', type: SchoolYearStartCard)
Widget saveFailed(BuildContext context) => _card(context,
    draft: const SchoolYearStart(8, 30), error: '儲存失敗，請檢查網路後再試一次。修改仍保留。');

@widgetbook.UseCase(name: 'Disabled (no permission)', type: SchoolYearStartCard)
Widget disabled(BuildContext context) => _card(context, editable: false);
