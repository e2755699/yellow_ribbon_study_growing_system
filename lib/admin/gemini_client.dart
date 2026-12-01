import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/model/roster/report_query.dart';

/// 對話中的一輪；[fromUser] 為 false 是 AI 的回覆。
typedef GeminiTurn = ({bool fromUser, String text});

/// 以 Firebase AI Logic（Gemini Developer API）的 REST 端點產生文字（WEB-A3／A4）。
///
/// 只用純 Dart 的 `http`，不加原生外掛。請求的 JSON 把中文等非 ASCII 字元跳脫成
/// `\uXXXX`：2026-12-01 實測大型中文請求偶發 Google 前端回 HTML 400，跳脫後穩定。
/// 這類 HTML 400 與 5xx、429 會等一下重試一次。失敗丟出 [ReportQueryUnavailable]。
class GeminiClient {
  GeminiClient(
      {required this.apiKey,
      required this.projectId,
      http.Client? client,
      this.model = defaultModel,
      this.timeout = const Duration(seconds: 40),
      this.retryDelay = const Duration(milliseconds: 1500),
      this.idToken})
      : _client = client ?? http.Client();

  /// 2026-12-01 實測：2.5 系列已不開放新專案，3.8 flash 常回「需求量大」，
  /// flash-lite 約 2～3 秒回覆。可用 dart-define 換模型。
  static const defaultModel = String.fromEnvironment('YR_AI_MODEL',
      defaultValue: 'gemini-3.5-flash-lite');

  final String apiKey, projectId, model;
  final Duration timeout, retryDelay;

  /// 登入者的 Firebase ID token；之後開啟 AI Logic「只限登入者」時使用。
  final Future<String?> Function()? idToken;
  final http.Client _client;

  Uri get endpoint => Uri.https('firebasevertexai.googleapis.com',
      '/v1beta/projects/$projectId/models/$model:generateContent');

  /// 依 [system] 與對話 [turns] 產生回覆文字（多個 part 串起來）。
  Future<String> generate(String system, List<GeminiTurn> turns,
      {Map<String, Object?> generationConfig = const {
        'temperature': 0
      }}) async {
    final body = asciiJson({
      'systemInstruction': {
        'parts': [
          {'text': system}
        ]
      },
      'contents': [
        for (final turn in turns)
          {
            'role': turn.fromUser ? 'user' : 'model',
            'parts': [
              {'text': turn.text}
            ]
          }
      ],
      if (generationConfig.isNotEmpty) 'generationConfig': generationConfig,
    });
    final token = await idToken?.call();
    final headers = {
      'x-goog-api-key': apiKey,
      'Content-Type': 'application/json; charset=utf-8',
      if (token != null) 'Authorization': 'Firebase $token',
    };
    for (var attempt = 1;; attempt++) {
      final http.Response response;
      try {
        response = await _client
            .post(endpoint, headers: headers, body: body)
            .timeout(timeout);
      } on TimeoutException {
        throw const ReportQueryUnavailable('timeout');
      } on http.ClientException catch (error) {
        throw ReportQueryUnavailable('network: ${error.message}');
      }
      if (response.statusCode == 200) return _text(response);
      if (attempt == 1 && _retryable(response)) {
        await Future<void>.delayed(retryDelay);
        continue;
      }
      throw ReportQueryUnavailable('HTTP ${response.statusCode}');
    }
  }

  static bool _retryable(http.Response response) =>
      response.statusCode == 429 ||
      response.statusCode >= 500 ||
      (response.statusCode == 400 && !_isJson(response));

  static bool _isJson(http.Response response) {
    try {
      jsonDecode(utf8.decode(response.bodyBytes));
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _text(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final parts = body['candidates'][0]['content']['parts'] as List;
      final text = parts.map((p) => p['text'] ?? '').join();
      if (text.trim().isEmpty) throw const FormatException('empty');
      return text;
    } catch (_) {
      throw const ReportQueryUnavailable('unexpected response');
    }
  }

  /// JSON 字串，非 ASCII 字元一律寫成 `\uXXXX`（含 UTF-16 代理對）。
  static String asciiJson(Object? value) {
    final raw = jsonEncode(value);
    final out = StringBuffer();
    for (final unit in raw.codeUnits) {
      if (unit < 0x80) {
        out.writeCharCode(unit);
      } else {
        out.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
      }
    }
    return out.toString();
  }
}
