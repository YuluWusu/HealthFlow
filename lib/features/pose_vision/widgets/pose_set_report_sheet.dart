import 'dart:async';

import 'package:flutter/material.dart';

import '../models/pose_telemetry_response.dart';
import '../services/pose_rag_explanation_service.dart';

/// Sheet báo cáo phân tích kỹ thuật sau hiệp (bố cục tiếng Việt + tùy chọn Gemini RAG).
class PoseSetReportSheet extends StatefulWidget {
  const PoseSetReportSheet({
    super.key,
    required this.initialReport,
    this.ragService = const PoseRagExplanationService(),
    required this.onSaveWorkout,
  });

  final PoseSetReportResponse initialReport;
  final PoseRagExplanationService ragService;
  final Future<void> Function() onSaveWorkout;

  @override
  State<PoseSetReportSheet> createState() => _PoseSetReportSheetState();
}

class _PoseSetReportSheetState extends State<PoseSetReportSheet> {
  late PoseSetReportResponse _report;
  bool _loadingRag = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _report = widget.initialReport;
    unawaited(_loadRagInsight());
  }

  Future<void> _loadRagInsight() async {
    final enriched = await widget.ragService.enrichReport(_report);
    if (!mounted) return;
    setState(() {
      _report = enriched;
      _loadingRag = false;
    });
  }

  Future<void> _handleSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSaveWorkout();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                  children: [
                    Text(
                      _report.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _report.subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF475569),
                        height: 1.4,
                      ),
                    ),
                    if (_report.perRepGauges.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _RepGaugeRow(gauges: _report.perRepGauges),
                    ],
                    const SizedBox(height: 14),
                    _KpiSummaryGrid(report: _report),
                    const SizedBox(height: 16),
                    _ReportSection(
                      title: 'Đánh giá',
                      body: _report.assessment,
                    ),
                    const SizedBox(height: 12),
                    _ReportSection(
                      title: _report.detectedVariantLabel,
                      body: _report.variantExplanation,
                    ),
                    const SizedBox(height: 12),
                    _ReportSection(
                      title: 'Cách đo',
                      body: _report.measurementMethod,
                    ),
                    const SizedBox(height: 12),
                    _RagInsightCard(
                      loading: _loadingRag,
                      narrative: _report.ragNarrative,
                      sources: _report.ragSources,
                    ),
                    if (_report.actionItems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Buổi tập tới: 3 điều cần làm',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final item in _report.actionItems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0EA5E9),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  '${item.priority}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    Text(
                                      item.detail,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF475569),
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: const Text('Tập tiếp'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _handleSave,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle_rounded, size: 18),
                          label: const Text(
                            'Lưu buổi tập',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RepGaugeRow extends StatelessWidget {
  const _RepGaugeRow({required this.gauges});

  final List<PoseRepScore> gauges;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        for (final g in gauges)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${g.score ?? '-'}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF10B981),
                  ),
                ),
                Text(
                  'lần ${g.repIndex}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _KpiSummaryGrid extends StatelessWidget {
  const _KpiSummaryGrid({required this.report});

  final PoseSetReportResponse report;

  @override
  Widget build(BuildContext context) {
    final kpis = <(String, String)>[
      ('${report.repsAnalyzed}', 'lần đo (${report.framesValid}/${report.framesTotal} frame)'),
      ('${report.averageScore}/100', 'điểm trung bình'),
      (report.detectedVariantLabel, report.detectedVariantNote),
      ('${report.errorCount} + ${report.cautionCount}', 'lỗi cần sửa + lưu ý'),
      (
        '${report.avgSpeed.toStringAsFixed(2)} ${report.speedUnit}',
        'tốc độ TB (giảm ${report.speedDropPct.toStringAsFixed(0)}%)',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        children: [
          for (final (val, label) in kpis)
            SizedBox(
              width: 145,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    val,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ReportSection extends StatelessWidget {
  const _ReportSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF334155),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _RagInsightCard extends StatelessWidget {
  const _RagInsightCard({
    required this.loading,
    required this.narrative,
    required this.sources,
  });

  final bool loading;
  final String? narrative;
  final List<String> sources;

  @override
  Widget build(BuildContext context) {
    if (!loading && (narrative == null || narrative!.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 16, color: Color(0xFF2563EB)),
              SizedBox(width: 6),
              Text(
                'Phân tích chuyên sâu (AI + RAG)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (loading)
            const Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text(
                  'Đang tổng hợp nhận xét từ kho kiến thức...',
                  style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
                ),
              ],
            )
          else ...[
            Text(
              narrative!,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF1E293B),
                height: 1.4,
              ),
            ),
            if (sources.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Nguồn tham chiếu: ${sources.join(' · ')}',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
