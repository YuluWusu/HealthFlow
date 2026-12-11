import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'pose_metrics.dart';

enum PoseMetricSeverity {
  good('good'),
  warning('warning'),
  error('error'),
  neutral('neutral');

  const PoseMetricSeverity(this.wireName);
  final String wireName;

  static PoseMetricSeverity fromWire(String? raw) {
    return PoseMetricSeverity.values.firstWhere(
      (e) => e.wireName == raw,
      orElse: () => PoseMetricSeverity.neutral,
    );
  }
}

enum PoseRepCheckStatus {
  passed('passed'),
  warning('warning'),
  failed('failed'),
  waiting('waiting');

  const PoseRepCheckStatus(this.wireName);
  final String wireName;

  static PoseRepCheckStatus fromWire(String? raw) {
    return PoseRepCheckStatus.values.firstWhere(
      (e) => e.wireName == raw,
      orElse: () => PoseRepCheckStatus.waiting,
    );
  }
}

enum PoseRepCheckCategory {
  error('error'),
  caution('caution'),
  variant('variant');

  const PoseRepCheckCategory(this.wireName);
  final String wireName;

  static PoseRepCheckCategory fromWire(String? raw) {
    return PoseRepCheckCategory.values.firstWhere(
      (e) => e.wireName == raw,
      orElse: () => PoseRepCheckCategory.caution,
    );
  }
}

@immutable
class PoseRepScore {
  const PoseRepScore({
    required this.repIndex,
    required this.score,
    required this.status,
  });

  final int repIndex;
  final int? score;
  final String status;

  Map<String, Object?> toJson() => <String, Object?>{
    'rep_index': repIndex,
    'score': score,
    'status': status,
  };

  factory PoseRepScore.fromJson(Map<String, dynamic> json) => PoseRepScore(
    repIndex: (json['rep_index'] as num).toInt(),
    score: (json['score'] as num?)?.toInt(),
    status: json['status'] as String? ?? 'pending',
  );
}

@immutable
class PoseChartPoint {
  const PoseChartPoint({
    required this.timeSeconds,
    required this.value,
    required this.repIndex,
    required this.speed,
  });

  final double timeSeconds;
  final double value;
  final int repIndex;
  final double speed;

  Map<String, Object?> toJson() => <String, Object?>{
    't_s': timeSeconds,
    'y': value,
    'rep_index': repIndex,
    'speed': speed,
  };

  factory PoseChartPoint.fromJson(Map<String, dynamic> json) => PoseChartPoint(
    timeSeconds: (json['t_s'] as num).toDouble(),
    value: (json['y'] as num).toDouble(),
    repIndex: (json['rep_index'] as num).toInt(),
    speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
  );
}

@immutable
class PoseMetricEntry {
  const PoseMetricEntry({
    required this.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.formatted,
  });

  final String key;
  final String label;
  final double? value;
  final String unit;
  final String formatted;

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'label': label,
    'value': value,
    'unit': unit,
    'formatted': formatted,
  };

  factory PoseMetricEntry.fromJson(Map<String, dynamic> json) =>
      PoseMetricEntry(
        key: json['key'] as String,
        label: json['label'] as String,
        value: (json['value'] as num?)?.toDouble(),
        unit: json['unit'] as String? ?? '',
        formatted: json['formatted'] as String? ?? '...',
      );
}

@immutable
class PoseLiveMetric {
  const PoseLiveMetric({
    required this.pinNumber,
    required this.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.formatted,
    required this.anchorLandmark,
    required this.severity,
  });

  final int? pinNumber;
  final String key;
  final String label;
  final double? value;
  final String unit;
  final String formatted;
  final PoseLandmarkType? anchorLandmark;
  final PoseMetricSeverity severity;

  Map<String, Object?> toJson() => <String, Object?>{
    'pin_number': pinNumber,
    'key': key,
    'label': label,
    'value': value,
    'unit': unit,
    'formatted': formatted,
    'anchor_landmark': anchorLandmark?.name,
    'severity': severity.wireName,
  };

  factory PoseLiveMetric.fromJson(Map<String, dynamic> json) {
    final lmName = json['anchor_landmark'] as String?;
    PoseLandmarkType? anchor;
    if (lmName != null) {
      for (final t in PoseLandmarkType.values) {
        if (t.name == lmName) {
          anchor = t;
          break;
        }
      }
    }
    return PoseLiveMetric(
      pinNumber: (json['pin_number'] as num?)?.toInt(),
      key: json['key'] as String,
      label: json['label'] as String,
      value: (json['value'] as num?)?.toDouble(),
      unit: json['unit'] as String? ?? '',
      formatted: json['formatted'] as String? ?? '...',
      anchorLandmark: anchor,
      severity: PoseMetricSeverity.fromWire(json['severity'] as String?),
    );
  }
}

@immutable
class PoseRepCheck {
  const PoseRepCheck({
    required this.key,
    required this.label,
    required this.status,
    required this.category,
  });

  final String key;
  final String label;
  final PoseRepCheckStatus status;
  final PoseRepCheckCategory category;

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'label': label,
    'status': status.wireName,
    'category': category.wireName,
  };

  factory PoseRepCheck.fromJson(Map<String, dynamic> json) => PoseRepCheck(
    key: json['key'] as String,
    label: json['label'] as String,
    status: PoseRepCheckStatus.fromWire(json['status'] as String?),
    category: PoseRepCheckCategory.fromWire(json['category'] as String?),
  );
}

@immutable
class PosePlumbLine {
  const PosePlumbLine({required this.label, required this.xNorm});

  final String label;
  final double xNorm;

  Map<String, Object?> toJson() => <String, Object?>{
    'label': label,
    'x_norm': xNorm,
  };

  factory PosePlumbLine.fromJson(Map<String, dynamic> json) => PosePlumbLine(
    label: json['label'] as String? ?? '',
    xNorm: (json['x_norm'] as num).toDouble(),
  );
}

/// Hợp đồng dữ liệu Telemetry trả về theo thời gian thực (~30 FPS) cho UI Mobile.
@immutable
class PoseTelemetryResponse {
  const PoseTelemetryResponse({
    required this.schemaVersion,
    required this.sessionId,
    required this.exerciseId,
    required this.displayName,
    required this.detectedVariant,
    required this.cameraView,
    required this.isHoldBased,
    required this.frameIndex,
    required this.timestampMs,
    required this.fps,
    required this.poseDetected,
    required this.poseConfidence,
    required this.isCalibrated,
    required this.overallScore,
    required this.currentRepIndex,
    required this.targetReps,
    required this.activePhase,
    required this.phases,
    required this.statusBannerText,
    required this.statusSeverity,
    required this.repScores,
    required this.primarySpeedValue,
    required this.primarySpeedUnit,
    required this.speedDirection,
    required this.speedLabel,
    required this.chartTitle,
    required this.chartYUnit,
    required this.chartSeries,
    required this.repNumbers,
    required this.liveMetrics,
    required this.plumbLines,
    required this.repChecks,
  });

  final String schemaVersion;
  final String sessionId;
  final String exerciseId;
  final String displayName;
  final String detectedVariant;
  final String cameraView;
  final bool isHoldBased;

  final int frameIndex;
  final int timestampMs;
  final double fps;
  final bool poseDetected;
  final double poseConfidence;
  final bool isCalibrated;

  final int overallScore;
  final int currentRepIndex;
  final int targetReps;
  final String activePhase;
  final List<String> phases;
  final String statusBannerText;
  final PoseMetricSeverity statusSeverity;

  final List<PoseRepScore> repScores;
  final double primarySpeedValue;
  final String primarySpeedUnit;
  final String speedDirection;
  final String speedLabel;
  final String chartTitle;
  final String chartYUnit;
  final List<PoseChartPoint> chartSeries;

  final List<PoseMetricEntry> repNumbers;
  final List<PoseLiveMetric> liveMetrics;
  final List<PosePlumbLine> plumbLines;
  final List<PoseRepCheck> repChecks;

  factory PoseTelemetryResponse.initial(
    PoseExerciseType exercise, {
    String sessionId = 'session_init',
    int targetReps = 5,
  }) {
    final phases = exercise.isHoldBased
        ? const <String>['setup', 'hold', 'release']
        : const <String>['up', 'down', 'lockout'];
    return PoseTelemetryResponse(
      schemaVersion: '1.0.0',
      sessionId: sessionId,
      exerciseId: exercise.id,
      displayName: exercise.shortLabel.toUpperCase(),
      detectedVariant: exercise == PoseExerciseType.frontLever
          ? 'front_lever_full'
          : 'pushup_standard',
      cameraView: 'side',
      isHoldBased: exercise.isHoldBased,
      frameIndex: 0,
      timestampMs: 0,
      fps: 0.0,
      poseDetected: false,
      poseConfidence: 0.0,
      isCalibrated: false,
      overallScore: 0,
      currentRepIndex: 1,
      targetReps: exercise.isHoldBased ? 1 : targetReps,
      activePhase: phases.first,
      phases: phases,
      statusBannerText: 'Đưa toàn bộ cơ thể vào khung hình',
      statusSeverity: PoseMetricSeverity.neutral,
      repScores: const <PoseRepScore>[],
      primarySpeedValue: 0.0,
      primarySpeedUnit: 'bh/s',
      speedDirection: 'static',
      speedLabel: exercise.isHoldBased ? 'độ ổn định thân' : 'tốc độ lên/xuống',
      chartTitle: exercise.isHoldBased
          ? 'Góc nghiêng trục Vai-Hông (°)'
          : 'Độ cao vai chuẩn hóa (bh)',
      chartYUnit: exercise.isHoldBased ? '°' : 'bh',
      chartSeries: const <PoseChartPoint>[],
      repNumbers: const <PoseMetricEntry>[],
      liveMetrics: const <PoseLiveMetric>[],
      plumbLines: const <PosePlumbLine>[],
      repChecks: const <PoseRepCheck>[],
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'schema_version': schemaVersion,
    'session_id': sessionId,
    'exercise': <String, Object?>{
      'id': exerciseId,
      'display_name': displayName,
      'detected_variant': detectedVariant,
      'camera_view': cameraView,
      'is_hold_based': isHoldBased,
    },
    'frame': <String, Object?>{
      'frame_index': frameIndex,
      'timestamp_ms': timestampMs,
      'fps': fps,
      'pose_detected': poseDetected,
      'pose_confidence': poseConfidence,
      'is_calibrated': isCalibrated,
    },
    'summary': <String, Object?>{
      'overall_score': overallScore,
      'current_rep_index': currentRepIndex,
      'target_reps': targetReps,
      'active_phase': activePhase,
      'phases': phases,
      'status_banner': <String, Object?>{
        'text': statusBannerText,
        'severity': statusSeverity.wireName,
      },
    },
    'rep_scores': repScores.map((e) => e.toJson()).toList(growable: false),
    'kinematics': <String, Object?>{
      'primary_speed': <String, Object?>{
        'value': primarySpeedValue,
        'unit': primarySpeedUnit,
        'direction': speedDirection,
        'label': speedLabel,
      },
      'chart': <String, Object?>{
        'title': chartTitle,
        'y_unit': chartYUnit,
        'series': chartSeries.map((e) => e.toJson()).toList(growable: false),
      },
    },
    'rep_numbers': repNumbers.map((e) => e.toJson()).toList(growable: false),
    'live_metrics': liveMetrics.map((e) => e.toJson()).toList(growable: false),
    'overlay_guides': <String, Object?>{
      'plumb_lines': plumbLines.map((e) => e.toJson()).toList(growable: false),
    },
    'rep_checks': repChecks.map((e) => e.toJson()).toList(growable: false),
  };

  factory PoseTelemetryResponse.fromJson(Map<String, dynamic> json) {
    final ex = json['exercise'] as Map<String, dynamic>;
    final frame = json['frame'] as Map<String, dynamic>;
    final summary = json['summary'] as Map<String, dynamic>;
    final banner = summary['status_banner'] as Map<String, dynamic>;
    final kin = json['kinematics'] as Map<String, dynamic>;
    final speed = kin['primary_speed'] as Map<String, dynamic>;
    final chart = kin['chart'] as Map<String, dynamic>;
    final guides =
        (json['overlay_guides'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};

    return PoseTelemetryResponse(
      schemaVersion: json['schema_version'] as String? ?? '1.0.0',
      sessionId: json['session_id'] as String? ?? '',
      exerciseId: ex['id'] as String,
      displayName: ex['display_name'] as String,
      detectedVariant: ex['detected_variant'] as String? ?? '',
      cameraView: ex['camera_view'] as String? ?? 'side',
      isHoldBased: ex['is_hold_based'] as bool? ?? false,
      frameIndex: (frame['frame_index'] as num).toInt(),
      timestampMs: (frame['timestamp_ms'] as num).toInt(),
      fps: (frame['fps'] as num).toDouble(),
      poseDetected: frame['pose_detected'] as bool? ?? false,
      poseConfidence: (frame['pose_confidence'] as num).toDouble(),
      isCalibrated: frame['is_calibrated'] as bool? ?? false,
      overallScore: (summary['overall_score'] as num).toInt(),
      currentRepIndex: (summary['current_rep_index'] as num).toInt(),
      targetReps: (summary['target_reps'] as num).toInt(),
      activePhase: summary['active_phase'] as String,
      phases: List<String>.unmodifiable(
        (summary['phases'] as List).cast<String>(),
      ),
      statusBannerText: banner['text'] as String? ?? '',
      statusSeverity: PoseMetricSeverity.fromWire(banner['severity'] as String?),
      repScores: List<PoseRepScore>.unmodifiable(
        (json['rep_scores'] as List).map(
          (e) => PoseRepScore.fromJson(e as Map<String, dynamic>),
        ),
      ),
      primarySpeedValue: (speed['value'] as num).toDouble(),
      primarySpeedUnit: speed['unit'] as String? ?? 'bh/s',
      speedDirection: speed['direction'] as String? ?? 'static',
      speedLabel: speed['label'] as String? ?? '',
      chartTitle: chart['title'] as String? ?? '',
      chartYUnit: chart['y_unit'] as String? ?? '',
      chartSeries: List<PoseChartPoint>.unmodifiable(
        (chart['series'] as List).map(
          (e) => PoseChartPoint.fromJson(e as Map<String, dynamic>),
        ),
      ),
      repNumbers: List<PoseMetricEntry>.unmodifiable(
        (json['rep_numbers'] as List).map(
          (e) => PoseMetricEntry.fromJson(e as Map<String, dynamic>),
        ),
      ),
      liveMetrics: List<PoseLiveMetric>.unmodifiable(
        (json['live_metrics'] as List).map(
          (e) => PoseLiveMetric.fromJson(e as Map<String, dynamic>),
        ),
      ),
      plumbLines: List<PosePlumbLine>.unmodifiable(
        ((guides['plumb_lines'] as List?) ?? const <Object?>[]).map(
          (e) => PosePlumbLine.fromJson(e as Map<String, dynamic>),
        ),
      ),
      repChecks: List<PoseRepCheck>.unmodifiable(
        (json['rep_checks'] as List).map(
          (e) => PoseRepCheck.fromJson(e as Map<String, dynamic>),
        ),
      ),
    );
  }
}

@immutable
class PoseActionItem {
  const PoseActionItem({
    required this.priority,
    required this.title,
    required this.detail,
  });

  final int priority;
  final String title;
  final String detail;

  Map<String, Object?> toJson() => <String, Object?>{
    'priority': priority,
    'title': title,
    'detail': detail,
  };

  factory PoseActionItem.fromJson(Map<String, dynamic> json) => PoseActionItem(
    priority: (json['priority'] as num).toInt(),
    title: json['title'] as String,
    detail: json['detail'] as String,
  );
}

/// Báo cáo phân tích kỹ thuật tổng hợp cuối hiệp (hiển thị tiếng Việt + tùy chọn RAG).
@immutable
class PoseSetReportResponse {
  const PoseSetReportResponse({
    required this.schemaVersion,
    required this.sessionId,
    required this.exerciseId,
    required this.title,
    required this.subtitle,
    required this.perRepGauges,
    required this.repsAnalyzed,
    required this.framesValid,
    required this.framesTotal,
    required this.averageScore,
    required this.detectedVariantLabel,
    required this.detectedVariantNote,
    required this.errorCount,
    required this.cautionCount,
    required this.avgSpeed,
    required this.speedUnit,
    required this.speedDropPct,
    required this.isCalibrated,
    required this.assessment,
    required this.variantExplanation,
    required this.measurementMethod,
    required this.actionItems,
    this.ragNarrative,
    this.ragSources = const <String>[],
  });

  final String schemaVersion;
  final String sessionId;
  final String exerciseId;
  final String title;
  final String subtitle;
  final List<PoseRepScore> perRepGauges;
  final int repsAnalyzed;
  final int framesValid;
  final int framesTotal;
  final int averageScore;
  final String detectedVariantLabel;
  final String detectedVariantNote;
  final int errorCount;
  final int cautionCount;
  final double avgSpeed;
  final String speedUnit;
  final double speedDropPct;
  final bool isCalibrated;
  final String assessment;
  final String variantExplanation;
  final String measurementMethod;
  final List<PoseActionItem> actionItems;
  final String? ragNarrative;
  final List<String> ragSources;

  PoseSetReportResponse copyWith({
    String? ragNarrative,
    List<String>? ragSources,
  }) {
    return PoseSetReportResponse(
      schemaVersion: schemaVersion,
      sessionId: sessionId,
      exerciseId: exerciseId,
      title: title,
      subtitle: subtitle,
      perRepGauges: perRepGauges,
      repsAnalyzed: repsAnalyzed,
      framesValid: framesValid,
      framesTotal: framesTotal,
      averageScore: averageScore,
      detectedVariantLabel: detectedVariantLabel,
      detectedVariantNote: detectedVariantNote,
      errorCount: errorCount,
      cautionCount: cautionCount,
      avgSpeed: avgSpeed,
      speedUnit: speedUnit,
      speedDropPct: speedDropPct,
      isCalibrated: isCalibrated,
      assessment: assessment,
      variantExplanation: variantExplanation,
      measurementMethod: measurementMethod,
      actionItems: actionItems,
      ragNarrative: ragNarrative ?? this.ragNarrative,
      ragSources: ragSources ?? this.ragSources,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'schema_version': schemaVersion,
    'session_id': sessionId,
    'exercise_id': exerciseId,
    'title': title,
    'subtitle': subtitle,
    'per_rep_gauges': perRepGauges.map((e) => e.toJson()).toList(growable: false),
    'kpis': <String, Object?>{
      'reps_analyzed': repsAnalyzed,
      'frames_valid': framesValid,
      'frames_total': framesTotal,
      'average_score': averageScore,
      'detected_variant_label': detectedVariantLabel,
      'detected_variant_note': detectedVariantNote,
      'error_count': errorCount,
      'caution_count': cautionCount,
      'avg_speed': avgSpeed,
      'speed_unit': speedUnit,
      'speed_drop_pct': speedDropPct,
      'is_calibrated': isCalibrated,
    },
    'sections': <String, Object?>{
      'assessment': assessment,
      'variant_explanation': variantExplanation,
      'measurement_method': measurementMethod,
    },
    'next_session_action_items': actionItems
        .map((e) => e.toJson())
        .toList(growable: false),
    'rag_narrative': ragNarrative,
    'rag_sources': ragSources,
  };

  factory PoseSetReportResponse.fromJson(Map<String, dynamic> json) {
    final kpis = json['kpis'] as Map<String, dynamic>;
    final sections = json['sections'] as Map<String, dynamic>;
    return PoseSetReportResponse(
      schemaVersion: json['schema_version'] as String? ?? '1.0.0',
      sessionId: json['session_id'] as String? ?? '',
      exerciseId: json['exercise_id'] as String? ?? '',
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      perRepGauges: List<PoseRepScore>.unmodifiable(
        (json['per_rep_gauges'] as List).map(
          (e) => PoseRepScore.fromJson(e as Map<String, dynamic>),
        ),
      ),
      repsAnalyzed: (kpis['reps_analyzed'] as num).toInt(),
      framesValid: (kpis['frames_valid'] as num).toInt(),
      framesTotal: (kpis['frames_total'] as num).toInt(),
      averageScore: (kpis['average_score'] as num).toInt(),
      detectedVariantLabel: kpis['detected_variant_label'] as String,
      detectedVariantNote: kpis['detected_variant_note'] as String,
      errorCount: (kpis['error_count'] as num).toInt(),
      cautionCount: (kpis['caution_count'] as num).toInt(),
      avgSpeed: (kpis['avg_speed'] as num).toDouble(),
      speedUnit: kpis['speed_unit'] as String? ?? 'bh/s',
      speedDropPct: (kpis['speed_drop_pct'] as num).toDouble(),
      isCalibrated: kpis['is_calibrated'] as bool? ?? false,
      assessment: sections['assessment'] as String,
      variantExplanation: sections['variant_explanation'] as String,
      measurementMethod: sections['measurement_method'] as String,
      actionItems: List<PoseActionItem>.unmodifiable(
        (json['next_session_action_items'] as List).map(
          (e) => PoseActionItem.fromJson(e as Map<String, dynamic>),
        ),
      ),
      ragNarrative: json['rag_narrative'] as String?,
      ragSources: List<String>.unmodifiable(
        ((json['rag_sources'] as List?) ?? const <Object?>[]).cast<String>(),
      ),
    );
  }
}
