import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/pose_telemetry_response.dart';

/// Bảng hiển thị Telemetry theo thời gian thực (phase pills, rep scores, biểu đồ quỹ đạo,
/// chỉ số đánh số 1..4 khớp skeleton và checklist từng rep) bằng `CustomPainter`.
class PoseTelemetryPanel extends StatelessWidget {
  const PoseTelemetryPanel({
    super.key,
    required this.telemetryListenable,
    required this.expandedListenable,
    required this.onToggleExpanded,
  });

  final ValueListenable<PoseTelemetryResponse> telemetryListenable;
  final ValueListenable<bool> expandedListenable;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PoseTelemetryResponse>(
      valueListenable: telemetryListenable,
      builder: (context, telemetry, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: expandedListenable,
          builder: (context, expanded, _) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: const Color(0xCC0F172A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final details = ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 210),
                    child: SingleChildScrollView(
                      child: _ExpandedTelemetryDetails(telemetry: telemetry),
                    ),
                  );
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PhaseAndScoreHeader(
                        telemetry: telemetry,
                        expanded: expanded,
                        onToggleExpanded: onToggleExpanded,
                      ),
                      if (telemetry.repScores.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _RepScoreStrip(repScores: telemetry.repScores),
                      ],
                      if (expanded) ...[
                        const SizedBox(height: 8),
                        if (constraints.hasBoundedHeight)
                          Flexible(child: details)
                        else
                          details,
                      ],
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _PhaseAndScoreHeader extends StatelessWidget {
  const _PhaseAndScoreHeader({
    required this.telemetry,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final PoseTelemetryResponse telemetry;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final phase in telemetry.phases)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: phase == telemetry.activePhase
                        ? const Color(0xFF0EA5E9)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    phase.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: phase == telemetry.activePhase
                          ? Colors.white
                          : Colors.white60,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0x2610B981),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x6610B981)),
          ),
          child: Text(
            '${telemetry.overallScore}/100',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFF34D399),
            ),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: onToggleExpanded,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  expanded ? 'Thu gọn' : 'Chi tiết',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RepScoreStrip extends StatelessWidget {
  const _RepScoreStrip({required this.repScores});

  final List<PoseRepScore> repScores;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final r in repScores)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: r.status == 'in_progress'
                    ? const Color(0x330EA5E9)
                    : Colors.black.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: r.status == 'in_progress'
                      ? const Color(0xFF38BDF8)
                      : Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Text(
                'rep ${r.repIndex}: ${r.score ?? '-'}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExpandedTelemetryDetails extends StatelessWidget {
  const _ExpandedTelemetryDetails({required this.telemetry});

  final PoseTelemetryResponse telemetry;

  @override
  Widget build(BuildContext context) {
    final arrow = telemetry.speedDirection == 'rising'
        ? '▲'
        : (telemetry.speedDirection == 'lowering' ? '▼' : '•');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    telemetry.chartTitle,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 46,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _TrajectorySparklinePainter(
                        points: telemetry.chartSeries,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${telemetry.primarySpeedValue.toStringAsFixed(2)} ${telemetry.primarySpeedUnit} $arrow',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  telemetry.speedLabel,
                  style: const TextStyle(fontSize: 9.5, color: Colors.white60),
                ),
              ],
            ),
          ],
        ),
        if (telemetry.repNumbers.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final n in telemetry.repNumbers)
                Text(
                  '${n.label}: ${n.formatted}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
        if (telemetry.liveMetrics.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Live',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF7DD3FC),
            ),
          ),
          const SizedBox(height: 4),
          for (final m in telemetry.liveMetrics)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  if (m.pinNumber != null)
                    Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFACC15),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${m.pinNumber}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      m.label,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    m.formatted,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFDE047),
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (telemetry.repChecks.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            'Rep checks',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF7DD3FC),
            ),
          ),
          const SizedBox(height: 4),
          for (final chk in telemetry.repChecks)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  Icon(
                    _checkIcon(chk.status),
                    size: 13,
                    color: _checkColor(chk.status),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      chk.label,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                  Text(
                    chk.status.wireName,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _checkColor(chk.status),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  static IconData _checkIcon(PoseRepCheckStatus status) {
    return switch (status) {
      PoseRepCheckStatus.passed => Icons.check_circle_rounded,
      PoseRepCheckStatus.warning => Icons.warning_amber_rounded,
      PoseRepCheckStatus.failed => Icons.cancel_rounded,
      PoseRepCheckStatus.waiting => Icons.hourglass_empty_rounded,
    };
  }

  static Color _checkColor(PoseRepCheckStatus status) {
    return switch (status) {
      PoseRepCheckStatus.passed => const Color(0xFF34D399),
      PoseRepCheckStatus.warning => const Color(0xFFFBBF24),
      PoseRepCheckStatus.failed => const Color(0xFFF87171),
      PoseRepCheckStatus.waiting => Colors.white54,
    };
  }
}

class _TrajectorySparklinePainter extends CustomPainter {
  _TrajectorySparklinePainter({required this.points});

  final List<PoseChartPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      bgPaint,
    );

    if (points.length < 2) return;

    var minY = points.first.value;
    var maxY = points.first.value;
    for (final p in points) {
      if (p.value < minY) minY = p.value;
      if (p.value > maxY) maxY = p.value;
    }
    final spanY = math.max(1e-3, maxY - minY);

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * (size.width - 8) + 4;
      final normY = (points[i].value - minY) / spanY;
      final y = size.height - 6 - normY * (size.height - 12);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _TrajectorySparklinePainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
