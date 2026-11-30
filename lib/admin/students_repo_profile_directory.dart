import '../domain/repo/students_repo.dart';
import '../domain/service/student_overview_service.dart';
import '../domain/utils/request_timeout.dart';

/// 從既有 `StudentsRepo.watch()`（伺服器確認的學生主檔）取學校欄位，只讀一次。
///
/// 只讀取，不修改 StudentsRepo。年級欄位要等 FB-A8 在學生 model 新增後再接上。
class StudentsRepoProfileDirectory implements StudentProfileDirectory {
  StudentsRepoProfileDirectory(this.students);
  final StudentsRepo students;

  @override
  Future<Map<String, StudentProfileFacts>> fetch() async {
    final list = await students.watch().first.withRequestTimeout();
    return {
      for (final student in list)
        if (student.id != null)
          student.id!: StudentProfileFacts(school: student.school.trim())
    };
  }
}
