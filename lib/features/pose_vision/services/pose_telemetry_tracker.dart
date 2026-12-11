import 'dart:collection';
import 'dart:math' as math;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../models/pose_metrics.dart';
import '../models/pose_telemetry_response.dart';

class _RepAccum {
  _RepAccum(this.repIndex);

  final int repIndex;
  double minElbowDeg = 180.0;
  double maxElbowDeg = 0.0;
  double minBodyLineDeg = 180.0;
  double maxHorizonTiltDeg = 0.0;
  double peakUpSpeed = 0.0;
  final List<double> upSpeeds = <double>[];
  double downDurationSec = 0.0;
  double upDurationSec = 0.0;
  double topHoldSec = 0.0;
  int badFormFrames = 0;
  int totalFrames = 0;
  String? dominantFlaw;
}

/// Theo dõi lịch sử khung hình và từng Rep từ [PoseMetrics] + [Pose] để phát sinh
/// [PoseTelemetryResponse] (realtime) và [PoseSetReportResponse] (tổng hợp cuối hiệp).
class PoseTelemetryTracker {
  PoseTelemetryTracker({
    this.sessionId = 'local_session',
    this.targetReps = 5,
    this.maxChartPoints = 90,
  });

  final String sessionId;
  final int targetReps;
  final int maxChartPoints;

  int _frameIndex = 0;
  int _framesValid = 0;
  DateTime? _sessionStart;
  DateTime? _prevTimestamp;
  double? _prevNormalizedY;

  final ListQueue<PoseChartPoint> _chartBuffer = ListQueue<PoseChartPoint>();
  final List<PoseRepScore> _completedRepScores = <PoseRepScore>[];
  final List<_RepAccum> _completedReps = <_RepAccum>[];
  _RepAccum _currentRep = _RepAccum(1);

  final Map<String, int> _flawFrameCounts = <String, int>{};
  int _lastKnownReps = 0;
  bool _hasEnteredHold = false;
  double _holdBestBodyLine = 0.0;
  double _holdMinBodyLine = 180.0;
  double _holdMaxTilt = 0.0;
  double _holdBestConfidence = 0.0;

  void reset() {
    _frameIndex = 0;
    _framesValid = 0;
    _sessionStart = null;
    _prevTimestamp = null;
    _prevNormalizedY = null;
    _chartBuffer.clear();
    _completedRepScores.clear();
    _completedReps.clear();
    _currentRep = _RepAccum(1);
    _flawFrameCounts.clear();
    _lastKnownReps = 0;
    _hasEnteredHold = false;
    _holdBestBodyLine = 0.0;
    _holdMinBodyLine = 180.0;
    _holdMaxTilt = 0.0;
    _holdBestConfidence = 0.0;
  }

  PoseTelemetryResponse update({
    required PoseExerciseType exercise,
    required PoseMetrics metrics,
    required Pose? pose,
    required bool preferLeftSide,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now();
    _sessionStart ??= now;
    final elapsedMs = math.max(0, now.difference(_sessionStart!).inMilliseconds);
    final dtSec = _prevTimestamp == null
        ? 0.0
        : (now.difference(_prevTimestamp!).inMilliseconds / 1000.0).clamp(
            0.0,
            0.5,
          );
    _prevTimestamp = now;
    _frameIndex += 1;

    final poseDetected = pose != null && pose.landmarks.isNotEmpty;
    if (poseDetected) {
      _framesValid += 1;
    }

    // Hoàn tất rep trước nếu PoseAnalyzer vừa tăng `reps`.
    if (!exercise.isHoldBased && metrics.reps > _lastKnownReps) {
      final score = _scoreRep(_currentRep);
      _completedReps.add(_currentRep);
      _completedRepScores.add(
        PoseRepScore(
          repIndex: _currentRep.repIndex,
          score: score,
          status: 'completed',
        ),
      );
      _lastKnownReps = metrics.reps;
      _currentRep = _RepAccum(_lastKnownReps + 1);
    }

    final (normY, plumbX) = _extractNormalizedKinematics(
      pose,
      preferLeftSide: preferLeftSide,
    );

    var signedVelocity = 0.0;
    if (normY != null && _prevNormalizedY != null && dtSec > 1e-4) {
      // Trong hệ ảnh Y hướng xuống, lên cao => deltaY âm => tốc độ hướng lên dương.
      signedVelocity = (_prevNormalizedY! - normY) / dtSec;
    }
    if (normY != null) {
      _prevNormalizedY = normY;
    }

    final speedMag = signedVelocity.abs().clamp(0.0, 6.0);
    final speedDirection = speedMag < 0.05
        ? 'static'
        : (signedVelocity > 0 ? 'rising' : 'lowering');

    if (poseDetected) {
      _recordRepFrame(
        exercise: exercise,
        metrics: metrics,
        dtSec: dtSec,
        signedVelocity: signedVelocity,
      );
    }

    final chartY = exercise.isHoldBased
        ? metrics.horizonTiltAngle
        : (normY ?? 0.0);
    if (_chartBuffer.length >= maxChartPoints) {
      _chartBuffer.removeFirst();
    }
    _chartBuffer.addLast(
      PoseChartPoint(
        timeSeconds: elapsedMs / 1000.0,
        value: double.parse(chartY.toStringAsFixed(3)),
        repIndex: exercise.isHoldBased ? 1 : _currentRep.repIndex,
        speed: double.parse(speedMag.toStringAsFixed(2)),
      ),
    );

    final activePhase = _resolvePhase(exercise, metrics);
    final phases = exercise.isHoldBased
        ? const <String>['setup', 'hold', 'release']
        : const <String>['up', 'down', 'lockout'];

    final liveScore = exercise.isHoldBased
        ? _scoreHold(metrics)
        : _scoreRep(_currentRep);

    final repScores = _buildRepScoreStrip(
      exercise: exercise,
      liveScore: liveScore,
      metrics: metrics,
    );

    final overallScore = _completedRepScores.isEmpty
        ? liveScore
        : (_completedRepScores
                      .map((r) => r.score ?? liveScore)
                      .reduce((a, b) => a + b) /
                  _completedRepScores.length)
              .round();

    final liveMetrics = _buildLiveMetrics(
      exercise: exercise,
      metrics: metrics,
      preferLeftSide: preferLeftSide,
      pose: pose,
    );

    final repChecks = _buildRepChecks(exercise: exercise, metrics: metrics);
    final repNumbers = _buildRepNumbers(exercise: exercise, metrics: metrics);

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
      frameIndex: _frameIndex,
      timestampMs: elapsedMs,
      fps: metrics.fps,
      poseDetected: poseDetected,
      poseConfidence: metrics.formConfidence,
      isCalibrated: false,
      overallScore: overallScore.clamp(0, 100),
      currentRepIndex: exercise.isHoldBased ? 1 : _currentRep.repIndex,
      targetReps: exercise.isHoldBased ? 1 : math.max(targetReps, _currentRep.repIndex),
      activePhase: activePhase,
      phases: phases,
      statusBannerText: metrics.formStatus,
      statusSeverity: !poseDetected
          ? PoseMetricSeverity.neutral
          : (metrics.isGoodForm
                ? PoseMetricSeverity.good
                : PoseMetricSeverity.warning),
      repScores: repScores,
      primarySpeedValue: double.parse(speedMag.toStringAsFixed(2)),
      primarySpeedUnit: 'bh/s',
      speedDirection: speedDirection,
      speedLabel: exercise.isHoldBased
          ? 'độ rung thân (chưa hiệu chuẩn m)'
          : 'tốc độ đẩy chuẩn hóa',
      chartTitle: exercise.isHoldBased
          ? 'Góc nghiêng trục Vai-Hông (°)'
          : 'Độ cao vai chuẩn hóa (body height)',
      chartYUnit: exercise.isHoldBased ? '°' : 'bh',
      chartSeries: List<PoseChartPoint>.unmodifiable(_chartBuffer),
      repNumbers: repNumbers,
      liveMetrics: liveMetrics,
      plumbLines: plumbX == null
          ? const <PosePlumbLine>[]
          : <PosePlumbLine>[
              PosePlumbLine(label: 'trục chân/thân', xNorm: plumbX),
            ],
      repChecks: repChecks,
    );
  }

  /// Tổng hợp báo cáo phân tích kỹ thuật cuối hiệp bằng tiếng Việt (deterministic).
  PoseSetReportResponse buildSetReport({
    required PoseExerciseType exercise,
    required PoseMetrics finalMetrics,
  }) {
    final framesTotal = math.max(1, _frameIndex);
    final validRatioPct = ((_framesValid * 100.0) / framesTotal)
        .round()
        .clamp(0, 100);

    if (exercise.isHoldBased) {
      return _buildFrontLeverReport(finalMetrics, framesTotal, validRatioPct);
    }
    return _buildPushupReport(finalMetrics, framesTotal, validRatioPct);
  }

  PoseSetReportResponse _buildPushupReport(
    PoseMetrics finalMetrics,
    int framesTotal,
    int validRatioPct,
  ) {
    final reps = List<_RepAccum>.of(_completedReps);
    if (reps.isEmpty && _currentRep.totalFrames > 0) {
      reps.add(_currentRep);
    }
    final gauges = reps
        .map(
          (r) => PoseRepScore(
            repIndex: r.repIndex,
            score: _scoreRep(r),
            status: 'completed',
          ),
        )
        .toList(growable: false);

    final avgScore = gauges.isEmpty
        ? 0
        : (gauges.map((g) => g.score ?? 0).reduce((a, b) => a + b) /
                  gauges.length)
              .round();

    final avgUpSpeeds = <double>[];
    for (final r in reps) {
      if (r.upSpeeds.isNotEmpty) {
        avgUpSpeeds.add(
          r.upSpeeds.reduce((a, b) => a + b) / r.upSpeeds.length,
        );
      }
    }
    final overallAvgSpeed = avgUpSpeeds.isEmpty
        ? 0.0
        : avgUpSpeeds.reduce((a, b) => a + b) / avgUpSpeeds.length;

    var speedDropPct = 0.0;
    if (reps.length >= 2 && reps.first.peakUpSpeed > 1e-4) {
      speedDropPct =
          ((reps.first.peakUpSpeed - reps.last.peakUpSpeed) /
                  reps.first.peakUpSpeed) *
              100.0;
    }

    final shallowReps = reps.where((r) => r.minElbowDeg > 90.0).length;
    final incompleteLockouts = reps
        .where((r) => r.maxElbowDeg > 0 && r.maxElbowDeg < 160.0)
        .length;
    final hipSagReps = reps.where((r) => r.minBodyLineDeg < 155.0).length;

    final errorCount = hipSagReps > 0 ? 1 : 0;
    final cautionCount = (shallowReps > 0 ? 1 : 0) +
        (incompleteLockouts > 0 ? 1 : 0);

    final assessment = reps.isEmpty
        ? 'Chưa ghi nhận đủ số rep hoàn chỉnh trong hiệp.'
        : 'Ghi nhận ${reps.length} lần chống đẩy với điểm trung bình $avgScore/100. '
              '${hipSagReps == 0 ? 'Trục lưng-hông giữ thẳng ổn định xuyên suốt hiệp.' : 'Có $hipSagReps lần hông bị võng hoặc nhô (< 155°).'} '
              '${shallowReps > 0 ? 'Có $shallowReps lần độ sâu khuỷu tay chưa xuống dưới 90°.' : 'Độ sâu hạ ngực đạt ngưỡng tốt.'}';

    final actionItems = <PoseActionItem>[
      PoseActionItem(
        priority: 1,
        title: hipSagReps > 0
            ? 'Siết cơ bụng và mông giữ trục thẳng'
            : 'Duy trì nhịp hạ người có kiểm soát',
        detail: hipSagReps > 0
            ? 'Góc Vai-Hông-Cổ chân từng giảm dưới 155° ở $hipSagReps rep; giữ thân thành một khối thẳng.'
            : 'Kiểm soát pha hạ trong 1,5-2 giây để tăng ổn định vai và khuỷu tay.',
      ),
      PoseActionItem(
        priority: 2,
        title: shallowReps > 0
            ? 'Hạ sâu hơn đến góc khuỷu ≤ 85°'
            : 'Khóa thẳng khuỷu tay ở điểm cao nhất',
        detail: shallowReps > 0
            ? 'Một số rep chưa đạt biên độ xuống hết cỡ; hạ ngực gần sàn hơn ở hiệp tới.'
            : incompleteLockouts > 0
            ? 'Đẩy dứt khoát tới góc khuỷu > 160° ở cuối mỗi rep.'
            : 'Giữ biên độ đầy đủ đồng đều giữa các rep cuối hiệp.',
      ),
      PoseActionItem(
        priority: 3,
        title: 'Giữ góc quay ngang toàn thân ổn định',
        detail:
            'Đặt camera thấy rõ từ vai đến cổ chân để bộ đếm và đánh giá lưng-hông chính xác nhất.',
      ),
    ];

    return PoseSetReportResponse(
      schemaVersion: '1.0.0',
      sessionId: sessionId,
      exerciseId: PoseExerciseType.pushup.id,
      title: 'Phân tích kỹ thuật Hít đất (Push-up)',
      subtitle:
          'Góc camera bên/chéo, ${reps.length} lần nâng được ghi nhận trong hiệp.',
      perRepGauges: gauges,
      repsAnalyzed: reps.length,
      framesValid: _framesValid,
      framesTotal: framesTotal,
      averageScore: avgScore,
      detectedVariantLabel: 'Chống đẩy chuẩn',
      detectedVariantNote:
          'nhận diện theo chu kỳ góc khuỷu tay (< 85° → > 155°)',
      errorCount: errorCount,
      cautionCount: cautionCount,
      avgSpeed: double.parse(overallAvgSpeed.toStringAsFixed(2)),
      speedUnit: 'bh/s',
      speedDropPct: double.parse(speedDropPct.toStringAsFixed(1)),
      isCalibrated: false,
      assessment: assessment,
      variantExplanation:
          'Chu kỳ mỗi rep được xác định khi khuỷu tay hạ xuống dưới 85° tối thiểu 2 frame liên tiếp và đẩy lên quá 155°, kết hợp kiểm tra đường thẳng Vai–Hông–Cổ chân (≥ 150°).',
      measurementMethod:
          'Google ML Kit Pose Detection nhận diện cơ thể trong $_framesValid/$framesTotal khung hình ($validRatioPct%). '
          'Tốc độ đo theo chiều cao cơ thể chuẩn hóa (bh/s) do camera đơn sắc chưa hiệu chuẩn mét.',
      actionItems: actionItems,
    );
  }

  PoseSetReportResponse _buildFrontLeverReport(
    PoseMetrics finalMetrics,
    int framesTotal,
    int validRatioPct,
  ) {
    final holdSec = finalMetrics.holdDuration.inMilliseconds / 1000.0;
    final score = _scoreHold(finalMetrics);
    final topFlaw = _topFlawLabel();
    final hasFlaw = topFlaw != null && topFlaw != 'Chuẩn form';

    return PoseSetReportResponse(
      schemaVersion: '1.0.0',
      sessionId: sessionId,
      exerciseId: PoseExerciseType.frontLever.id,
      title: 'Phân tích kỹ thuật Front Lever',
      subtitle:
          'Giữ tĩnh góc bên, tổng thời gian giữ chuẩn ${finalMetrics.formattedHoldTime} (${holdSec.toStringAsFixed(1)}s).',
      perRepGauges: <PoseRepScore>[
        PoseRepScore(repIndex: 1, score: score, status: 'completed'),
      ],
      repsAnalyzed: 1,
      framesValid: _framesValid,
      framesTotal: framesTotal,
      averageScore: score,
      detectedVariantLabel: 'Front Lever',
      detectedVariantNote: 'phân loại 5 nhãn bởi model TFLite (12 đặc trưng)',
      errorCount: hasFlaw ? 1 : 0,
      cautionCount: _holdMaxTilt > 12.0 ? 1 : 0,
      avgSpeed: 0.0,
      speedUnit: 'bh/s',
      speedDropPct: 0.0,
      isCalibrated: false,
      assessment:
          'Thời gian giữ chuẩn form đạt ${holdSec.toStringAsFixed(1)} giây (điểm hiệp $score/100). '
          '${hasFlaw ? 'Lỗi xuất hiện nhiều nhất trong hiệp: "$topFlaw".' : 'Tư thế Vai–Hông–Chân duy trì đường thẳng tốt.'}',
      variantExplanation:
          'Mỗi khung hình trích vector 12 đặc trưng (8 góc khớp chuẩn hóa + 4 độ dốc theo phương ngang) đưa qua model front_lever_form.tflite và làm mượt 5 frame liên tiếp.',
      measurementMethod:
          'Google ML Kit Pose Detection nhận diện cơ thể trong $_framesValid/$framesTotal khung hình ($validRatioPct%), '
          'độ tin cậy phân loại tốt nhất ${(_holdBestConfidence * 100).round()}%, '
          'góc thân tối ưu đạt ${_holdBestBodyLine.round()}°.',
      actionItems: <PoseActionItem>[
        PoseActionItem(
          priority: 1,
          title: hasFlaw
              ? 'Khắc phục lỗi chính: $topFlaw'
              : 'Kéo dài thời gian giữ thêm 2–3 giây',
          detail: hasFlaw
              ? 'Tập trung chỉnh sửa lỗi "$topFlaw" bằng biến thể hỗ trợ (tuck/advanced tuck) trước khi lên full.'
              : 'Giữ nhịp thở ổn định và ép vai xuống (scapular depression) trong suốt pha hold.',
        ),
        PoseActionItem(
          priority: 2,
          title: 'Khóa thẳng khuỷu tay > 155°',
          detail:
              'Tránh gập khuỷu tay khi kéo xà; lực kéo chủ yếu từ lưng xô (lats) và core.',
        ),
        PoseActionItem(
          priority: 3,
          title: 'Giữ trục Vai-Hông gần phương ngang (≤ 15°)',
          detail: _holdMinBodyLine < 155.0
              ? 'Độ thẳng thân từng giảm xuống ${_holdMinBodyLine.round()}° — siết chặt mông và core.'
              : 'Duy trì đường thẳng Vai–Hông–Cổ chân ổn định như hiệp vừa rồi.',
        ),
      ],
    );
  }

  void _recordRepFrame({
    required PoseExerciseType exercise,
    required PoseMetrics metrics,
    required double dtSec,
    required double signedVelocity,
  }) {
    if (exercise.isHoldBased) {
      if (metrics.stage == 'HOLD') {
        _hasEnteredHold = true;
      }
      if (metrics.bodyLineAngle > _holdBestBodyLine) {
        _holdBestBodyLine = metrics.bodyLineAngle;
      }
      if (metrics.bodyLineAngle > 1.0 && metrics.bodyLineAngle < _holdMinBodyLine) {
        _holdMinBodyLine = metrics.bodyLineAngle;
      }
      if (metrics.horizonTiltAngle > _holdMaxTilt) {
        _holdMaxTilt = metrics.horizonTiltAngle;
      }
      if (metrics.formConfidence > _holdBestConfidence) {
        _holdBestConfidence = metrics.formConfidence;
      }
      if (!metrics.isGoodForm && metrics.formStatus.isNotEmpty) {
        _flawFrameCounts[metrics.formStatus] =
            (_flawFrameCounts[metrics.formStatus] ?? 0) + 1;
      }
      return;
    }

    _currentRep.totalFrames += 1;
    if (metrics.elbowAngle > 1.0 &&
        metrics.elbowAngle < _currentRep.minElbowDeg) {
      _currentRep.minElbowDeg = metrics.elbowAngle;
    }
    if (metrics.elbowAngle > _currentRep.maxElbowDeg) {
      _currentRep.maxElbowDeg = metrics.elbowAngle;
    }
    if (metrics.bodyLineAngle > 1.0 &&
        metrics.bodyLineAngle < _currentRep.minBodyLineDeg) {
      _currentRep.minBodyLineDeg = metrics.bodyLineAngle;
    }
    if (metrics.horizonTiltAngle > _currentRep.maxHorizonTiltDeg) {
      _currentRep.maxHorizonTiltDeg = metrics.horizonTiltAngle;
    }

    if (metrics.stage == 'DOWN') {
      _currentRep.downDurationSec += dtSec;
    } else if (metrics.stage == 'UP') {
      if (signedVelocity > 0.05) {
        _currentRep.upDurationSec += dtSec;
        _currentRep.upSpeeds.add(signedVelocity);
        if (signedVelocity > _currentRep.peakUpSpeed) {
          _currentRep.peakUpSpeed = signedVelocity;
        }
      } else {
        _currentRep.topHoldSec += dtSec;
      }
    }

    if (!metrics.isGoodForm) {
      _currentRep.badFormFrames += 1;
      _currentRep.dominantFlaw ??= metrics.formStatus;
    }
  }

  String _resolvePhase(PoseExerciseType exercise, PoseMetrics metrics) {
    if (exercise.isHoldBased) {
      if (metrics.stage == 'HOLD') return 'hold';
      return _hasEnteredHold && metrics.holdDuration.inMilliseconds > 0
          ? 'release'
          : 'setup';
    }
    if (metrics.stage == 'DOWN') return 'down';
    if (metrics.stage == 'UP' && metrics.elbowAngle >= 165.0) return 'lockout';
    return 'up';
  }

  int _scoreRep(_RepAccum rep) {
    var score = 100;
    if (rep.totalFrames == 0) return 0;
    if (rep.minElbowDeg > 95.0) score -= 12;
    if (rep.maxElbowDeg > 0 && rep.maxElbowDeg < 160.0) score -= 8;
    if (rep.minBodyLineDeg < 150.0) score -= 18;
    if (rep.badFormFrames > 0) {
      final badRatio = rep.badFormFrames / rep.totalFrames;
      score -= (badRatio * 20).round();
    }
    return score.clamp(40, 100);
  }

  int _scoreHold(PoseMetrics metrics) {
    if (metrics.holdDuration.inMilliseconds == 0 && !metrics.isGoodForm) {
      return 50;
    }
    var score = 80 + (metrics.formConfidence * 20).round();
    if (metrics.horizonTiltAngle > 15.0) score -= 12;
    if (metrics.bodyLineAngle > 1.0 && metrics.bodyLineAngle < 155.0) {
      score -= 10;
    }
    return score.clamp(40, 100);
  }

  List<PoseRepScore> _buildRepScoreStrip({
    required PoseExerciseType exercise,
    required int liveScore,
    required PoseMetrics metrics,
  }) {
    if (exercise.isHoldBased) {
      return <PoseRepScore>[
        PoseRepScore(
          repIndex: 1,
          score: metrics.holdDuration.inMilliseconds > 0 ? liveScore : null,
          status: metrics.stage == 'HOLD' ? 'in_progress' : 'completed',
        ),
      ];
    }

    final totalSlots = math.max(targetReps, _currentRep.repIndex);
    final result = <PoseRepScore>[];
    for (var i = 1; i <= totalSlots; i++) {
      if (i <= _completedRepScores.length) {
        result.add(_completedRepScores[i - 1]);
      } else if (i == _currentRep.repIndex) {
        result.add(
          PoseRepScore(
            repIndex: i,
            score: _currentRep.totalFrames > 0 ? liveScore : null,
            status: 'in_progress',
          ),
        );
      } else {
        result.add(PoseRepScore(repIndex: i, score: null, status: 'pending'));
      }
    }
    return result;
  }

  List<PoseMetricEntry> _buildRepNumbers({
    required PoseExerciseType exercise,
    required PoseMetrics metrics,
  }) {
    if (exercise.isHoldBased) {
      return <PoseMetricEntry>[
        PoseMetricEntry(
          key: 'hold_time',
          label: 'Thời gian giữ chuẩn',
          value: metrics.holdDuration.inMilliseconds / 1000.0,
          unit: 's',
          formatted: metrics.formattedHoldTime,
        ),
        PoseMetricEntry(
          key: 'best_body_line',
          label: 'Độ thẳng tối ưu',
          value: _holdBestBodyLine,
          unit: '°',
          formatted: '${_holdBestBodyLine.round()}°',
        ),
        PoseMetricEntry(
          key: 'max_horizon_tilt',
          label: 'Lệch ngang lớn nhất',
          value: _holdMaxTilt,
          unit: '°',
          formatted: '${_holdMaxTilt.round()}°',
        ),
        PoseMetricEntry(
          key: 'form_confidence',
          label: 'Độ tin cậy AI',
          value: metrics.formConfidence * 100.0,
          unit: '%',
          formatted: '${(metrics.formConfidence * 100).round()}%',
        ),
      ];
    }

    final avgUp = _currentRep.upSpeeds.isEmpty
        ? null
        : _currentRep.upSpeeds.reduce((a, b) => a + b) /
              _currentRep.upSpeeds.length;
    final peak = _currentRep.peakUpSpeed > 0 ? _currentRep.peakUpSpeed : null;
    double? vsRep1;
    if (_completedReps.isNotEmpty &&
        _completedReps.first.peakUpSpeed > 1e-4 &&
        peak != null) {
      vsRep1 =
          ((peak - _completedReps.first.peakUpSpeed) /
              _completedReps.first.peakUpSpeed) *
          100.0;
    }

    return <PoseMetricEntry>[
      PoseMetricEntry(
        key: 'min_elbow_depth',
        label: 'Độ sâu khuỷu tay',
        value: _currentRep.minElbowDeg < 180.0 ? _currentRep.minElbowDeg : null,
        unit: '°',
        formatted: _currentRep.minElbowDeg < 180.0
            ? '${_currentRep.minElbowDeg.round()}°'
            : '...',
      ),
      PoseMetricEntry(
        key: 'lowering_time',
        label: 'Thời gian hạ',
        value: _currentRep.downDurationSec > 0
            ? _currentRep.downDurationSec
            : null,
        unit: 's',
        formatted: _currentRep.downDurationSec > 0
            ? '${_currentRep.downDurationSec.toStringAsFixed(1)}s'
            : '...',
      ),
      PoseMetricEntry(
        key: 'peak_speed',
        label: 'Tốc độ đỉnh',
        value: peak,
        unit: 'bh/s',
        formatted: peak != null ? '${peak.toStringAsFixed(2)} bh/s' : '...',
      ),
      PoseMetricEntry(
        key: 'avg_speed_up',
        label: 'Tốc độ đẩy TB',
        value: avgUp,
        unit: 'bh/s',
        formatted: avgUp != null ? '${avgUp.toStringAsFixed(2)} bh/s' : '...',
      ),
      PoseMetricEntry(
        key: 'peak_speed_vs_rep1',
        label: 'So với rep 1',
        value: vsRep1,
        unit: '%',
        formatted: vsRep1 != null
            ? '${vsRep1 >= 0 ? '+' : ''}${vsRep1.round()}%'
            : '...',
      ),
    ];
  }

  List<PoseLiveMetric> _buildLiveMetrics({
    required PoseExerciseType exercise,
    required PoseMetrics metrics,
    required bool preferLeftSide,
    required Pose? pose,
  }) {
    final elbowLm = preferLeftSide
        ? PoseLandmarkType.leftElbow
        : PoseLandmarkType.rightElbow;
    final hipLm = preferLeftSide
        ? PoseLandmarkType.leftHip
        : PoseLandmarkType.rightHip;
    final shoulderLm = preferLeftSide
        ? PoseLandmarkType.leftShoulder
        : PoseLandmarkType.rightShoulder;
    final kneeLm = preferLeftSide
        ? PoseLandmarkType.leftKnee
        : PoseLandmarkType.rightKnee;

    final kneeDeg = metrics.features12.length >= 8
        ? (preferLeftSide ? metrics.features12[6] : metrics.features12[7]) *
              180.0
        : 0.0;

    return <PoseLiveMetric>[
      PoseLiveMetric(
        pinNumber: 1,
        key: 'elbow_angle',
        label: 'Khuỷu tay',
        value: metrics.elbowAngle,
        unit: '°',
        formatted: '${metrics.elbowAngle.round()}°',
        anchorLandmark: pose == null ? null : elbowLm.name,
        severity: exercise.isHoldBased
            ? (metrics.elbowAngle >= 155.0
                  ? PoseMetricSeverity.good
                  : PoseMetricSeverity.warning)
            : PoseMetricSeverity.neutral,
      ),
      PoseLiveMetric(
        pinNumber: 2,
        key: 'body_line_angle',
        label: 'Lưng – Hông',
        value: metrics.bodyLineAngle,
        unit: '°',
        formatted: '${metrics.bodyLineAngle.round()}°',
        anchorLandmark: pose == null ? null : hipLm.name,
        severity: metrics.bodyLineAngle >= 150.0
            ? PoseMetricSeverity.good
            : PoseMetricSeverity.error,
      ),
      PoseLiveMetric(
        pinNumber: 3,
        key: 'horizon_tilt',
        label: 'Độ nghiêng thân',
        value: metrics.horizonTiltAngle,
        unit: '°',
        formatted: '${metrics.horizonTiltAngle.round()}°',
        anchorLandmark: pose == null ? null : shoulderLm.name,
        severity: exercise.isHoldBased
            ? (metrics.horizonTiltAngle <= 15.0
                  ? PoseMetricSeverity.good
                  : PoseMetricSeverity.warning)
            : PoseMetricSeverity.neutral,
      ),
      PoseLiveMetric(
        pinNumber: 4,
        key: 'knee_angle',
        label: 'Khớp gối',
        value: kneeDeg,
        unit: '°',
        formatted: '${kneeDeg.round()}°',
        anchorLandmark: pose == null ? null : kneeLm.name,
        severity: kneeDeg >= 155.0
            ? PoseMetricSeverity.good
            : PoseMetricSeverity.neutral,
      ),
    ];
  }

  List<PoseRepCheck> _buildRepChecks({
    required PoseExerciseType exercise,
    required PoseMetrics metrics,
  }) {
    if (exercise.isHoldBased) {
      return <PoseRepCheck>[
        PoseRepCheck(
          key: 'elbow_lockout',
          label: 'Khuỷu tay thẳng (> 155°)',
          status: metrics.elbowAngle <= 1.0
              ? PoseRepCheckStatus.waiting
              : (metrics.elbowAngle > 155.0
                    ? PoseRepCheckStatus.passed
                    : PoseRepCheckStatus.failed),
          category: PoseRepCheckCategory.error,
        ),
        PoseRepCheck(
          key: 'body_line_straight',
          label: 'Thân Vai-Hông-Chân thẳng',
          status: metrics.bodyLineAngle <= 1.0
              ? PoseRepCheckStatus.waiting
              : (metrics.bodyLineAngle > 155.0
                    ? PoseRepCheckStatus.passed
                    : PoseRepCheckStatus.failed),
          category: PoseRepCheckCategory.error,
        ),
        PoseRepCheck(
          key: 'horizon_parallel',
          label: 'Trục Vai-Hông song song sàn (≤ 15°)',
          status: metrics.horizonTiltAngle <= 15.0
              ? PoseRepCheckStatus.passed
              : PoseRepCheckStatus.warning,
          category: PoseRepCheckCategory.caution,
        ),
        PoseRepCheck(
          key: 'tflite_classifier',
          label: 'AI Form: ${metrics.formStatus}',
          status: metrics.isGoodForm
              ? PoseRepCheckStatus.passed
              : PoseRepCheckStatus.warning,
          category: PoseRepCheckCategory.caution,
        ),
      ];
    }

    return <PoseRepCheck>[
      PoseRepCheck(
        key: 'dip_depth_elbow',
        label: 'Hạ đủ sâu (khuỷu < 85°)',
        status: _currentRep.minElbowDeg < 85.0
            ? PoseRepCheckStatus.passed
            : (_currentRep.totalFrames == 0
                  ? PoseRepCheckStatus.waiting
                  : PoseRepCheckStatus.warning),
        category: PoseRepCheckCategory.caution,
      ),
      PoseRepCheck(
        key: 'torso_core_stability',
        label: 'Lưng – Hông không võng (≥ 150°)',
        status: metrics.bodyLineAngle <= 1.0
            ? PoseRepCheckStatus.waiting
            : (metrics.bodyLineAngle >= 150.0
                  ? PoseRepCheckStatus.passed
                  : PoseRepCheckStatus.failed),
        category: PoseRepCheckCategory.error,
      ),
      PoseRepCheck(
        key: 'elbow_lockout_top',
        label: 'Duỗi thẳng lockout (> 155°)',
        status: _currentRep.maxElbowDeg > 155.0
            ? PoseRepCheckStatus.passed
            : PoseRepCheckStatus.waiting,
        category: PoseRepCheckCategory.caution,
      ),
    ];
  }

  (double?, double?) _extractNormalizedKinematics(
    Pose? pose, {
    required bool preferLeftSide,
  }) {
    if (pose == null || pose.landmarks.isEmpty) return (null, null);
    final sh = pose.landmarks[preferLeftSide
        ? PoseLandmarkType.leftShoulder
        : PoseLandmarkType.rightShoulder];
    final ankle = pose.landmarks[preferLeftSide
        ? PoseLandmarkType.leftAnkle
        : PoseLandmarkType.rightAnkle];
    final hip = pose.landmarks[preferLeftSide
        ? PoseLandmarkType.leftHip
        : PoseLandmarkType.rightHip];

    final ref = sh ?? hip;
    if (ref == null) return (null, null);

    // Chiều dài chuẩn hóa tạm theo khoảng cách Vai-Cổ chân hoặc Vai-Hông.
    double dist(PoseLandmark a, PoseLandmark b) {
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      return math.sqrt(dx * dx + dy * dy);
    }

    double? bodySpan;
    if (sh != null && ankle != null) {
      bodySpan = dist(sh, ankle);
    } else if (sh != null && hip != null) {
      bodySpan = dist(sh, hip) * 2.0;
    }

    final normY = (bodySpan != null && bodySpan > 10.0)
        ? (-ref.y / bodySpan)
        : null;

    // Trục gióng tâm bàn chân (x chuẩn hóa [0..1] chưa khả dụng nếu không có imageWidth;
    // để null khi chưa biết kích thước ảnh).
    return (normY, null);
  }

  String? _topFlawLabel() {
    if (_flawFrameCounts.isEmpty) return null;
    final sorted = _flawFrameCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }
}
