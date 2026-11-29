// FB-A5 (#36) 完工證明截圖：每日表現卡，只用測試資料。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/domain/theme_defaults.dart';
import 'package:yellow_ribbon_study_growing_system/design_system/presentation/system_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/performance_rating.dart';
import 'package:yellow_ribbon_study_growing_system/main/components/roster/performance_record_card.dart';
import 'evidence_helpers.dart';

Widget cards() => Theme(
    data: SystemTheme(defaultDesignThemes().first, false).materialTheme(),
    child: Scaffold(
        appBar: AppBar(title: const Text('每日表現（測試資料）')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          PerformanceRecordCard(
              studentName: '測試學生甲',
              values: {
                'performanceRating': PerformanceRating.average.name,
                'classPerformanceRating': 4,
                'mathPerformanceRating': 3,
              },
              onChanged: (_, __) {}),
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
