import 'dart:convert';

import 'package:flutter/services.dart';

/// Kết quả từ bộ luật, không phải chẩn đoán y khoa.
class HealthRuleResult {
  final String label;
  final String level;
  final String? ruleId;
  final String explanation;
  final List<String> sourceIds;
  final String disclaimer;

  const HealthRuleResult({
    required this.label,
    required this.level,
    this.ruleId,
    this.explanation = '',
    this.sourceIds = const [],
    required this.disclaimer,
  });
}

/// Thực thi JSON first_match. Không gọi mạng, không tự gán ngữ cảnh đo.
class HealthRuleEngine {
  final Map<String, dynamic> _data;
  static const assetPath = 'assets/health/health_rules.json';

  HealthRuleEngine._(this._data);

  factory HealthRuleEngine.fromJson(String content) {
    final data = jsonDecode(content);
    if (data is! Map<String, dynamic> ||
        data['metrics'] is! Map<String, dynamic> ||
        data['sources'] is! Map<String, dynamic> ||
        data['disclaimer'] is! String ||
        data['evaluation'] is! Map<String, dynamic> ||
        data['evaluation']['strategy'] != 'first_match') {
      throw const FormatException('Bộ luật sức khỏe không hợp lệ');
    }
    return HealthRuleEngine._(data);
  }

  static Future<HealthRuleEngine> load({AssetBundle? bundle}) async {
    final content = await (bundle ?? rootBundle).loadString(assetPath);
    return HealthRuleEngine.fromJson(content);
  }

  String get version => _data['version'] as String;
  String get disclaimer => _data['disclaimer'] as String;

  Map<String, dynamic>? source(String id) {
    final entry = _data['sources'][id];
    return entry is Map<String, dynamic> ? Map.unmodifiable(entry) : null;
  }

  /// [metric] là HealthMetricType.storeName.
  /// context chỉ chứa dữ liệu đã xác nhận. age_years là tuổi tròn.
  /// Các quy tắc phân loại thông thường chỉ chạy trong phạm vi người lớn
  /// không mang thai. Cờ số đo đáng lưu ý BP/GLU không chờ xác nhận phạm vi.
  HealthRuleResult evaluate({
    required String metric,
    required double value,
    double? valueSecondary,
    Map<String, Object?> context = const {},
  }) {
    final spec = _data['metrics'][metric];
    if (spec is! Map<String, dynamic>) return _fallback('default_result');

    if (!value.isFinite ||
        (valueSecondary != null && !valueSecondary.isFinite)) {
      return _fallback('invalid_result');
    }
    final values = <String, Object?>{
      ...context,
      'value': value,
      'value_secondary': valueSecondary,
    };
    if (!_matches(spec['validity'], values)) {
      return _fallback('invalid_result');
    }
    // JSON v1.1 mô tả phép so sánh giữa hai trường bằng chuỗi.
    // Không thực thi chuỗi tùy ý như code.
    if (spec.containsKey('additional_validation')) {
      if (metric != 'blood_pressure' ||
          spec['additional_validation'] != 'value > value_secondary' ||
          valueSecondary == null || value <= valueSecondary) {
        return _fallback('invalid_result');
      }
    }
    if (spec['assessment_mode'] == 'tracking_only') {
      return HealthRuleResult(
        label: 'Theo dõi chỉ số',
        level: 'unknown',
        explanation: _strings(spec['notes']).join(' '),
        sourceIds: _strings(spec['source_ids']),
        disclaimer: disclaimer,
      );
    }

    final age = values['age_years'];
    final inScope = age is num && age.isFinite && age >= 18 &&
        age == age.truncateToDouble() && values['pregnant'] == false;
    final requiredContext = spec['required_context'];
    final contextMatches = requiredContext == null ||
        _matches(requiredContext, values);
    // IDs đã được xác định từ bản JSON v1.1. Đây chỉ là cờ số đo,
    // không phải phân loại lâm sàng ngoài phạm vi áp dụng.
    const safetyIds = {'BP-01', 'BP-11', 'GLU-01', 'GLU-02'};
    final rules = spec['rules'];
    if (rules is! List) return _fallback('default_result');
    for (final rule in rules) {
      if (rule is! Map<String, dynamic>) continue;
      final id = rule['id'] as String;
      final safety = safetyIds.contains(id);
      if ((!inScope || !contextMatches) && !safety) continue;
      if (!_matches(rule['when'], values)) continue;
      final explanation = rule['explanation'] as String? ?? '';
      return HealthRuleResult(
        ruleId: id,
        label: rule['label'] as String,
        level: rule['level'] as String,
        explanation: !inScope && safety
            ? '$explanation Chưa xác nhận phạm vi áp dụng; đây chỉ là cờ số đo, không phải phân loại y khoa.'
            : explanation,
        sourceIds: _strings(rule['source_ids']),
        disclaimer: disclaimer,
      );
    }
    return _fallback('default_result');
  }

  HealthRuleResult _fallback(String key) {
    final result = _data['evaluation'][key] as Map<String, dynamic>;
    return HealthRuleResult(
      label: result['label'] as String,
      level: result['level'] as String,
      disclaimer: disclaimer,
    );
  }

  static List<String> _strings(Object? value) => value is List
      ? List<String>.unmodifiable(value.whereType<String>())
      : const [];

  static bool _matches(Object? condition, Map<String, Object?> values) {
    if (condition is! Map<String, dynamic>) return false;
    if (condition.containsKey('all')) {
      final children = condition['all'];
      return children is List && children.isNotEmpty &&
          children.every((child) => _matches(child, values));
    }
    if (condition.containsKey('any')) {
      final children = condition['any'];
      return children is List && children.isNotEmpty &&
          children.any((child) => _matches(child, values));
    }
    final actual = values[condition['field']];
    final expected = condition['value'];
    if (actual == null || expected == null) return false;
    if (actual is num && !actual.isFinite) return false;
    if (condition['op'] == 'eq') return actual == expected;
    if (actual is! num || expected is! num || !expected.isFinite) {
      return false;
    }
    switch (condition['op']) {
      case 'gt': return actual > expected;
      case 'gte': return actual >= expected;
      case 'lt': return actual < expected;
      case 'lte': return actual <= expected;
      default: return false;
    }
  }
}
