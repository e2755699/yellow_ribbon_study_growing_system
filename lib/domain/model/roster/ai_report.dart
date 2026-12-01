import 'report_query.dart';

/// AI 組報表頁（WEB-A4）的區塊。AI 只決定區塊種類與參數；數字一律由後台計算。
enum AiReportBlockType {
  metric,
  trend,
  leaveShare,
  siteComparison,
  table,
  openReport,
  note,
}

/// 摘要數字卡的指標，順序與首頁摘要數字相同。
enum AiReportMetric { attendanceRate, present, leave, absent }

class AiReportBlock {
  const AiReportBlock(this.type,
      {this.query, this.metric, this.text, this.limit});
  final AiReportBlockType type;

  /// 期間與篩選；[AiReportBlockType.note] 為 null。
  final ReportQuery? query;
  final AiReportMetric? metric;

  /// 說明文字（note）。
  final String? text;

  /// 明細表最多列數；null 為全部。
  final int? limit;

  /// 內容相同的區塊有相同簽章；畫面重建時據此判斷要不要重新計算。
  String get signature => [
        type.name,
        metric?.name,
        limit,
        text,
        query?.kind.name,
        query?.period.granularity.name,
        query?.period.from.value,
        query?.siteId,
        query?.school,
        query?.grade,
        query?.category,
      ].join('|');

  /// 從 AI 給的屬性建立區塊，參數一律經 [ReportQueryParser] 核對：
  /// 對不到的據點／學校／年級／分類忽略，未來的期間改成今天所在那期。
  static AiReportBlock fromProps(AiReportBlockType type,
      Map<String, Object?> props, ReportQueryContext context) {
    if (type == AiReportBlockType.note) {
      return AiReportBlock(type, text: '${props['text'] ?? ''}'.trim());
    }
    final usesKind =
        type == AiReportBlockType.table || type == AiReportBlockType.openReport;
    final kindName = props['kind'];
    final json = <String, dynamic>{
      ...props,
      'kind': usesKind && ReportQueryKind.values.any((k) => k.name == kindName)
          ? kindName
          : ReportQueryKind.attendance.name,
    };
    final answer = ReportQueryParser.parse('', json, context);
    final query = (answer as ReportAnswerReady).query;
    final metric = AiReportMetric.values
        .where((m) => m.name == props['metric'])
        .firstOrNull;
    final limit = props['limit'];
    return AiReportBlock(type,
        query: query,
        metric: metric ?? AiReportMetric.attendanceRate,
        limit: limit is num && limit > 0 ? limit.toInt() : null);
  }
}
