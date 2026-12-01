import 'dart:convert';

final _block = RegExp(r'<a2ui-json>([\s\S]*?)</a2ui-json>');
final _illegal = RegExp(r'[^\p{L}\p{N}_]', unicode: true);
final _digitStart = RegExp(r'^\p{N}', unicode: true);

/// 把 AI 回覆中不合 A2UI v1.0 規則的元件 id 改成合法名稱（WEB-A4）。
///
/// A2UI 的元件 id 必須是 UAX #31 識別字（字母、數字、底線，不以數字開頭）。
/// 2026-12-01 線上實測 Gemini 偶爾寫成 `tile-absent`，整份回覆會被拒絕；
/// 這裡把不合法的 id 換成底線版本，並一併更新其他元件對它的參照。
/// 合法的 id 與無法解析的區塊保持原樣，交給 a2ui_agent 判斷。
String normalizeComponentIds(String reply) => reply.replaceAllMapped(_block, (
  match,
) {
  final Object? json;
  try {
    json = jsonDecode(match.group(1)!);
  } catch (_) {
    return match.group(0)!;
  }
  final renames = <String, String>{};
  final used = <String>{};
  final components = <Map<String, dynamic>>[];
  void collect(Object? node) {
    if (node is List) {
      node.forEach(collect);
    } else if (node is Map<String, dynamic>) {
      final list = node['components'];
      if (list is List) {
        for (final c in list) {
          if (c is Map<String, dynamic> && c['id'] is String) {
            components.add(c);
            used.add(c['id'] as String);
          }
        }
      }
      node.values.forEach(collect);
    }
  }

  collect(json);
  for (final component in components) {
    final id = component['id'] as String;
    if (!_illegal.hasMatch(id) && !_digitStart.hasMatch(id) && id.isNotEmpty) {
      continue;
    }
    var legal = id.replaceAll(_illegal, '_');
    if (legal.isEmpty || _digitStart.hasMatch(legal)) legal = 'c_$legal';
    var candidate = legal;
    for (var n = 2; used.contains(candidate); n++) {
      candidate = '${legal}_$n';
    }
    used.add(candidate);
    renames[id] = candidate;
  }
  if (renames.isEmpty) return match.group(0)!;

  Object? rewrite(Object? value) => switch (value) {
    final String s => renames[s] ?? s,
    final List<dynamic> list => [for (final v in list) rewrite(v)],
    final Map<String, dynamic> map => {
      for (final e in map.entries) e.key: rewrite(e.value),
    },
    _ => value,
  };
  for (final component in components) {
    final rewritten = rewrite(component) as Map<String, dynamic>;
    component
      ..clear()
      ..addAll(rewritten);
  }
  return '<a2ui-json>\n${jsonEncode(json)}\n</a2ui-json>';
});
