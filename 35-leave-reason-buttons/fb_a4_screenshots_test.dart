// FB-A4 (#35) 完工證明截圖：點名卡的請假原因，只用測試資料。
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
          for (final (name, reason) in [
            ('測試學生甲（剛選請假）', ''),
            ('測試學生乙（病假）', '病假'),
            ('測試學生丙（舊紀錄：自由輸入）', '家庭旅遊'),
          ])
            Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: AttendanceRecordCard.data(
                    studentName: name,
                    status: AttendanceStatus.leave,
                    leaveReason: reason,
                    onStatusChanged: (_) {},
                    onReasonChanged: (_) {})),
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
