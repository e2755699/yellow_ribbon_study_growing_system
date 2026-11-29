// FB-A3 (#34) 完工證明截圖：點名卡的狀態選項，只用測試資料。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/attendance_status.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/attendance/attendance_record_card.dart';
import 'evidence_helpers.dart';

Widget cards() => Theme(
    data: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
    child: Scaffold(
        appBar: AppBar(title: const Text('每日出席（測試資料）')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (final (name, status) in [
            ('測試學生甲', AttendanceStatus.attend),
            ('測試學生乙', null),
            ('測試學生丙（舊紀錄：校車缺席）', AttendanceStatus.busAbsent),
          ])
            Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: AttendanceRecordCard.data(
                    studentName: name, status: status, onStatusChanged: (_) {})),
        ])));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadEvidenceFonts);
  for (final size in evidenceSizes) {
    final name = sizeName(size);
    testWidgets('evidence $name $evidenceLabel', (tester) async {
      await pumpEvidence(tester, size, cards());
      await shot(tester, '$name-$evidenceLabel');
    });
  }
}
