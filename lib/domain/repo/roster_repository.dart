import '../model/roster/roster_models.dart';
import '../model/student/student_grade.dart';

class RosterAccess {
  final String uid, role;
  final List<String> locationIds;
  final bool enabled;
  RosterAccess(this.uid, this.role, List<String> locationIds,
      {this.enabled = true})
      : locationIds = List.unmodifiable(locationIds);
  bool get isManager => role == 'manager' || role == 'owner';
}

abstract class RosterRepository {
  Stream<RosterAccess?> watchAccess();
  Stream<List<ClassSite>> watchSites();
  Stream<DataSnapshot<List<StudentSummary>>> watchStudents(String locationId);
  Stream<DataSnapshot<List<Enrollment>>> watchEnrollments(String locationId,
      {BusinessDate? date, String? studentId});
  Stream<DataSnapshot<List<DailyRecord>>> watchRecords(
      String kind, String locationId,
      {BusinessDate? date,
      String? studentId,
      BusinessDate? from,
      BusinessDate? to,
      int? limit = 100,
      String? beforeDate});
  Stream<DataSnapshot<List<ClassSession>>> watchSessions(
      String locationId, BusinessDate from, BusinessDate to);
  Future<Map<String, dynamic>> command(Map<String, dynamic> payload);

  /// 開學日（年級升級日）。沒有設定或讀取失敗時發出 [SchoolYearStart.fallback]，
  /// 因為它只影響排序與年級顯示，不能讓整個名冊停在錯誤畫面。
  Stream<SchoolYearStart> watchSchoolYearStart();

  /// 只有管理者可以寫入，rules 另外檢查（FB-A10 #51）。
  Future<void> saveSchoolYearStart(SchoolYearStart start);
}
