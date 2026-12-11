import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../data/app_scope.dart';
import '../../../../data/auth_scope.dart';
import '../../../../models/workout.dart';
import '../../../../services/audio_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/workout_calculator.dart';
import '../models/pose_metrics.dart';
import '../models/pose_telemetry_response.dart';
import '../services/form_evaluator.dart';
import '../services/pose_analyzer.dart';
import '../services/pose_telemetry_tracker.dart';
import '../utils/camera_input_converter.dart';
import '../widgets/pose_painter.dart';
import '../widgets/pose_set_report_sheet.dart';
import '../widgets/pose_telemetry_panel.dart';

@immutable
class _SkeletonOverlayState {
  final List<Pose> poses;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lensDirection;
  final double elbowAngle;
  final double bodyLineAngle;
  final bool preferLeftSide;
  final List<PoseLiveMetric> liveMetrics;
  final List<PosePlumbLine> plumbLines;

  const _SkeletonOverlayState({
    required this.poses,
    required this.imageSize,
    required this.rotation,
    required this.lensDirection,
    required this.elbowAngle,
    required this.bodyLineAngle,
    required this.preferLeftSide,
    this.liveMetrics = const <PoseLiveMetric>[],
    this.plumbLines = const <PosePlumbLine>[],
  });

  static const empty = _SkeletonOverlayState(
    poses: <Pose>[],
    imageSize: Size.zero,
    rotation: InputImageRotation.rotation0deg,
    lensDirection: CameraLensDirection.back,
    elbowAngle: 0.0,
    bodyLineAngle: 0.0,
    preferLeftSide: true,
  );
}

enum _CameraBootStatus { initializing, ready, permissionDenied, noCamera, error }

/// Màn hình AI Coach Camera thời gian thực:
/// - Tối ưu 30 FPS với `ResolutionPreset.medium` và `PoseDetectionMode.stream`.
/// - Không gọi `setState()` theo từng frame: chỉ cập nhật `ValueNotifier` cho `PosePainter` và HUD.
/// - Có cờ `_isProcessingFrame` chống nghẽn frame và quản lý trọn vòng đời `WidgetsBindingObserver`.
class LivePoseScreen extends StatefulWidget {
  const LivePoseScreen({
    super.key,
    this.initialExercise = PoseExerciseType.pushup,
    this.formEvaluator,
  });

  final PoseExerciseType initialExercise;
  final FormEvaluator? formEvaluator;

  @override
  State<LivePoseScreen> createState() => _LivePoseScreenState();
}

class _LivePoseScreenState extends State<LivePoseScreen>
    with WidgetsBindingObserver {
  late final PoseDetector _poseDetector;
  late final PoseAnalyzer _poseAnalyzer;
  late final PoseTelemetryTracker _telemetryTracker;
  late final TfliteFrontLeverEvaluator _frontLeverEvaluator;
  static const PlaceholderFormEvaluator _pushupEvaluator =
      PlaceholderFormEvaluator();

  late final ValueNotifier<PoseExerciseType> _exerciseNotifier;
  late final ValueNotifier<PoseMetrics> _metricsNotifier;
  late final ValueNotifier<PoseTelemetryResponse> _telemetryNotifier;
  late final ValueNotifier<bool> _telemetryExpandedNotifier;
  late final ValueNotifier<_SkeletonOverlayState> _overlayNotifier;
  late final ValueNotifier<bool> _showAnglesNotifier;

  CameraController? _cameraController;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  int _activeCameraIndex = 0;

  _CameraBootStatus _bootStatus = _CameraBootStatus.initializing;
  String? _bootErrorMessage;

  bool _isProcessingFrame = false;
  bool _isStoppingOrDisposing = false;
  bool _isSavingSession = false;

  DateTime _sessionStartedAt = DateTime.now();
  int _fpsFrameCounter = 0;
  DateTime _fpsWindowStart = DateTime.now();
  double _currentFps = 0.0;
  int _lastAnnouncedFiveSecBucket = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _poseDetector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.base,
      ),
    );
    _frontLeverEvaluator = TfliteFrontLeverEvaluator();
    unawaited(_frontLeverEvaluator.loadModel());

    final initialEvaluator = widget.formEvaluator ??
        (widget.initialExercise == PoseExerciseType.frontLever
            ? _frontLeverEvaluator
            : _pushupEvaluator);
    _poseAnalyzer = PoseAnalyzer(formEvaluator: initialEvaluator);
    _telemetryTracker = PoseTelemetryTracker();

    _exerciseNotifier = ValueNotifier<PoseExerciseType>(widget.initialExercise);
    _metricsNotifier = ValueNotifier<PoseMetrics>(PoseMetrics.initial());
    _telemetryNotifier = ValueNotifier<PoseTelemetryResponse>(
      PoseTelemetryResponse.initial(widget.initialExercise),
    );
    _telemetryExpandedNotifier = ValueNotifier<bool>(false);
    _overlayNotifier = ValueNotifier<_SkeletonOverlayState>(
      _SkeletonOverlayState.empty,
    );
    _showAnglesNotifier = ValueNotifier<bool>(true);

    _bootCameraPipeline();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (controller != null && controller.value.isInitialized) {
        _teardownCameraController();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null &&
          _bootStatus == _CameraBootStatus.ready &&
          mounted) {
        _startCameraAtIndex(_activeCameraIndex);
      }
    }
  }

  Future<void> _bootCameraPipeline() async {
    if (!mounted) return;
    setState(() {
      _bootStatus = _CameraBootStatus.initializing;
      _bootErrorMessage = null;
    });

    try {
      final permStatus = await Permission.camera.request();
      if (!mounted) return;
      if (!permStatus.isGranted) {
        setState(() {
          _bootStatus = _CameraBootStatus.permissionDenied;
        });
        return;
      }

      _cameras = await availableCameras();
      if (!mounted) return;
      if (_cameras.isEmpty) {
        setState(() {
          _bootStatus = _CameraBootStatus.noCamera;
        });
        return;
      }

      // Mặc định ưu tiên camera trước để người tự tập dễ quan sát HUD,
      // nếu không có thì dùng camera đầu tiên.
      final frontIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _activeCameraIndex = frontIdx >= 0 ? frontIdx : 0;

      await _startCameraAtIndex(_activeCameraIndex);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _bootStatus = _CameraBootStatus.error;
        _bootErrorMessage = 'Không thể khởi tạo Camera: $e';
      });
    }
  }

  Future<void> _startCameraAtIndex(int index) async {
    await _teardownCameraController();
    if (!mounted || _cameras.isEmpty) return;

    final safeIdx = index.clamp(0, _cameras.length - 1);
    final selectedCamera = _cameras[safeIdx];

    final controller = CameraController(
      selectedCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: CameraInputConverter.preferredImageFormatGroup,
    );

    _isStoppingOrDisposing = false;
    _cameraController = controller;

    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _fpsFrameCounter = 0;
      _fpsWindowStart = DateTime.now();
      await controller.startImageStream(_onCameraFrame);

      if (mounted) {
        setState(() {
          _activeCameraIndex = safeIdx;
          _bootStatus = _CameraBootStatus.ready;
          _bootErrorMessage = null;
        });
      }
    } catch (e) {
      await _teardownCameraController();
      if (!mounted) return;
      setState(() {
        _bootStatus = _CameraBootStatus.error;
        _bootErrorMessage = 'Không thể mở luồng hình ảnh: $e';
      });
    }
  }

  Future<void> _teardownCameraController() async {
    final controller = _cameraController;
    if (controller == null) return;
    _isStoppingOrDisposing = true;
    _cameraController = null;

    try {
      if (controller.value.isInitialized &&
          controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}

    try {
      await controller.dispose();
    } catch (_) {}
  }

  Future<void> _onCameraFrame(CameraImage image) async {
    if (_isProcessingFrame || _isStoppingOrDisposing || !mounted) return;
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    _isProcessingFrame = true;
    try {
      final camera = _cameras[_activeCameraIndex];
      final deviceOrientation = controller.value.deviceOrientation;
      final inputImage = CameraInputConverter.convert(
        image: image,
        camera: camera,
        deviceOrientation: deviceOrientation,
      );
      if (inputImage == null || inputImage.metadata == null) return;

      final poses = await _poseDetector.processImage(inputImage);
      if (!mounted || _isStoppingOrDisposing) return;

      // Tính FPS thực tế mỗi cửa sổ ~500ms.
      final now = DateTime.now();
      _fpsFrameCounter += 1;
      final elapsedMs = now.difference(_fpsWindowStart).inMilliseconds;
      if (elapsedMs >= 500) {
        _currentFps = (_fpsFrameCounter * 1000.0) / elapsedMs;
        _fpsFrameCounter = 0;
        _fpsWindowStart = now;
      }

      final prevMetrics = _metricsNotifier.value;
      final activeExercise = _exerciseNotifier.value;
      final primaryPose = poses.isNotEmpty ? poses.first : null;

      final nextMetrics = _poseAnalyzer.analyze(
        pose: primaryPose,
        exerciseType: activeExercise,
        timestamp: now,
        fps: _currentFps,
      );

      // Phát âm thanh phản hồi tức thì qua AudioService khi +1 Rep hoặc đạt mốc mỗi 5 giây giữ chuẩn.
      if (!activeExercise.isHoldBased) {
        if (nextMetrics.reps > prevMetrics.reps) {
          unawaited(AudioService().playDing());
        }
      } else {
        final fiveSecBucket = nextMetrics.holdDuration.inSeconds ~/ 5;
        if (fiveSecBucket > _lastAnnouncedFiveSecBucket && fiveSecBucket > 0) {
          _lastAnnouncedFiveSecBucket = fiveSecBucket;
          unawaited(AudioService().playDing());
        }
      }

      _metricsNotifier.value = nextMetrics;
      final nextTelemetry = _telemetryTracker.update(
        exercise: activeExercise,
        metrics: nextMetrics,
        pose: primaryPose,
        preferLeftSide: _poseAnalyzer.preferLeftSide,
        timestamp: now,
      );
      _telemetryNotifier.value = nextTelemetry;
      _overlayNotifier.value = _SkeletonOverlayState(
        poses: poses,
        imageSize: inputImage.metadata!.size,
        rotation: inputImage.metadata!.rotation,
        lensDirection: camera.lensDirection,
        elbowAngle: nextMetrics.elbowAngle,
        bodyLineAngle: nextMetrics.bodyLineAngle,
        preferLeftSide: _poseAnalyzer.preferLeftSide,
        liveMetrics: nextTelemetry.liveMetrics,
        plumbLines: nextTelemetry.plumbLines,
      );
    } catch (_) {
      // Bỏ qua frame lỗi đơn lẻ để luồng camera 30 FPS luôn ổn định.
    } finally {
      _isProcessingFrame = false;
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isSavingSession) return;
    unawaited(AudioService().playTap());
    final nextIdx = (_activeCameraIndex + 1) % _cameras.length;
    _overlayNotifier.value = _SkeletonOverlayState.empty;
    await _startCameraAtIndex(nextIdx);
  }

  void _selectExercise(PoseExerciseType nextType) {
    if (_exerciseNotifier.value == nextType) return;
    unawaited(AudioService().playTap());
    if (widget.formEvaluator == null) {
      _poseAnalyzer.setFormEvaluator(
        nextType == PoseExerciseType.frontLever
            ? _frontLeverEvaluator
            : _pushupEvaluator,
      );
    }
    _frontLeverEvaluator.reset();
    _exerciseNotifier.value = nextType;
    _resetMetricsInternal();
  }

  void _resetSession() {
    unawaited(AudioService().playTap());
    _resetMetricsInternal();
  }

  void _resetMetricsInternal() {
    _poseAnalyzer.reset();
    _telemetryTracker.reset();
    _sessionStartedAt = DateTime.now();
    _lastAnnouncedFiveSecBucket = 0;
    _metricsNotifier.value = PoseMetrics.initial().copyWith(fps: _currentFps);
    _telemetryNotifier.value = PoseTelemetryResponse.initial(
      _exerciseNotifier.value,
    );
  }

  Future<void> _completeAndSaveSession() async {
    if (_isSavingSession) return;
    final metrics = _metricsNotifier.value;
    final exercise = _exerciseNotifier.value;

    final hasValidWork = exercise.isHoldBased
        ? metrics.holdDuration.inMilliseconds >= 1000
        : metrics.reps >= 1;

    if (!hasValidWork) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E293B),
          content: Text(
            exercise.isHoldBased
                ? 'Hãy giữ chuẩn Front Lever ít nhất 1 giây trước khi lưu buổi tập.'
                : 'Hãy thực hiện ít nhất 1 Rep hít đất trước khi lưu buổi tập.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      return;
    }

    final report = _telemetryTracker.buildSetReport(
      exercise: exercise,
      finalMetrics: metrics,
    );

    final savedFromReport = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => PoseSetReportSheet(
        initialReport: report,
        onSaveWorkout: () => _persistWorkoutSession(metrics, exercise),
      ),
    );

    if (savedFromReport == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _persistWorkoutSession(
    PoseMetrics metrics,
    PoseExerciseType exercise,
  ) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) {
      return;
    }

    setState(() {
      _isSavingSession = true;
    });

    try {
      final workoutRepo = AppScope.of(context, listen: false).workout;
      final wallSeconds = DateTime.now()
          .difference(_sessionStartedAt)
          .inSeconds
          .clamp(1, 7200);

      final effectiveSeconds = exercise.isHoldBased
          ? math.max(wallSeconds, metrics.holdDuration.inSeconds.clamp(1, 7200))
          : math.max(wallSeconds, metrics.reps * 4);

      final weightKg = user.weightKg > 0 ? user.weightKg : 60.0;

      final estimatedKcal = WorkoutCalculator.estimateCalories(
        met: exercise.met,
        weightKg: weightKg,
        durationSeconds: effectiveSeconds,
      );

      final durationMins = ((effectiveSeconds + 30) ~/ 60).clamp(1, 600);
      final summaryNote = exercise.isHoldBased
          ? 'AI Coach Camera · Giữ chuẩn ${metrics.formattedHoldTime} (${metrics.holdDuration.inSeconds}s) · Góc lệch ${metrics.horizonTiltAngle.round()}°'
          : 'AI Coach Camera · ${metrics.reps} reps chuẩn form · Góc khuỷu ${metrics.elbowAngle.round()}°';

      final aiWorkout = Workout(
        id: exercise.id,
        name: 'AI Camera: ${exercise.title}',
        durationMinutes: durationMins,
        caloriesBurned: estimatedKcal,
        intensity: WorkoutIntensity.intense,
        category: exercise.category,
        met: exercise.met,
        exerciseCount: 1,
        description: summaryNote,
      );

      // Dừng luồng camera trước khi ghi DB và điều hướng về màn Tập luyện.
      await _teardownCameraController();

      await workoutRepo.completeWorkout(
        userId: user.id,
        workout: aiWorkout,
        actualSeconds: effectiveSeconds,
        userWeightKg: weightKg,
        overrideCalories: estimatedKcal,
        exercisesCompleted: 1,
        feedback: WorkoutFeedback.justRight,
        note: summaryNote,
      );

      await AudioService().playSuccess();
      if (!mounted) return;

      final resultLabel = exercise.isHoldBased
          ? 'Giữ Front Lever ${metrics.formattedHoldTime}'
          : '${metrics.reps} reps Hít đất';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.primary,
          content: Text(
            'Đã lưu buổi tập AI: $resultLabel (~$estimatedKcal kcal)',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingSession = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.danger,
          content: Text('Không thể lưu buổi tập: $e'),
        ),
      );
      rethrow;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _isStoppingOrDisposing = true;
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      unawaited(() async {
        try {
          if (controller.value.isInitialized &&
              controller.value.isStreamingImages) {
            await controller.stopImageStream();
          }
        } catch (_) {}
        try {
          await controller.dispose();
        } catch (_) {}
      }());
    }
    unawaited(_poseDetector.close());
    unawaited(_frontLeverEvaluator.close());
    if (widget.formEvaluator != null &&
        !identical(widget.formEvaluator, _frontLeverEvaluator)) {
      unawaited(widget.formEvaluator!.close());
    }
    _exerciseNotifier.dispose();
    _metricsNotifier.dispose();
    _telemetryNotifier.dispose();
    _telemetryExpandedNotifier.dispose();
    _overlayNotifier.dispose();
    _showAnglesNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        backgroundColor: const Color(0xFF070B12),
        body: Stack(
          fit: StackFit.expand,
          children: [
            _buildViewportContent(),
            SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _TopGlassHud(
                    exerciseNotifier: _exerciseNotifier,
                    metricsNotifier: _metricsNotifier,
                    onSelectExercise: _selectExercise,
                    onClose: () => Navigator.of(context).pop(),
                  ),
                  if (_bootStatus == _CameraBootStatus.ready)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: PoseTelemetryPanel(
                              telemetryListenable: _telemetryNotifier,
                              expandedListenable: _telemetryExpandedNotifier,
                              onToggleExpanded: () {
                                _telemetryExpandedNotifier.value =
                                    !_telemetryExpandedNotifier.value;
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          _BottomControlBar(
                            canSwitchCamera: _cameras.length > 1,
                            showAnglesNotifier: _showAnglesNotifier,
                            metricsNotifier: _metricsNotifier,
                            exerciseNotifier: _exerciseNotifier,
                            isSaving: _isSavingSession,
                            onSwitchCamera: _switchCamera,
                            onReset: _resetSession,
                            onToggleAngles: () {
                              unawaited(AudioService().playTap());
                              _showAnglesNotifier.value =
                                  !_showAnglesNotifier.value;
                            },
                            onCompleteAndSave: _completeAndSaveSession,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewportContent() {
    switch (_bootStatus) {
      case _CameraBootStatus.initializing:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF10B981)),
              SizedBox(height: 14),
              Text(
                'Đang khởi động AI Coach Camera...',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );

      case _CameraBootStatus.permissionDenied:
        return _PermissionDeniedView(
          onOpenSettings: () async {
            await openAppSettings();
          },
          onRetry: _bootCameraPipeline,
        );

      case _CameraBootStatus.noCamera:
      case _CameraBootStatus.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_off_rounded,
                  size: 54,
                  color: Color(0xFFF87171),
                ),
                const SizedBox(height: 14),
                Text(
                  _bootStatus == _CameraBootStatus.noCamera
                      ? 'Thiết bị không tìm thấy cảm biến Camera khả dụng.'
                      : (_bootErrorMessage ?? 'Đã xảy ra lỗi khởi tạo Camera.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _bootCameraPipeline,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Thử khởi động lại'),
                ),
              ],
            ),
          ),
        );

      case _CameraBootStatus.ready:
        final controller = _cameraController;
        if (controller == null || !controller.value.isInitialized) {
          return const SizedBox.shrink();
        }

        // PreviewSize của Camera plugin luôn ở hướng landscape (width > height);
        // cần đảo tỷ lệ khi màn hình dọc để lấp đầy chuẩn BoxFit.cover.
        final isPortrait =
            MediaQuery.orientationOf(context) == Orientation.portrait;
        final rawPreviewSize = controller.value.previewSize;
        final previewW = rawPreviewSize == null
            ? 1.0
            : (isPortrait ? rawPreviewSize.height : rawPreviewSize.width);
        final previewH = rawPreviewSize == null
            ? 1.0
            : (isPortrait ? rawPreviewSize.width : rawPreviewSize.height);

        return Stack(
          fit: StackFit.expand,
          children: [
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: previewW,
                  height: previewH,
                  child: CameraPreview(controller),
                ),
              ),
            ),
            // Lớp vẽ khung xương biệt lập hoàn toàn bằng RepaintBoundary + ValueListenableBuilder.
            RepaintBoundary(
              child: ValueListenableBuilder<bool>(
                valueListenable: _showAnglesNotifier,
                builder: (context, showAngles, _) {
                  return ValueListenableBuilder<_SkeletonOverlayState>(
                    valueListenable: _overlayNotifier,
                    builder: (context, overlay, _) {
                      return CustomPaint(
                        painter: PosePainter(
                          poses: overlay.poses,
                          imageSize: overlay.imageSize,
                          rotation: overlay.rotation,
                          cameraLensDirection: overlay.lensDirection,
                          showAngles: showAngles,
                          elbowAngle: overlay.elbowAngle,
                          bodyLineAngle: overlay.bodyLineAngle,
                          preferLeftSide: overlay.preferLeftSide,
                          liveMetrics: overlay.liveMetrics,
                          plumbLines: overlay.plumbLines,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
    }
  }
}

// ── HUD nổi bán trong suốt ở cạnh trên ─────────────────────────────────────────

class _TopGlassHud extends StatelessWidget {
  const _TopGlassHud({
    required this.exerciseNotifier,
    required this.metricsNotifier,
    required this.onSelectExercise,
    required this.onClose,
  });

  final ValueNotifier<PoseExerciseType> exerciseNotifier;
  final ValueNotifier<PoseMetrics> metricsNotifier;
  final ValueChanged<PoseExerciseType> onSelectExercise;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: const Color(0xB80F172A),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: ValueListenableBuilder<PoseExerciseType>(
              valueListenable: exerciseNotifier,
              builder: (context, exercise, _) {
                return ValueListenableBuilder<PoseMetrics>(
                  valueListenable: metricsNotifier,
                  builder: (context, metrics, _) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: onClose,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    for (final type in PoseExerciseType.values)
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => onSelectExercise(type),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 7,
                                              horizontal: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: exercise == type
                                                  ? const Color(0xFF10B981)
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                            ),
                                            child: Text(
                                              type.title,
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: exercise == type
                                                    ? Colors.white
                                                    : Colors.white70,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FpsBadge(fps: metrics.fps),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child: Text(
                                      exercise.isHoldBased
                                          ? metrics.formattedHoldTime
                                          : '${metrics.reps}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    exercise.isHoldBased ? 'HOLD' : 'REPS',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF34D399),
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _StagePill(stage: metrics.stage),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricMiniChip(
                                label: 'Khuỷu',
                                value: '${metrics.elbowAngle.round()}°',
                                accent: const Color(0xFF38BDF8),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _MetricMiniChip(
                                label: 'Lưng-Hông',
                                value: '${metrics.bodyLineAngle.round()}°',
                                accent: const Color(0xFFFBBF24),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _MetricMiniChip(
                                label: 'Ngang',
                                value: '${metrics.horizonTiltAngle.round()}°',
                                accent: const Color(0xFFA78BFA),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _FormStatusBadge(metrics: metrics),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FormStatusBadge extends StatelessWidget {
  const _FormStatusBadge({required this.metrics});

  final PoseMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final isGood = metrics.isGoodForm;
    final isSevereError =
        !isGood &&
        (metrics.formStatus == 'Cong tay' ||
            metrics.formStatus == 'Không gồng bụng');

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final Color textColor;
    final IconData iconData;

    if (isGood) {
      bgColor = Colors.greenAccent.withValues(alpha: 0.16);
      borderColor = Colors.greenAccent.withValues(alpha: 0.72);
      accentColor = Colors.greenAccent;
      textColor = const Color(0xFFD1FAE5);
      iconData = Icons.verified_rounded;
    } else if (isSevereError) {
      bgColor = const Color(0x38EF4444);
      borderColor = Colors.redAccent.withValues(alpha: 0.80);
      accentColor = const Color(0xFFFF8A80);
      textColor = const Color(0xFFFEE2E2);
      iconData = Icons.error_outline_rounded;
    } else {
      bgColor = const Color(0x36F97316);
      borderColor = Colors.orangeAccent.withValues(alpha: 0.75);
      accentColor = const Color(0xFFFFD180);
      textColor = const Color(0xFFFFEDD5);
      iconData = Icons.warning_amber_rounded;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(iconData, size: 16, color: accentColor),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              metrics.formattedFormBadge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FpsBadge extends StatelessWidget {
  const _FpsBadge({required this.fps});

  final double fps;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        '${fps.round()} FPS',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Color(0xFF34D399),
        ),
      ),
    );
  }
}

class _StagePill extends StatelessWidget {
  const _StagePill({required this.stage});

  final String stage;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (stage) {
      case 'HOLD':
      case 'UP':
        bg = const Color(0x3310B981);
        fg = const Color(0xFF34D399);
        break;
      case 'DOWN':
        bg = const Color(0x3338BDF8);
        fg = const Color(0xFF7DD3FC);
        break;
      default:
        bg = Colors.white.withValues(alpha: 0.12);
        fg = Colors.white70;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Text(
        stage,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: fg,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _MetricMiniChip extends StatelessWidget {
  const _MetricMiniChip({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white70,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Thanh điều khiển cạnh dưới ─────────────────────────────────────────────────

class _BottomControlBar extends StatelessWidget {
  const _BottomControlBar({
    required this.canSwitchCamera,
    required this.showAnglesNotifier,
    required this.metricsNotifier,
    required this.exerciseNotifier,
    required this.isSaving,
    required this.onSwitchCamera,
    required this.onReset,
    required this.onToggleAngles,
    required this.onCompleteAndSave,
  });

  final bool canSwitchCamera;
  final ValueNotifier<bool> showAnglesNotifier;
  final ValueNotifier<PoseMetrics> metricsNotifier;
  final ValueNotifier<PoseExerciseType> exerciseNotifier;
  final bool isSaving;
  final VoidCallback onSwitchCamera;
  final VoidCallback onReset;
  final VoidCallback onToggleAngles;
  final VoidCallback onCompleteAndSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xBF0F172A),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              children: [
                if (canSwitchCamera) ...[
                  _RoundIconBtn(
                    tooltip: 'Đổi Camera Trước / Sau',
                    icon: Icons.cameraswitch_rounded,
                    onTap: onSwitchCamera,
                  ),
                  const SizedBox(width: 8),
                ],
                _RoundIconBtn(
                  tooltip: 'Đặt lại số Rep / Bộ đếm giờ',
                  icon: Icons.restart_alt_rounded,
                  onTap: onReset,
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: showAnglesNotifier,
                  builder: (context, showAngles, _) {
                    return _RoundIconBtn(
                      tooltip: showAngles
                          ? 'Ẩn số đo góc trên khớp'
                          : 'Hiện số đo góc trên khớp',
                      icon: Icons.straighten_rounded,
                      active: showAngles,
                      onTap: onToggleAngles,
                    );
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ValueListenableBuilder<PoseExerciseType>(
                    valueListenable: exerciseNotifier,
                    builder: (context, exercise, _) {
                      return ValueListenableBuilder<PoseMetrics>(
                        valueListenable: metricsNotifier,
                        builder: (context, metrics, _) {
                          final readyToSave = exercise.isHoldBased
                              ? metrics.holdDuration.inMilliseconds >= 1000
                              : metrics.reps >= 1;
                          return FilledButton.icon(
                            onPressed: isSaving ? null : onCompleteAndSave,
                            style: FilledButton.styleFrom(
                              backgroundColor: readyToSave
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF334155),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_circle_rounded,
                                    size: 19,
                                  ),
                            label: const Text(
                              'Hoàn thành & Lưu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundIconBtn extends StatelessWidget {
  const _RoundIconBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: active
                ? const Color(0x3810B981)
                : Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active
                  ? const Color(0xFF10B981)
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Icon(
            icon,
            size: 21,
            color: active ? const Color(0xFF34D399) : Colors.white,
          ),
        ),
      ),
    );
  }
}

// ── Giao diện báo lỗi từ chối quyền Camera tiếng Việt ──────────────────────────

class _PermissionDeniedView extends StatelessWidget {
  const _PermissionDeniedView({
    required this.onOpenSettings,
    required this.onRetry,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0x26F59E0B),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.no_photography_rounded,
                  color: Color(0xFFFBBF24),
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Cần cấp quyền Camera cho AI Coach',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'HealthFlow cần quyền truy cập Camera để nhận diện khung xương thời gian thực, đo góc khớp và tự động đếm Rep / thời gian giữ chuẩn cho bạn. Dữ liệu hình ảnh được xử lý trực tiếp trên máy, không tải lên máy chủ.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenSettings,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.settings_rounded, size: 19),
                  label: const Text(
                    'Mở Cài đặt ứng dụng',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: Colors.white70,
                ),
                label: const Text(
                  'Đã cấp quyền — Thử lại',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
