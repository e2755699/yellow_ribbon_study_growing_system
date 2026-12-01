import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/model/roster/report_query.dart';

/// 用 Firebase AI Logic（Gemini Developer API）把一句話翻成報表篩選（WEB-A3）。
///
/// 直接呼叫 AI Logic 的 REST 端點，只用純 Dart 的 `http`：不加 `firebase_ai`
/// （需要 firebase_core 5）或其他原生外掛，iPad App 共用的 pubspec 不受影響。
///
/// 送出的只有：遮蔽姓名後的問題、今天日期、據點／學校／年級名稱與分類清單。
/// 不送學生名單、出缺勤或表現紀錄。
class GeminiReportQueryInterpreter implements ReportQueryInterpreter {
  GeminiReportQueryInterpreter(
      {required this.apiKey,
      required this.projectId,
      http.Client? client,
      this.model = defaultModel,
      this.timeout = const Duration(seconds: 20),
      this.idToken})
      : _client = client ?? http.Client();

  /// 2026-12-01 實測：2.5 系列已不開放新專案，3.8 flash 常回「需求量大」，
  /// flash-lite 約 1.5 秒回覆且足以做結構化轉換。可用 dart-define 換模型。
  static const defaultModel = String.fromEnvironment('YR_AI_MODEL',
      defaultValue: 'gemini-3.5-flash-lite');

  final String apiKey, projectId, model;
  final Duration timeout;

  /// 登入者的 Firebase ID token；之後開啟 AI Logic「只限登入者」時使用。
  final Future<String?> Function()? idToken;
  final http.Client _client;

  Uri get endpoint => Uri.https('firebasevertexai.googleapis.com',
      '/v1beta/projects/$projectId/models/$model:generateContent');

  @override
  Future<ReportAnswer> interpret(
      String question, ReportQueryContext context) async {
    final masked = ReportQueryParser.maskNames(question, context.studentNames);
    final token = await idToken?.call();
    final http.Response response;
    try {
      response = await _client
          .post(endpoint,
              headers: {
                'x-goog-api-key': apiKey,
                'Content-Type': 'application/json; charset=utf-8',
                if (token != null) 'Authorization': 'Firebase $token',
              },
              body: utf8.encode(jsonEncode(requestBody(masked, context))))
          .timeout(timeout);
    } on TimeoutException {
      throw const ReportQueryUnavailable('timeout');
    } on http.ClientException catch (error) {
      throw ReportQueryUnavailable('network: ${error.message}');
    }
    if (response.statusCode != 200) {
      throw ReportQueryUnavailable('HTTP ${response.statusCode}');
    }
    final Map<String, dynamic> answer;
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final parts = body['candidates'][0]['content']['parts'] as List;
      final text = parts.map((p) => p['text'] ?? '').join();
      answer = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const ReportQueryUnavailable('unexpected response');
    }
    return ReportQueryParser.parse(question, answer, context);
  }

  /// Gemini `generateContent` 的請求內容；公開給測試核對送出的資料。
  static Map<String, dynamic> requestBody(
      String maskedQuestion, ReportQueryContext context) {
    final sites = [for (final site in context.sites) site.name];
    final schools = [
      for (final school in context.schools)
        if (school.isNotEmpty) school
    ];
    return {
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt(context.today)}
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': maskedQuestion}
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0,
        'responseMimeType': 'application/json',
        'responseSchema': {
          'type': 'OBJECT',
          'properties': {
            'kind': _enum([
              for (final kind in ReportQueryKind.values) kind.name,
              'unsupported'
            ]),
            'granularity': _enum(['day', 'week', 'month', 'year']),
            'anchorDate': {
              'type': 'STRING',
              'description': '期間內任一天，YYYY-MM-DD'
            },
            'site': _optionalChoice(sites),
            'school': _optionalChoice(schools),
            'grade': _optionalChoice(context.grades),
            'category': _enum(
                {
                  for (final kind in ReportQueryKind.values)
                    ...kind.categories.keys
                }.toList(),
                nullable: true),
            'reason': {'type': 'STRING', 'nullable': true},
          },
          'required': ['kind', 'granularity', 'anchorDate'],
        },
      },
    };
  }

  static Map<String, dynamic> _enum(List<String> values,
          {bool nullable = false}) =>
      {
        'type': 'STRING',
        'format': 'enum',
        'enum': values,
        if (nullable) 'nullable': true,
      };

  /// 清單是空的就不給這個欄位選項（schema 不允許空 enum）。
  static Map<String, dynamic> _optionalChoice(List<String> values) =>
      values.isEmpty
          ? {'type': 'STRING', 'nullable': true}
          : _enum(values, nullable: true);

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  static String systemPrompt(DateTime today) {
    final date = '${today.year}-${_two(today.month)}-${_two(today.day)}';
    final kinds = [
      for (final kind in ReportQueryKind.values)
        '- ${kind.name}：${kind.title}。${_kindHint(kind)}分類 category：'
            '${kind.categories.entries.map((e) => '${e.key}＝${e.value}').join('、')}。'
    ].join('\n');
    return '''
你是學習輔導機構後台的報表助理。使用者用一句話描述想看的報表，你只負責把它轉成 JSON 篩選條件；不要回答問題本身，也不要編造任何數字。
今天是 $date（星期${_weekdays[today.weekday - 1]}）。一週從星期一開始。

報表種類 kind：
$kinds
- unsupported：報表回答不了的問題（例如成績、作業、家長聯絡方式、聊天）。在 reason 用一句繁體中文說明做不到的原因，並舉一個可以改問的例子。

期間：granularity 為 day／week／month／year；anchorDate 是該期間內任一天（YYYY-MM-DD）。
「今天」→ day＋今天；「本週／這週」→ week＋今天；「上週」→ week＋7 天前；「這個月」→ month＋今天；「上個月」→ month＋上個月任一天；「今年」→ year＋今天；指定月份（例如 11 月）→ month＋該月 1 日，未說年份就取今天以前最近的那個月。沒提到期間 → month＋今天。
地區 site、學校 school、年級 grade 只能從提供的選項挑；問題沒提到就給 null。問題提到的分類對得上才填 category，否則 null。
問題中的「某位學生」是已遮蔽的姓名。報表無法只看單一學生時，仍選最接近的報表（例如出席報表），不要因此回 unsupported。''';
  }

  static String _kindHint(ReportQueryKind kind) => switch (kind) {
        ReportQueryKind.attendance => '每位學生的出缺勤筆數與出席率；問請假、缺席、遲到、出席率用這張。',
        ReportQueryKind.leave => '每一筆請假紀錄與原因；問請假原因、請假比例用這張。',
        ReportQueryKind.attention => '無故缺勤與每日表現不佳／極差次數多的學生；問需要關注、表現不好用這張。',
        ReportQueryKind.alerts => '連續無故缺勤 3 次以上的學生；問連續缺課、缺勤警報用這張。',
      };

  static String _two(int value) => value.toString().padLeft(2, '0');
}
