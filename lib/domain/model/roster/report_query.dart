import 'roster_models.dart';
import 'student_overview.dart';

/// 「一句話開報表」（WEB-A3）：AI 把問題翻成既有明細報表的篩選。
///
/// AI 只決定要開哪張報表、哪一期、哪些篩選；資料仍由後台在登入者權限下查詢。

/// 明細報表種類與各自的分類。鍵值與 `OverviewReportKind`（UI）、
/// `StudentOverviewReportView` 的分類膠囊一致，測試會核對兩邊沒有分歧。
enum ReportQueryKind {
  attendance('出席報表', {
    'absent': '無故缺勤',
    'sick': '病假',
    'personal': '事假',
    'bereavement': '喪假',
    'other': '其他請假',
    'late': '遲到早退',
  }),
  leave('請假報表', {
    'personal': '事假',
    'sick': '病假',
    'bereavement': '喪假',
    'other': '其他',
  }),
  attention('重點關注報表', {
    'absent': '有無故缺勤',
    'performance': '表現不佳／極差',
  }),
  alerts('缺勤警報報表', {
    'ongoing': '持續中',
    'ended': '已回來上課',
  });

  const ReportQueryKind(this.title, this.categories);
  final String title;

  /// 分類鍵值 → 顯示名稱。
  final Map<String, String> categories;
}

/// 翻譯時提供給 AI 的選項；全部是本機已有、可公開給模型的名稱，不含學生資料。
class ReportQueryContext {
  const ReportQueryContext(
      {required this.today,
      required this.sites,
      this.schools = const [],
      this.grades = const [],
      this.studentNames = const []});

  /// 今天（營業日）；相對期間（本週、上個月、去年）以這天計算。
  final DateTime today;
  final List<ClassSite> sites;
  final List<String> schools, grades;

  /// 只用於送出前在本機遮蔽姓名，不會送給 AI。
  final Iterable<String> studentNames;
}

/// AI 翻好、已在本機核對過的查詢。
class ReportQuery {
  const ReportQuery(
      {required this.question,
      required this.kind,
      required this.period,
      this.siteId,
      this.school,
      this.grade,
      this.category});
  final String question;
  final ReportQueryKind kind;
  final OverviewPeriod period;
  final String? siteId, school, grade, category;

  /// 「AI 理解成」的條件文字，依報表、期間、地區、學校、年級、分類排列。
  List<String> labels(List<ClassSite> sites) => [
        kind.title,
        period.label,
        if (siteId != null)
          sites
              .firstWhere((s) => s.id == siteId,
                  orElse: () => ClassSite(siteId!, siteId!))
              .name,
        if (school != null) school!.isEmpty ? '未填學校' : school!,
        if (grade != null) grade!,
        if (category != null) kind.categories[category] ?? category!,
      ];
}

/// 翻譯結果：可開啟的查詢，或 AI 判斷報表回答不了。
sealed class ReportAnswer {
  const ReportAnswer();
}

class ReportAnswerReady extends ReportAnswer {
  const ReportAnswerReady(this.query);
  final ReportQuery query;
}

class ReportAnswerUnsupported extends ReportAnswer {
  const ReportAnswerUnsupported(this.reason);
  final String reason;
}

/// AI 服務無法使用（未開通、網路、逾時、回覆格式錯誤）。WEB-A4 的報表頁沿用。
class ReportQueryUnavailable implements Exception {
  const ReportQueryUnavailable(this.detail);
  final String detail;
  @override
  String toString() => 'ReportQueryUnavailable: $detail';
}

/// 把 AI 的 JSON 回覆核對成 [ReportAnswer]。
///
/// AI 可能回不存在的據點、學校、年級或分類，也可能算錯日期：
/// 對不到的篩選一律忽略，無法解析的日期用今天，晚於今天的期間改成今天所在那期。
class ReportQueryParser {
  const ReportQueryParser._();

  static const unsupportedFallback = '目前的報表回答不了這個問題。';

  static ReportAnswer parse(
      String question, Map<String, dynamic> json, ReportQueryContext context) {
    final kindName = json['kind'];
    if (kindName == 'unsupported') {
      final reason = json['reason'];
      return ReportAnswerUnsupported(
          reason is String && reason.trim().isNotEmpty
              ? reason.trim()
              : unsupportedFallback);
    }
    final kind =
        ReportQueryKind.values.where((k) => k.name == kindName).firstOrNull;
    if (kind == null) {
      throw ReportQueryUnavailable('unknown kind: $kindName');
    }
    final granularity = OverviewGranularity.values
            .where((g) => g.name == json['granularity'])
            .firstOrNull ??
        OverviewGranularity.month;
    final today =
        DateTime(context.today.year, context.today.month, context.today.day);
    var anchor = DateTime.tryParse('${json['anchorDate'] ?? ''}') ?? today;
    anchor = DateTime(anchor.year, anchor.month, anchor.day);
    if (anchor.isAfter(today)) anchor = today;
    final siteName = json['site'];
    final site = context.sites
        .where((s) => s.name == siteName || s.id == siteName)
        .firstOrNull;
    final school = json['school'];
    final grade = json['grade'];
    final rawCategory = json['category'];
    // AI 有時回分類的顯示名稱（例如「病假」）而不是鍵值，兩種都接受。
    final category = rawCategory is String
        ? (kind.categories.containsKey(rawCategory)
            ? rawCategory
            : kind.categories.entries
                .where((e) => e.value == rawCategory)
                .map((e) => e.key)
                .firstOrNull)
        : null;
    return ReportAnswerReady(ReportQuery(
        question: question,
        kind: kind,
        period: OverviewPeriod(granularity, anchor),
        siteId: site?.id,
        school: school is String && context.schools.contains(school)
            ? school
            : null,
        grade: grade is String && context.grades.contains(grade) ? grade : null,
        category: category));
  }

  /// 送出前在本機把學生姓名換成「某位學生」；長的名字先換，避免只換到一半。
  static String maskNames(String question, Iterable<String> names) {
    final sorted = {
      for (final name in names)
        if (name.trim().length >= 2) name.trim()
    }.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    var masked = question;
    for (final name in sorted) {
      masked = masked.replaceAll(name, '某位學生');
    }
    return masked;
  }
}
