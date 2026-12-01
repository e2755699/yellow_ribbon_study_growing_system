import '../domain/model/student/student_grade.dart';
import '../domain/repo/students_repo.dart';
import '../domain/service/student_overview_service.dart';
import '../domain/utils/request_timeout.dart';

/// 從既有 `StudentsRepo.watch()`（伺服器確認的學生主檔）取學校與年級，只讀一次。
///
/// 只讀取，不修改 StudentsRepo。年級用 FB-A8 的 `currentGrade`（含每年自動升級），
/// 顯示名稱沿用 [StudentGrade.describe]；沒填年級的學生不列入年級篩選。
class StudentsRepoProfileDirectory implements StudentProfileDirectory {
  StudentsRepoProfileDirectory(this.students);
  final StudentsRepo students;

  @override
  Future<Map<String, StudentProfileFacts>> fetch() async {
    final list = await students.watch().first.withRequestTimeout();
    return {
      for (final student in list)
        if (student.id != null)
          student.id!: StudentProfileFacts(
              school: student.school.trim(),
              grade: StudentGrade.describe(student.currentGrade))
    };
  }
}
