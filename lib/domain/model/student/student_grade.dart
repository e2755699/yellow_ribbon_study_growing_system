/// 學生年級與學年度計算（FB-A8 #39、FB-A10 #51）。
///
/// 年級由老師手動填寫，系統另存「填寫時的學年度」。顯示與排序時用
/// 「填寫年級＋（目前學年度－填寫學年度）」算出現在的年級，所以每年開學日
/// 自動升一級，不需要排程去改寫資料。開學日由管理者在系統設定調整。
class StudentGrade {
  const StudentGrade._();

  /// 1～12 的顯示名稱：小一～小六、國一～國三、高一～高三。
  static const labels = [
    '小一', '小二', '小三', '小四', '小五', '小六', //
    '國一', '國二', '國三', '高一', '高二', '高三',
  ];
  static const min = 1, max = 12;

  static bool isValid(int? grade) =>
      grade != null && grade >= min && grade <= max;

  static String label(int grade) => labels[grade - 1];

  /// 民國學年度：開學日（含）起算新學年。例如開學日 9/1 時，
  /// 2026-08-31 屬於 114 學年度，2026-09-01 起屬於 115 學年度。
  static int schoolYearOf(String businessDay, SchoolYearStart start) {
    final date = DateTime.parse(businessDay);
    final started = date.month > start.month ||
        (date.month == start.month && date.day >= start.day);
    return date.year - 1911 - (started ? 0 : 1);
  }

  /// 目前年級；沒填或資料不完整時回傳 null。可能超過 12（已過高三）。
  static int? current(int? grade, int? gradeSchoolYear, int schoolYear) {
    if (grade == null || gradeSchoolYear == null) return null;
    return grade + (schoolYear - gradeSchoolYear);
  }

  /// 檢視頁、名冊用的文字。超出範圍時提醒老師更新。
  static String? describe(int? currentGrade) {
    if (currentGrade == null) return null;
    return isValid(currentGrade) ? label(currentGrade) : '請更新年級';
  }
}

/// 每年升級的月日。存在 `app_config/school_year`，只有管理者可以修改。
class SchoolYearStart {
  final int month, day;
  const SchoolYearStart(this.month, this.day);

  /// 沒有設定文件時使用 9 月 1 日。
  static const fallback = SchoolYearStart(9, 1);

  /// 每月可選的最後一天。2 月只到 28 日，避免平年沒有升級日。
  static int maxDay(int month) => const [
        31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 //
      ][month - 1];

  static bool isValid(int month, int day) =>
      month >= 1 && month <= 12 && day >= 1 && day <= maxDay(month);

  static SchoolYearStart fromJson(Map<String, dynamic>? data) {
    final month = data?['startMonth'], day = data?['startDay'];
    return month is int && day is int && isValid(month, day)
        ? SchoolYearStart(month, day)
        : fallback;
  }

  Map<String, dynamic> toJson() => {'startMonth': month, 'startDay': day};

  String get label => '$month 月 $day 日';

  @override
  bool operator ==(Object other) =>
      other is SchoolYearStart && other.month == month && other.day == day;
  @override
  int get hashCode => Object.hash(month, day);
  @override
  String toString() => 'SchoolYearStart($month/$day)';
}
