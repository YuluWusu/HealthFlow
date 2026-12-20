import 'package:flutter/material.dart';

import '../data/auth_scope.dart';
import '../models/health_metric.dart';
import '../services/health_explanation_service.dart';
import '../services/health_rag_service.dart';
import '../services/remote_coach_service.dart';
import '../theme/app_theme.dart';
import '../utils/health_assessor.dart';
import '../utils/health_rule_engine.dart';

/// Đánh giá bản ghi mới nhất; thông tin bổ sung chỉ giữ trong phiên xem.
class HealthStandardizedScreen extends StatefulWidget {
  const HealthStandardizedScreen({
    super.key,
    required this.metrics,
    this.initialEngine,
  });

  final List<HealthMetric> metrics;
  final HealthRuleEngine? initialEngine;

  @override
  State<HealthStandardizedScreen> createState() =>
      _HealthStandardizedScreenState();
}

class _HealthStandardizedScreenState extends State<HealthStandardizedScreen> {
  late Future<HealthRuleEngine> _engine;
  late final Map<HealthMetricType, HealthMetric> _latest;
  late HealthMetricType _selected;
  final _age = TextEditingController();
  bool _notPregnant = false;
  String _setting = 'unknown';
  final _explanationService = const HealthExplanationService();
  int? _profileBirthAge;
  bool _ageInitialized = false;
  bool _aiBusy = false;
  int _revision = 0;
  String? _aiText;
  String? _aiError;

  void _clearAi() {
    _revision++;
    _aiText = null;
    _aiError = null;
  }

  @override
  void initState() {
    super.initState();
    _engine = widget.initialEngine != null
        ? Future<HealthRuleEngine>.value(widget.initialEngine!)
        : HealthRuleEngine.load();
    final sorted = [...widget.metrics]
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    _latest = {};
    for (final metric in sorted) {
      _latest.putIfAbsent(metric.type, () => metric);
    }
    _selected = HealthMetricType.values.firstWhere(
      _latest.containsKey,
      orElse: () => HealthMetricType.weight,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user =
        context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.currentUser;
    if (user != null && user.birthDate != null) {
      _profileBirthAge = user.age;
      if (!_ageInitialized && _age.text.trim().isEmpty) {
        _age.text = '${user.age}';
        _ageInitialized = true;
      }
    } else if (!_ageInitialized) {
      _ageInitialized = true;
    }
  }

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  void _select(HealthMetricType type) {
    if (type == _selected) return;
    setState(() {
      _clearAi();
      _selected = type;
      _age.text = _profileBirthAge != null ? '$_profileBirthAge' : '';
      _notPregnant = false;
      _setting = 'unknown';
    });
  }

  bool get _trackingOnly => _selected == HealthMetricType.weight ||
      _selected == HealthMetricType.steps;

  int? get _validAge {
    final age = int.tryParse(_age.text.trim());
    return age != null && age >= 1 && age <= 120 ? age : null;
  }

  Map<String, Object?> _ruleContext() {
    return {
      if (_validAge != null) 'age_years': _validAge,
      if (_notPregnant) 'pregnant': false,
      // Đây là lựa chọn bảng đối chiếu có điều kiện, không phải dữ liệu
      // xác nhận dân số của người dùng. Kết quả BMI luôn có chú thích này.
      if (_selected == HealthMetricType.bmi) 'adult_asian': true,
      if (_selected == HealthMetricType.bloodPressure && _setting != 'unknown')
        'measurement_setting': _setting,
      if (_selected == HealthMetricType.bloodGlucose && _setting != 'unknown')
        'glucose_context': _setting,
      if (_selected == HealthMetricType.heartRate && _setting != 'unknown')
        'resting': _setting == 'resting',
    };
  }

  IconData _metricIcon(HealthMetricType type) => switch (type) {
    HealthMetricType.weight => Icons.monitor_weight_outlined,
    HealthMetricType.bmi => Icons.accessibility_new_rounded,
    HealthMetricType.bloodPressure => Icons.speed_rounded,
    HealthMetricType.heartRate => Icons.favorite_outline_rounded,
    HealthMetricType.bloodGlucose => Icons.water_drop_outlined,
    HealthMetricType.sleep => Icons.bedtime_outlined,
    HealthMetricType.steps => Icons.directions_walk_rounded,
  };

  Map<String, String> get _options => switch (_selected) {
    HealthMetricType.bloodPressure => const {
      'unknown': 'Chưa rõ',
      'clinic': 'Đo tại cơ sở y tế',
      'home_single': 'Một lần đo tại nhà',
      'home_average': 'Số đo là trung bình nhiều lần tại nhà',
    },
    HealthMetricType.bloodGlucose => const {
      'unknown': 'Chưa rõ / loại đo khác',
      'fasting_venous_plasma': 'Huyết tương tĩnh mạch, nhịn ăn ≥ 8 giờ',
    },
    HealthMetricType.heartRate => const {
      'unknown': 'Chưa rõ',
      'resting': 'Đo lúc nghỉ',
      'not_resting': 'Không đo lúc nghỉ',
    },
    _ => const {},
  };

  String get _settingLabel => switch (_selected) {
    HealthMetricType.bloodPressure => 'Phương pháp đo huyết áp',
    HealthMetricType.bloodGlucose => 'Điều kiện xét nghiệm đường huyết',
    HealthMetricType.heartRate => 'Trạng thái khi đo nhịp tim',
    _ => 'Điều kiện đo',
  };

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _panel(BuildContext context, Widget child) => Material(
    color: AppTheme.surfaceOf(context),
    borderRadius: BorderRadius.circular(20),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: child,
    ),
  );

  Widget _heading(BuildContext context, IconData icon, String title) => Row(
    children: [
      Icon(icon, color: AppTheme.primary, size: 22),
      const SizedBox(width: 10),
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
    ],
  );

  Widget _selector(BuildContext context) => _panel(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Chọn chỉ số sức khỏe', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        DropdownButtonHideUnderline(
          child: DropdownButton<HealthMetricType>(
            isExpanded: true,
            value: _selected,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            items: [
              for (final type in HealthMetricType.values)
                DropdownMenuItem(
                  value: type,
                  child: Row(children: [
                    Icon(_metricIcon(type), color: AppTheme.primary, size: 23),
                    const SizedBox(width: 12),
                    Expanded(child: Text(type.label + (_latest.containsKey(type) ? '' : ' · Chưa có dữ liệu'), overflow: TextOverflow.ellipsis)),
                  ]),
                ),
            ],
            onChanged: (type) { if (type != null) _select(type); },
          ),
        ),
      ],
    ),
  );

  // Chỉ làm tròn khi hiển thị, không thay đổi dữ liệu đánh giá.
  String _formatMetricNumber(double value) {
    if (!value.isFinite) return '—';
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Widget _metricCard(BuildContext context, HealthMetric metric) {
    final unit = metric.type == HealthMetricType.bmi ? 'kg/m²' : metric.type.unit;
    final main = _formatMetricNumber(metric.value);
    final secondary = metric.valueSecondary;
    final number = secondary == null
        ? main
        : '$main/${_formatMetricNumber(secondary)}';
    return _panel(context, Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
          child: Icon(_metricIcon(metric.type), size: 31, color: AppTheme.primary),
        ),
        const SizedBox(height: 12),
        Text(metric.type.label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 5),
        Text.rich(TextSpan(children: [
          TextSpan(text: number, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: AppTheme.primary)),
          TextSpan(text: ' $unit', style: Theme.of(context).textTheme.bodyMedium),
        ]), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text('Ghi nhận ngày ${_date(metric.recordedAt)}', style: Theme.of(context).textTheme.bodySmall),
      ],
    ));
  }

  Widget _conditions(BuildContext context) => _panel(context, Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading(context, Icons.fact_check_outlined, 'Thông tin bổ sung'),
      const SizedBox(height: 6),
      const Text('Nhập thông tin đúng tại thời điểm ghi nhận chỉ số.'),
      const SizedBox(height: 12),
      TextField(
        controller: _age,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Tuổi (năm)',
          hintText: 'Ví dụ: 25',
          helperText: _profileBirthAge != null
              ? 'Tự động tính từ ngày sinh trong hồ sơ (có thể chỉnh sửa).'
              : 'Nhập tuổi (chưa cập nhật ngày sinh trong hồ sơ).',
          helperMaxLines: 2,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          errorText: _age.text.isNotEmpty && _validAge == null ? 'Nhập tuổi hợp lệ từ 1 đến 120' : null,
        ),
        onChanged: (_) => setState(_clearAi),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Xác nhận không mang thai tại thời điểm đo'),
        subtitle: const Text('Bao gồm trường hợp không áp dụng thai kỳ.'),
        value: _notPregnant,
        onChanged: (value) => setState(() {
          _clearAi();
          _notPregnant = value == true;
        }),
      ),
      if (_options.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(_settingLabel, style: Theme.of(context).textTheme.titleSmall),
        DropdownButton<String>(
          isExpanded: true,
          itemHeight: null,
          value: _setting,
          items: [for (final entry in _options.entries)
            DropdownMenuItem(value: entry.key, child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(entry.value, maxLines: 3)))],
          onChanged: (value) => setState(() {
            _clearAi();
            _setting = value ?? 'unknown';
          }),
        ),
      ],
      if (_selected == HealthMetricType.sleep)
        const Text('Chỉ áp dụng cho tổng thời lượng ngủ trong 24 giờ.'),
    ],
  ));

  String _unknownHint(HealthRuleResult result) {
    if (result.label == 'Dữ liệu không hợp lệ hoặc chưa có dữ liệu') {
      return 'Kiểm tra lại số đo và chỉnh sửa bản ghi trong mục Lịch sử.';
    }
    if (_validAge != null && _validAge! < 18) {
      return 'Bộ luật hiện tại chỉ đối chiếu cho người trưởng thành.';
    }
    if (_validAge == null || !_notPregnant) {
      return 'Bổ sung tuổi và xác nhận điều kiện áp dụng ở phía trên.';
    }
    return switch (_selected) {
      HealthMetricType.bloodPressure => 'Cần xác nhận phương pháp đo. Một lần đo tại nhà chưa đủ để kết luận bình thường hoặc tăng huyết áp.',
      HealthMetricType.bloodGlucose => 'Ngưỡng phân loại này cần xét nghiệm huyết tương tĩnh mạch lúc đói; không tự áp dụng cho số đo khác.',
      HealthMetricType.heartRate => 'Cần số đo lúc nghỉ để so sánh với khoảng tham chiếu.',
      _ => 'Dữ liệu hiện tại chưa đáp ứng điều kiện của bộ luật.',
    };
  }

  Widget _resultCard(BuildContext context, HealthRuleResult result) {
    final colors = Theme.of(context).colorScheme;
    final color = switch (result.level) {
      'normal' => AppTheme.primary,
      'caution' => AppTheme.isDark(context) ? Colors.orange.shade300 : Colors.orange.shade900,
      'alert' => colors.error,
      _ => colors.onSurfaceVariant,
    };
    final statusIcon = switch (result.level) {
      'normal' => Icons.check_circle_outline_rounded,
      'caution' => Icons.info_outline_rounded,
      'alert' => Icons.warning_amber_rounded,
      _ => _trackingOnly ? Icons.timeline_rounded : Icons.info_outline_rounded,
    };
    final title = _trackingOnly && result.ruleId == null && result.explanation.isNotEmpty
        ? (_selected == HealthMetricType.weight ? 'Theo dõi cân nặng' : 'Theo dõi vận động')
        : result.label;
    final explanation = result.explanation.isNotEmpty
        ? result.explanation
        : _unknownHint(result);
    return _panel(context, Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(context, Icons.analytics_outlined, 'Kết quả đánh giá'),
        const SizedBox(height: 14),
        if (_selected == HealthMetricType.bmi) ...[
          Text('Kết quả đối chiếu có điều kiện theo bảng BMI người trưởng thành châu Á. Chỉ áp dụng nếu bạn thuộc nhóm này.', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(statusIcon, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 12),
        Text(explanation, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5)),
        if (_selected == HealthMetricType.weight) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => _select(HealthMetricType.bmi),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(_latest.containsKey(HealthMetricType.bmi) ? 'Xem đánh giá BMI' : 'Kiểm tra dữ liệu BMI'),
          ),
        ],
      ],
    ));
  }

  Widget _missingCard(BuildContext context) => _panel(context, Column(
    children: [
      CircleAvatar(radius: 30, backgroundColor: AppTheme.primary.withValues(alpha: 0.12), child: Icon(_metricIcon(_selected), color: AppTheme.primary, size: 30)),
      const SizedBox(height: 14),
      Text('Chưa có dữ liệu ${_selected.label.toLowerCase()}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Text(_selected == HealthMetricType.bmi
          ? 'BMI được tính từ chiều cao và cân nặng. Hãy kiểm tra chiều cao trong hồ sơ cá nhân và ghi nhận cân nặng ở màn hình Sức khỏe.'
          : 'Hãy quay lại Sức khỏe, chọn Thêm chỉ số ở Tổng quan hoặc Lịch sử và ghi nhận số đo. Sau đó mở lại màn hình này.', textAlign: TextAlign.center),
      const SizedBox(height: 16),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Quay lại bổ sung chỉ số'),
      )),
    ],
  ));

  Future<void> _explain(HealthMetric metric, HealthRuleEngine engine) async {
    if (_aiBusy || !RemoteCoachService.isConfigured) return;
    final revision = _revision;
    final ruleContext = _ruleContext();
    setState(() {
      _aiBusy = true;
      _aiText = null;
      _aiError = null;
    });
    String? answer;
    try {
      final rag = await HealthRagService.load();
      if (!mounted || revision != _revision) {
        if (mounted) setState(() => _aiBusy = false);
        return;
      }
      answer = await _explanationService.explain(
        metric: metric, engine: engine, rag: rag,
        context: ruleContext, syntheticDataConfirmed: true,
      );
    } catch (_) {
      answer = null;
    }
    if (!mounted) return;
    setState(() {
      _aiBusy = false;
      if (revision != _revision) return;
      _aiText = answer;
      if (answer == null) {
        _aiError = 'Chưa nhận được giải thích từ AI. Bạn có thể thử lại. '
            'Kết quả đánh giá offline vẫn được giữ nguyên.';
      }
    });
  }

  Widget _aiSection(BuildContext context, HealthMetric metric,
      HealthRuleEngine engine, HealthRuleResult result) {
    final configured = RemoteCoachService.isConfigured;
    final eligible = HealthExplanationService.canExplain(metric.type, result);
    final hint = HealthExplanationService.needsImmediateLocalHandling(result)
        ? 'Ưu tiên nội dung cảnh báo ở trên, không chờ AI.'
        : !eligible ? 'Cần đủ điều kiện đánh giá trước khi giải thích.'
        : !configured ? 'Chưa cấu hình máy chủ AI (HEALTHFLOW_API_BASE_URL).' : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: configured && eligible && !_aiBusy
              ? () => _explain(metric, engine) : null,
          icon: _aiBusy
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_outlined),
          label: Text(_aiBusy ? 'Đang giải thích…' : 'Giải thích bằng AI'),
        ),
        if (hint != null)
          Text(hint, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
        if (_aiError != null) ...[
          const SizedBox(height: 8),
          Text(_aiError!, style: Theme.of(context).textTheme.bodySmall),
        ],
        if (_aiText != null) ...[
          const SizedBox(height: 14),
          _panel(context, Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(context, Icons.auto_awesome_outlined, 'Giải thích bằng AI'),
              const SizedBox(height: 12),
              Text(_aiText!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5)),
              const SizedBox(height: 8),
              Text('Nội dung AI có thể chưa chính xác; chỉ mang tính tham khảo.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          )),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(title: const Text('Đánh giá sức khỏe'), centerTitle: false),
      body: FutureBuilder<HealthRuleEngine>(
        future: _engine,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 36),
                const SizedBox(height: 12),
                const Text('Không đọc được bộ luật sức khỏe.', textAlign: TextAlign.center),
                TextButton(onPressed: () => setState(() { _engine = HealthRuleEngine.load(); }), child: const Text('Thử lại')),
              ],
            )));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final engine = snapshot.data!;
          final metric = _latest[_selected];
          final result = metric == null ? null : HealthAssessor.assessStandardized(metric, engine: engine, context: _ruleContext());
          return SafeArea(child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              _selector(context),
              const SizedBox(height: 14),
              if (metric == null || result == null)
                _missingCard(context)
              else ...[
                _metricCard(context, metric),
                const SizedBox(height: 14),
                if (!_trackingOnly) ...[
                  _conditions(context),
                  const SizedBox(height: 14),
                ],
                _resultCard(context, result),
                const SizedBox(height: 14),
                _aiSection(context, metric, engine, result),
              ],
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.textSecondaryOf(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Kết quả đối chiếu theo tài liệu tham chiếu công khai nhằm mục đích giáo dục sức khỏe, không thay thế chẩn đoán bác sĩ.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                ),
              ]),
            ],
          ));
        },
      ),
    );
  }
}
