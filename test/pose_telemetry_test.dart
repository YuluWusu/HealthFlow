import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:healthcare/features/pose_vision/models/pose_metrics.dart';
import 'package:healthcare/features/pose_vision/models/pose_telemetry_response.dart';
import 'package:healthcare/features/pose_vision/services/pose_analyzer.dart';
import 'package:healthcare/features/pose_vision/services/pose_rag_explanation_service.dart';
import 'package:healthcare/features/pose_vision/services/pose_telemetry_tracker.dart';
import 'package:healthcare/features/pose_vision/widgets/pose_set_report_sheet.dart';
import 'package:healthcare/features/pose_vision/widgets/pose_telemetry_panel.dart';

Pose _syntheticPose({
  required double elbowDeg,
  double bodyLineDeg = 175.0,
  double horizonTiltDeg = 5.0,
  double shoulderY = 200.0,
}) {
  final shoulder = Offset(200, shoulderY);
  const segLen = 100.0;
  final tiltRad = horizonTiltDeg * math.pi / 180.0;
  final hip = Offset(
    shoulder.dx + segLen * math.cos(tiltRad),
    shoulder.dy + segLen * math.sin(tiltRad),
  );
  final hipToShoulder = math.atan2(shoulder.dy - hip.dy, shoulder.dx - hip.dx);
  final legAngle = hipToShoulder + bodyLineDeg * math.pi / 180.0;
  final knee = Offset(
    hip.dx + segLen * math.cos(legAngle),
    hip.dy + segLen * math.sin(legAngle),
  );
  final ankle = Offset(
    hip.dx + 2.0 * segLen * math.cos(legAngle),
    hip.dy + 2.0 * segLen * math.sin(legAngle),
  );

  final elbow = Offset(200, shoulderY + 100.0);
  final e2s = math.atan2(shoulder.dy - elbow.dy, shoulder.dx - elbow.dx);
  final wAngle = e2s + elbowDeg * math.pi / 180.0;
  final wrist = Offset(
    elbow.dx + segLen * math.cos(wAngle),
    elbow.dy + segLen * math.sin(wAngle),
  );

  PoseLandmark lm(PoseLandmarkType t, Offset p) =>
      PoseLandmark(type: t, x: p.dx, y: p.dy, z: 0.0, likelihood: 0.95);

  return Pose(
    landmarks: <PoseLandmarkType, PoseLandmark>{
      PoseLandmarkType.leftShoulder: lm(PoseLandmarkType.leftShoulder, shoulder),
      PoseLandmarkType.leftElbow: lm(PoseLandmarkType.leftElbow, elbow),
      PoseLandmarkType.leftWrist: lm(PoseLandmarkType.leftWrist, wrist),
      PoseLandmarkType.leftHip: lm(PoseLandmarkType.leftHip, hip),
      PoseLandmarkType.leftKnee: lm(PoseLandmarkType.leftKnee, knee),
      PoseLandmarkType.leftAnkle: lm(PoseLandmarkType.leftAnkle, ankle),
      PoseLandmarkType.rightShoulder: lm(PoseLandmarkType.rightShoulder, shoulder),
      PoseLandmarkType.rightElbow: lm(PoseLandmarkType.rightElbow, elbow),
      PoseLandmarkType.rightWrist: lm(PoseLandmarkType.rightWrist, wrist),
      PoseLandmarkType.rightHip: lm(PoseLandmarkType.rightHip, hip),
      PoseLandmarkType.rightKnee: lm(PoseLandmarkType.rightKnee, knee),
      PoseLandmarkType.rightAnkle: lm(PoseLandmarkType.rightAnkle, ankle),
    },
  );
}

void main() {
  group('PoseTelemetryResponse & PoseSetReportResponse DTOs', () {
    test('JSON round-trip giữ nguyên giá trị và cờ isCalibrated = false', () {
      final initial = PoseTelemetryResponse.initial(
        PoseExerciseType.pushup,
        sessionId: 's_test',
      );
      final parsed = PoseTelemetryResponse.fromJson(initial.toJson());
      expect(parsed.sessionId, 's_test');
      expect(parsed.exerciseId, PoseExerciseType.pushup.id);
      expect(parsed.isCalibrated, isFalse);
      expect(parsed.primarySpeedUnit, 'bh/s');
      expect(parsed.phases, <String>['up', 'down', 'lockout']);

      const report = PoseSetReportResponse(
        schemaVersion: '1.0.0',
        sessionId: 's_test',
        exerciseId: 'ai_pose_pushup',
        title: 'Phân tích Push-up',
        subtitle: '2 reps',
        perRepGauges: <PoseRepScore>[
          PoseRepScore(repIndex: 1, score: 92, status: 'completed'),
        ],
        repsAnalyzed: 1,
        framesValid: 30,
        framesTotal: 30,
        averageScore: 92,
        detectedVariantLabel: 'Chống đẩy chuẩn',
        detectedVariantNote: 'note',
        errorCount: 0,
        cautionCount: 1,
        avgSpeed: 0.45,
        speedUnit: 'bh/s',
        speedDropPct: 0.0,
        isCalibrated: false,
        assessment: 'Ổn định',
        variantExplanation: 'Chu kỳ khuỷu',
        measurementMethod: '30/30 khung hình',
        actionItems: <PoseActionItem>[
          PoseActionItem(priority: 1, title: 'Giữ nhịp', detail: 'Hạ chậm 2s'),
        ],
      );
      final parsedReport = PoseSetReportResponse.fromJson(report.toJson());
      expect(parsedReport.averageScore, 92);
      expect(parsedReport.isCalibrated, isFalse);
      expect(parsedReport.perRepGauges.single.score, 92);
      expect(parsedReport.actionItems.single.priority, 1);
    });
  });

  group('PoseTelemetryTracker', () {
    test('Theo dõi chu kỳ Push-up, giới hạn chart buffer & sinh báo cáo cuối hiệp', () {
      final analyzer = PoseAnalyzer(emaAlpha: 1.0);
      final tracker = PoseTelemetryTracker(targetReps: 2, maxChartPoints: 4);
      var clock = DateTime(2026, 12, 11, 8, 50, 0);

      PoseTelemetryResponse step(double elbowDeg, {double shoulderY = 200.0}) {
        clock = clock.add(const Duration(milliseconds: 50));
        final pose = _syntheticPose(elbowDeg: elbowDeg, shoulderY: shoulderY);
        final metrics = analyzer.analyze(
          pose: pose,
          exerciseType: PoseExerciseType.pushup,
          timestamp: clock,
          fps: 20.0,
        );
        return tracker.update(
          exercise: PoseExerciseType.pushup,
          metrics: metrics,
          pose: pose,
          preferLeftSide: analyzer.preferLeftSide,
          timestamp: clock,
        );
      }

      final t1 = step(170.0, shoulderY: 180.0);
      expect(t1.activePhase, 'lockout');
      expect(t1.liveMetrics.length, 4);
      expect(t1.liveMetrics.first.pinNumber, 1);

      step(80.0, shoulderY: 220.0);
      final tDown = step(75.0, shoulderY: 230.0);
      expect(tDown.activePhase, 'down');

      final tUp = step(168.0, shoulderY: 175.0);
      expect(tUp.repScores.first.score, isNotNull);
      expect(tUp.repScores.first.status, 'completed');
      expect(tUp.chartSeries.length, 4);

      // Thêm frame nữa để kiểm tra ring buffer giữ tối đa maxChartPoints = 4.
      final tExtra = step(168.0, shoulderY: 175.0);
      expect(tExtra.chartSeries.length, 4);

      final report = tracker.buildSetReport(
        exercise: PoseExerciseType.pushup,
        finalMetrics: analyzer.analyze(
          pose: _syntheticPose(elbowDeg: 168.0),
          exerciseType: PoseExerciseType.pushup,
          timestamp: clock.add(const Duration(milliseconds: 50)),
        ),
      );
      expect(report.repsAnalyzed, 1);
      expect(report.framesValid, report.framesTotal);
      expect(report.actionItems.length, 3);
      expect(report.isCalibrated, isFalse);
    });

    test('Theo dõi Front Lever hold và sinh báo cáo cuối hiệp', () {
      final analyzer = PoseAnalyzer(emaAlpha: 1.0);
      final tracker = PoseTelemetryTracker();
      final t0 = DateTime(2026, 12, 11, 8, 55, 0);
      final pose = _syntheticPose(elbowDeg: 172.0, bodyLineDeg: 174.0, horizonTiltDeg: 5.0);

      analyzer.analyze(pose: pose, exerciseType: PoseExerciseType.frontLever, timestamp: t0);
      final mHold = analyzer.analyze(
        pose: pose,
        exerciseType: PoseExerciseType.frontLever,
        timestamp: t0.add(const Duration(milliseconds: 400)),
      );
      final tel = tracker.update(
        exercise: PoseExerciseType.frontLever,
        metrics: mHold,
        pose: pose,
        preferLeftSide: analyzer.preferLeftSide,
        timestamp: t0.add(const Duration(milliseconds: 400)),
      );
      expect(tel.activePhase, 'hold');
      expect(tel.isHoldBased, isTrue);

      final report = tracker.buildSetReport(
        exercise: PoseExerciseType.frontLever,
        finalMetrics: mHold,
      );
      expect(report.title, contains('Front Lever'));
      expect(report.actionItems.length, 3);
    });
  });

  group('PoseRagExplanationService', () {
    test('Truy xuất chunks & làm giàu báo cáo khi có Gemini mock, fallback an toàn khi lỗi', () async {
      final tracker = PoseTelemetryTracker();
      final analyzer = PoseAnalyzer(emaAlpha: 1.0);
      final pose = _syntheticPose(elbowDeg: 168.0, bodyLineDeg: 140.0);
      final metrics = analyzer.analyze(
        pose: pose,
        exerciseType: PoseExerciseType.pushup,
        timestamp: DateTime(2026, 12, 11, 9, 0, 0),
      );
      tracker.update(
        exercise: PoseExerciseType.pushup,
        metrics: metrics,
        pose: pose,
        preferLeftSide: analyzer.preferLeftSide,
      );
      final baseReport = tracker.buildSetReport(
        exercise: PoseExerciseType.pushup,
        finalMetrics: metrics,
      );

      final chunks = PoseRagExplanationService.retrieveChunks(baseReport);
      expect(chunks, isNotEmpty);

      final okService = PoseRagExplanationService(
        request: ({required question, required dataSummary}) async {
          expect(dataSummary, contains('POSE-PU-CORE'));
          return 'Giữ hông thẳng hơn bằng cách siết cơ bụng trước khi hạ ngực.';
        },
      );
      final enriched = await okService.enrichReport(baseReport);
      expect(enriched.ragNarrative, contains('siết cơ bụng'));
      expect(enriched.ragSources, isNotEmpty);

      final failingService = PoseRagExplanationService(
        request: ({required question, required dataSummary}) async {
          throw Exception('network down');
        },
      );
      final fallback = await failingService.enrichReport(baseReport);
      expect(fallback.ragNarrative, isNull);
    });
  });

  group('Widgets: PoseTelemetryPanel & PoseSetReportSheet', () {
    testWidgets('PoseTelemetryPanel mở rộng hiển thị Live & Rep checks', (tester) async {
      final initial = PoseTelemetryResponse.initial(PoseExerciseType.pushup).copyWithForTest();
      final telemetryNotifier = ValueNotifier<PoseTelemetryResponse>(initial);
      final expandedNotifier = ValueNotifier<bool>(false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoseTelemetryPanel(
              telemetryListenable: telemetryNotifier,
              expandedListenable: expandedNotifier,
              onToggleExpanded: () {
                expandedNotifier.value = !expandedNotifier.value;
              },
            ),
          ),
        ),
      );

      expect(find.text('UP'), findsOneWidget);
      expect(find.text('Chi tiết'), findsOneWidget);
      await tester.tap(find.text('Chi tiết'));
      await tester.pump();

      expect(find.text('Thu gọn'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Rep checks'), findsOneWidget);
      expect(find.text('Khuỷu tay'), findsOneWidget);

      telemetryNotifier.dispose();
      expandedNotifier.dispose();
    });

    testWidgets('PoseSetReportSheet hiển thị KPI, RAG và gọi onSaveWorkout', (tester) async {
      var savedCalled = false;
      const report = PoseSetReportResponse(
        schemaVersion: '1.0.0',
        sessionId: 's1',
        exerciseId: 'ai_pose_pushup',
        title: 'Phân tích kỹ thuật Hít đất (Push-up)',
        subtitle: '2 reps chuẩn',
        perRepGauges: <PoseRepScore>[
          PoseRepScore(repIndex: 1, score: 88, status: 'completed'),
          PoseRepScore(repIndex: 2, score: 94, status: 'completed'),
        ],
        repsAnalyzed: 2,
        framesValid: 120,
        framesTotal: 120,
        averageScore: 91,
        detectedVariantLabel: 'Chống đẩy chuẩn',
        detectedVariantNote: 'chu kỳ khuỷu tay',
        errorCount: 0,
        cautionCount: 1,
        avgSpeed: 0.42,
        speedUnit: 'bh/s',
        speedDropPct: 5.0,
        isCalibrated: false,
        assessment: 'Ổn định và có thể lặp lại.',
        variantExplanation: 'Đo từ góc khuỷu tay.',
        measurementMethod: '120/120 khung hình.',
        actionItems: <PoseActionItem>[
          PoseActionItem(priority: 1, title: 'Hạ có kiểm soát', detail: '1,5-2 giây'),
        ],
      );

      final ragService = PoseRagExplanationService(
        request: ({required question, required dataSummary}) async =>
            'Nhận xét RAG: biên độ đẩy đồng đều.',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoseSetReportSheet(
              initialReport: report,
              ragService: ragService,
              onSaveWorkout: () async {
                savedCalled = true;
              },
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Phân tích kỹ thuật Hít đất (Push-up)'), findsOneWidget);
      expect(find.text('91/100'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Nhận xét RAG: biên độ đẩy đồng đều.'),
        200.0,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nhận xét RAG: biên độ đẩy đồng đều.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Buổi tập tới: 3 điều cần làm'),
        200.0,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Buổi tập tới: 3 điều cần làm'), findsOneWidget);

      await tester.tap(find.text('Lưu buổi tập'));
      await tester.pumpAndSettle();
      expect(savedCalled, isTrue);
    });
  });
}

extension on PoseTelemetryResponse {
  PoseTelemetryResponse copyWithForTest() {
    return PoseTelemetryResponse(
      schemaVersion: schemaVersion,
      sessionId: sessionId,
      exerciseId: exerciseId,
      displayName: displayName,
      detectedVariant: detectedVariant,
      cameraView: cameraView,
      isHoldBased: isHoldBased,
      frameIndex: 10,
      timestampMs: 330,
      fps: 30.0,
      poseDetected: true,
      poseConfidence: 0.92,
      isCalibrated: false,
      overallScore: 90,
      currentRepIndex: 1,
      targetReps: 3,
      activePhase: 'up',
      phases: phases,
      statusBannerText: 'Chuẩn form',
      statusSeverity: PoseMetricSeverity.good,
      repScores: const <PoseRepScore>[
        PoseRepScore(repIndex: 1, score: 90, status: 'in_progress'),
      ],
      primarySpeedValue: 0.55,
      primarySpeedUnit: 'bh/s',
      speedDirection: 'rising',
      speedLabel: 'tốc độ đẩy chuẩn hóa',
      chartTitle: chartTitle,
      chartYUnit: chartYUnit,
      chartSeries: const <PoseChartPoint>[
        PoseChartPoint(timeSeconds: 0.0, value: -1.2, repIndex: 1, speed: 0.1),
        PoseChartPoint(timeSeconds: 0.3, value: -0.9, repIndex: 1, speed: 0.55),
      ],
      repNumbers: const <PoseMetricEntry>[
        PoseMetricEntry(
          key: 'min_elbow',
          label: 'Độ sâu khuỷu tay',
          value: 82.0,
          unit: '°',
          formatted: '82°',
        ),
      ],
      liveMetrics: const <PoseLiveMetric>[
        PoseLiveMetric(
          pinNumber: 1,
          key: 'elbow_angle',
          label: 'Khuỷu tay',
          value: 168.0,
          unit: '°',
          formatted: '168°',
          anchorLandmark: PoseLandmarkType.leftElbow,
          severity: PoseMetricSeverity.good,
        ),
      ],
      plumbLines: plumbLines,
      repChecks: const <PoseRepCheck>[
        PoseRepCheck(
          key: 'elbow_lockout',
          label: 'Duỗi thẳng lockout',
          status: PoseRepCheckStatus.passed,
          category: PoseRepCheckCategory.caution,
        ),
      ],
    );
  }
}
