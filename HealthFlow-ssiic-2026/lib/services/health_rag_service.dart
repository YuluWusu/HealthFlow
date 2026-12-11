import 'dart:convert';

import 'package:flutter/services.dart';

import '../utils/health_rule_engine.dart';

/// Truy xuất có cấu trúc theo loại chỉ số và mã luật, không gọi mạng.
class HealthKnowledgeChunk {
  const HealthKnowledgeChunk({
    required this.id,
    required this.metric,
    required this.sourceId,
    required this.document,
    required this.section,
    required this.url,
    required this.ruleIds,
    required this.text,
  });

  final String id, metric, sourceId, document, section, url, text;
  final List<String> ruleIds;

  factory HealthKnowledgeChunk.fromMap(Map<String, dynamic> map) =>
      HealthKnowledgeChunk(
        id: map['id'] as String,
        metric: map['metric'] as String,
        sourceId: map['source_id'] as String,
        document: map['document'] as String,
        section: map['section'] as String,
        url: map['url'] as String,
        ruleIds: List<String>.unmodifiable(
          (map['rule_ids'] as List).cast<String>(),
        ),
        text: map['text'] as String,
      );
}

class HealthRagService {
  static const assetPath = 'assets/health/health_knowledge.json';

  HealthRagService._(this._chunks, this._ruleSetVersion);

  final List<HealthKnowledgeChunk> _chunks;
  final String _ruleSetVersion;

  factory HealthRagService.fromJson(String content) {
    final data = jsonDecode(content);
    if (data is! Map<String, dynamic> ||
        data['chunks'] is! List || data['rule_set_version'] is! String) {
      throw const FormatException('Kho kiến thức không hợp lệ');
    }
    final chunks = (data['chunks'] as List)
        .map((entry) => HealthKnowledgeChunk.fromMap(
            entry as Map<String, dynamic>))
        .toList(growable: false);
    return HealthRagService._(List.unmodifiable(chunks),
        data['rule_set_version'] as String);
  }

  static Future<HealthRagService> load({AssetBundle? bundle}) async =>
      HealthRagService.fromJson(
        await (bundle ?? rootBundle).loadString(assetPath),
      );

  /// Ưu tiên đoạn khớp mã luật, sau đó đoạn chung cùng chỉ số.
  /// Không trả đoạn dành cho luật khác hoặc nguồn không khớp bộ luật.
  List<HealthKnowledgeChunk> retrieve({
    required String metric,
    required HealthRuleResult result,
    required HealthRuleEngine engine,
  }) {
    if (engine.version != _ruleSetVersion) return const [];
    // Không diễn giải một phân loại chưa có căn cứ. Hai chỉ số tracking
    // chỉ được phép khi engine thật sự trả về kết quả theo dõi.
    if (result.ruleId == null &&
        !(const {'weight', 'steps'}.contains(metric) &&
          result.sourceIds.isNotEmpty && result.explanation.isNotEmpty)) {
      return const [];
    }
    bool valid(HealthKnowledgeChunk chunk) {
      final source = engine.source(chunk.sourceId);
      return chunk.metric == metric &&
          source != null && source['url'] == chunk.url &&
          (chunk.ruleIds.isEmpty || chunk.ruleIds.contains(result.ruleId));
    }
    final matches = _chunks.where(valid).toList();
    matches.sort((a, b) {
      int rank(HealthKnowledgeChunk c) =>
          (c.ruleIds.isNotEmpty ? 2 : 0) +
          (result.sourceIds.contains(c.sourceId) ? 1 : 0);
      final order = rank(b).compareTo(rank(a));
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    return List.unmodifiable(matches);
  }

  /// Chỉ tạo ngữ cảnh nguồn, chưa gửi Gemini. Không thêm hồ sơ cá nhân.
  String buildReferenceContext({
    required String metric,
    required HealthRuleResult result,
    required HealthRuleEngine engine,
  }) {
    final chunks = retrieve(metric: metric, result: result, engine: engine);
    if (chunks.isEmpty) return '';
    return chunks.map((c) =>
      '[${c.sourceId} / ${c.id}] ${c.document}\n'
      'Mục: ${c.section}\nNguồn: ${c.url}\n${c.text}',
    ).join('\n\n');
  }
}
