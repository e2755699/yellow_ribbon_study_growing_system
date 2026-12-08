import '../model/student/student_grade.dart';

part 'stroke_order_table.g.dart';

/// 姓名筆畫排序（FB-A8 #39）。
///
/// Dart 預設的字串比較依 Unicode 編碼，中文字等於依部首排列，不是筆畫。
/// 這裡改用 Big5 字序：Big5 常用字依筆畫、同筆畫依部首排列。
/// 次常用字排在所有常用字之後；不在 Big5 的字（英文、罕用字）再排在後面。
class StrokeOrder {
  const StrokeOrder._();

  static final Map<int, int> _rank = {
    for (var i = 0; i < _big5Order.length; i++) _big5Order.codeUnitAt(i): i
  };

  static int _charRank(int codeUnit) =>
      _rank[codeUnit] ?? _big5Order.length + codeUnit;

  /// 逐字比較筆畫；前面都相同時，字數少的在前。
  static int compareNames(String a, String b) {
    final x = a.trim(), y = b.trim();
    final length = x.length < y.length ? x.length : y.length;
    for (var i = 0; i < length; i++) {
      final diff = _charRank(x.codeUnitAt(i)) - _charRank(y.codeUnitAt(i));
      if (diff != 0) return diff;
    }
    return x.length - y.length;
  }
}

/// 學生列表與每日名冊共用的排序：年級由低到高，沒填或超出範圍的排最後；
/// 同年級依姓名筆畫；再相同依學生 ID，確保每台 iPad 順序一致。
class StudentOrder {
  const StudentOrder._();

  static int compare(
      {required int? gradeA,
      required String nameA,
      required String idA,
      required int? gradeB,
      required String nameB,
      required String idB}) {
    int key(int? grade) =>
        StudentGrade.isValid(grade) ? grade! : StudentGrade.max + 1;
    final byGrade = key(gradeA) - key(gradeB);
    if (byGrade != 0) return byGrade;
    final byName = StrokeOrder.compareNames(nameA, nameB);
    return byName != 0 ? byName : idA.compareTo(idB);
  }

  /// 套用據點的手動順序（FB-A9 #40）。[sorted] 已依年級、筆畫排好；
  /// 手動清單裡的學生照清單排在前面，不在清單裡的（例如之後新加入的）
  /// 照原本順序接在後面。清單裡已不在此名冊的 ID 直接略過。
  static List<T> applyManual<T>(
      List<T> sorted, List<String> manual, String Function(T) idOf) {
    if (manual.isEmpty) return sorted;
    final rank = <String, int>{};
    for (final id in manual) {
      rank.putIfAbsent(id, () => rank.length);
    }
    final listed = sorted.where((item) => rank.containsKey(idOf(item))).toList()
      ..sort((a, b) => rank[idOf(a)]! - rank[idOf(b)]!);
    return [
      ...listed,
      ...sorted.where((item) => !rank.containsKey(idOf(item))),
    ];
  }
}
