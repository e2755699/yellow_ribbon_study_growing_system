// FB-A8 (#39) 年級計算與筆畫排序。只用合成資料。
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/roster/roster_models.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_detail.dart';
import 'package:yellow_ribbon_study_growing_system/domain/model/student/student_grade.dart';
import 'package:yellow_ribbon_study_growing_system/domain/service/roster_policy.dart';
import 'package:yellow_ribbon_study_growing_system/domain/utils/stroke_order.dart';

void main() {
  group('school year', () {
    test('default start date 9/1 switches the ROC school year', () {
      const start = SchoolYearStart.fallback;
      expect(StudentGrade.schoolYearOf('2026-08-31', start), 114);
      expect(StudentGrade.schoolYearOf('2026-09-01', start), 115);
      expect(StudentGrade.schoolYearOf('2027-01-15', start), 115);
    });
    test('a manager-set start date moves the switch day', () {
      const start = SchoolYearStart(8, 30);
      expect(StudentGrade.schoolYearOf('2026-08-29', start), 114);
      expect(StudentGrade.schoolYearOf('2026-08-30', start), 115);
    });
    test('grade advances by one each school year', () {
      expect(StudentGrade.current(3, 114, 114), 3);
      expect(StudentGrade.current(3, 114, 115), 4);
      expect(StudentGrade.current(12, 114, 115), 13);
      expect(StudentGrade.current(null, 114, 115), isNull);
      expect(StudentGrade.current(3, null, 115), isNull);
    });
    test('labels and out-of-range reminder', () {
      expect(StudentGrade.describe(1), '小一');
      expect(StudentGrade.describe(7), '國一');
      expect(StudentGrade.describe(12), '高三');
      expect(StudentGrade.describe(13), '請更新年級');
      expect(StudentGrade.describe(null), isNull);
    });
    test('start date settings reject impossible days', () {
      expect(SchoolYearStart.isValid(2, 28), isTrue);
      expect(SchoolYearStart.isValid(2, 29), isFalse);
      expect(SchoolYearStart.isValid(4, 31), isFalse);
      expect(SchoolYearStart.isValid(13, 1), isFalse);
      expect(SchoolYearStart.fromJson(null), SchoolYearStart.fallback);
      expect(SchoolYearStart.fromJson({'startMonth': 2, 'startDay': 30}),
          SchoolYearStart.fallback);
      expect(SchoolYearStart.fromJson({'startMonth': 8, 'startDay': 30}),
          const SchoolYearStart(8, 30));
    });
  });

  group('student detail grade', () {
    StudentDetail student({int? grade, int? year, int? schoolYear}) =>
        StudentDetail.empty().copyWith(
            grade: grade, gradeSchoolYear: year, schoolYear: schoolYear);

    test('current grade uses the loaded school year', () {
      expect(student(grade: 3, year: 114, schoolYear: 115).currentGrade, 4);
      expect(student(grade: 3, year: 114).currentGrade, 3);
      expect(student(schoolYear: 115).currentGrade, isNull);
    });
    test('unchanged selection keeps the stored school year', () {
      final s = student(grade: 3, year: 114, schoolYear: 115);
      expect(s.gradeFieldsFor(4), (grade: 3, gradeSchoolYear: 114));
    });
    test('a new selection is stamped with the current school year', () {
      final s = student(grade: 3, year: 114, schoolYear: 115);
      expect(s.gradeFieldsFor(5), (grade: 5, gradeSchoolYear: 115));
      expect(s.gradeFieldsFor(null), (grade: null, gradeSchoolYear: null));
      expect(student(schoolYear: 115).gradeFieldsFor(1),
          (grade: 1, gradeSchoolYear: 115));
    });
    test('grade survives json round trip', () {
      final json = student(grade: 2, year: 115, schoolYear: 115).toJson();
      expect(json['grade'], 2);
      expect(json['gradeSchoolYear'], 115);
      expect(json.containsKey('schoolYear'), isFalse);
      final back = StudentDetail.fromJson({...json, 'id': 's'});
      expect((back.grade, back.gradeSchoolYear), (2, 115));
    });
  });

  group('stroke order', () {
    test('common surnames sort by strokes, not Unicode radicals', () {
      const surnames = '劉吳周廖張曾李林楊洪王蔡許謝賴邱郭鄭陳黃';
      final sorted = surnames.split('')..sort(StrokeOrder.compareNames);
      expect(sorted.join(), '王吳李周林邱洪張許郭陳曾黃楊廖劉蔡鄭賴謝');
    });
    test('王 (4 strokes) sorts before 林 (8 strokes)', () {
      expect(StrokeOrder.compareNames('王小明', '林小明'), lessThan(0));
    });
    test('compares the next character, then length', () {
      expect(StrokeOrder.compareNames('王一', '王二'), lessThan(0));
      expect(StrokeOrder.compareNames('王一', '王一一'), lessThan(0));
      expect(StrokeOrder.compareNames(' 王一 ', '王一'), 0);
    });
    test('secondary Big5 and non-Big5 characters sort after common ones', () {
      // 乂 是 Big5 次常用字（1 畫），仍排在常用字「龜」（16 畫）之後。
      expect(StrokeOrder.compareNames('龜', '乂'), lessThan(0));
      expect(StrokeOrder.compareNames('乂', 'A'), lessThan(0));
    });
  });

  group('student order', () {
    int compare((int?, String, String) a, (int?, String, String) b) =>
        StudentOrder.compare(
            gradeA: a.$1,
            nameA: a.$2,
            idA: a.$3,
            gradeB: b.$1,
            nameB: b.$2,
            idB: b.$3);

    test('grade first, missing or past 高三 last, then strokes, then id', () {
      final rows = [
        (null, '王丙', 'a'),
        (13, '王丁', 'b'),
        (2, '王乙', 'c'),
        (1, '林甲', 'd'),
        (1, '王甲', 'f'),
        (1, '王甲', 'e'),
      ]..sort(compare);
      // 沒填和超過高三同一組，再依筆畫：丁（2 畫）在丙（5 畫）前。
      expect(rows.map((r) => r.$3).join(), 'efdcba');
    });

    test('daily roster uses the same order with the school-year setting', () {
      final enrollments = [
        for (final id in ['s1', 's2', 's3', 's4'])
          Enrollment(id,
              studentId: id,
              locationId: 'l',
              startDate: BusinessDate('2026-01-01'),
              endDateExclusive: BusinessDate('9999-12-31')),
      ];
      final students = [
        const StudentSummary('s1', '林甲', grade: 2, gradeSchoolYear: 114),
        const StudentSummary('s2', '王乙', grade: 12, gradeSchoolYear: 114),
        const StudentSummary('s3', '王甲', grade: 3, gradeSchoolYear: 115),
        const StudentSummary('s4', '丁丙'),
      ];
      List<String> order(String day, SchoolYearStart start) =>
          RosterPolicy.members(BusinessDate(day), 'l', enrollments, students,
                  start: start)
              .map((m) => m.student.id)
              .toList();
      // 114 學年度：王甲、林甲都是小二（同年級「王」4 畫在「林」8 畫前），
      // 王乙高三，丁丙沒填排最後。
      expect(order('2026-08-31', SchoolYearStart.fallback),
          ['s3', 's1', 's2', 's4']);
      // 115 學年度：王乙超過高三，和沒填的一起排最後，再依筆畫（丁 2 畫）。
      expect(order('2026-09-01', SchoolYearStart.fallback),
          ['s3', 's1', 's4', 's2']);
      // 管理者把開學日改成 8/30，當天就換學年。
      expect(order('2026-08-30', SchoolYearStart.fallback),
          ['s3', 's1', 's2', 's4']);
      expect(order('2026-08-30', const SchoolYearStart(8, 30)),
          ['s3', 's1', 's4', 's2']);
    });
  });
}
