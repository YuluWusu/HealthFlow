import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../data/app_scope.dart';
import '../../../../data/auth_scope.dart';
import '../../../../models/workout.dart';
import '../../../../services/audio_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/workout_calculator.dart';
import '../data/pose_exercise_catalog.dart';
import '../models/pose_exercise_config.dart';
import '../models/pose_metrics.dart';
import '../services/form_evaluator.dart';
import '../services/pose_analyzer.dart';
import '../services/pose_voice_coach.dart';
import '../utils/camera_input_converter.dart';
import '../widgets/pose_painter.dart';

@immutable
class _SkeletonOverlayState {
  final List<Pose> poses;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lensDirection;
  final double elbowAngle;
  final double bodyLineAngle;
  final double kneeAngle;
  final double primaryAngleValue;
  final PoseExerciseType exerciseType;
  final bool preferLeftSide;

  const _SkeletonOverlayState({
    required this.poses,
    required this.imageSize,
    required this.rotation,
    required this.lensDirection,
    required this.elbowAngle,
    required this.bodyLineAngle,
    required this.kneeAngle,
    this.primaryAngleValue = 0.0,
    required this.exerciseType,
    required this.preferLeftSide,
  });

  static const empty = _SkeletonOverlayState(
    poses: <Pose>[],
    imageSize: Size.zero,
    rotation: InputImageRotation.rotation0deg,
    lensDirection: CameraLensDirection.back,
    elbowAngle: 0.0,
    bodyLineAngle: 0.0,
    kneeAngle: 0.0,
    primaryAngleValue: 0.0,
    exerciseType: PoseExerciseType.pushup,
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
  late final TfliteFrontLeverEvaluator _frontLeverEvaluator;
  late final PoseVoiceCoachService _voiceCoach;
  static const PlaceholderFormEvaluator _pushupEvaluator =
      PlaceholderFormEvaluator();

  late final ValueNotifier<PoseExerciseType> _exerciseNotifier;
  late final ValueNotifier<PoseMetrics> _metricsNotifier;
  late final ValueNotifier<_SkeletonOverlayState> _overlayNotifier;
  late final ValueNotifier<bool> _showAnglesNotifier;

  CameraController? _cameraController;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  int _activeCameraIndex = 0;

  _CameraBootStatus _bootStatus = _CameraBootStatus.initializing;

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

    String? userId;
    try {
      userId = AuthScope.of(context, listen: false).currentUser?.id;
    } catch (_) {}
    _voiceCoach = PoseVoiceCoachService(userId: userId);
    unawaited(_voiceCoach.init());

    final initialEvaluator = widget.formEvaluator ??
        (widget.initialExercise == PoseExerciseType.frontLever
            ? _frontLeverEvaluator
            : _pushupEvaluator);
    _poseAnalyzer = PoseAnalyzer(formEvaluator: initialEvaluator);

    _exerciseNotifier = ValueNotifier<PoseExerciseType>(widget.initialExercise);
    _metricsNotifier = ValueNotifier<PoseMetrics>(PoseMetrics.initial());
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
      if (controller != null) {
        unawaited(_teardownCameraController());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null &&
          (_bootStatus == _CameraBootStatus.ready ||
              _bootStatus == _CameraBootStatus.error) &&
          _cameras.isNotEmpty &&
          mounted) {
        unawaited(_startCameraAtIndex(_activeCameraIndex));
      }
    }
  }

  Future<void> _bootCameraPipeline() async {
    if (!mounted) return;
    setState(() {
      _bootStatus = _CameraBootStatus.initializing;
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _bootStatus = _CameraBootStatus.error;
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

    try {
      await controller.initialize().timeout(const Duration(seconds: 6));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      if (controller.value.hasError || !controller.value.isInitialized) {
        await controller.dispose();
        if (mounted) {
          setState(() {
            _bootStatus = _CameraBootStatus.error;
          });
        }
        return;
      }

      _fpsFrameCounter = 0;
      _fpsWindowStart = DateTime.now();
      try {
        await controller.startImageStream(_onCameraFrame);
      } catch (_) {
        // Nếu thiết bị không mở được image stream, vẫn tránh văng lỗi màn đỏ.
      }

      controller.addListener(() {
        if (!mounted || _isStoppingOrDisposing) return;
        if (identical(_cameraController, controller) &&
            controller.value.hasError) {
          unawaited(_handleRuntimeCameraFailure());
        }
      });

      if (mounted) {
        setState(() {
          _isStoppingOrDisposing = false;
          _cameraController = controller;
          _activeCameraIndex = safeIdx;
          _bootStatus = _CameraBootStatus.ready;
        });
      } else {
        await controller.dispose();
      }
    } catch (_) {
      try {
        await controller.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _cameraController = null;
        _bootStatus = _CameraBootStatus.error;
      });
    }
  }

  Future<void> _handleRuntimeCameraFailure() async {
    await _teardownCameraController();
    if (!mounted) return;
    setState(() {
      _bootStatus = _CameraBootStatus.error;
    });
  }

  Future<void> _teardownCameraController({bool notify = true}) async {
    final controller = _cameraController;
    if (controller == null) return;
    _isStoppingOrDisposing = true;
    _cameraController = null;
    if (notify && mounted) {
      setState(() {});
    }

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

      // Phát âm thanh + rung nhẹ tức thì khi +1 Rep hoặc đạt mốc mỗi 5 giây giữ chuẩn.
      if (!activeExercise.isHoldBased) {
        if (nextMetrics.reps > prevMetrics.reps) {
          unawaited(AudioService().playDing());
          unawaited(HapticFeedback.lightImpact());
        }
      } else {
        final fiveSecBucket = nextMetrics.holdDuration.inSeconds ~/ 5;
        if (fiveSecBucket > _lastAnnouncedFiveSecBucket && fiveSecBucket > 0) {
          _lastAnnouncedFiveSecBucket = fiveSecBucket;
          unawaited(AudioService().playDing());
        }
      }

      // Phát câu nhắc giọng nói bất đồng bộ (không block khung hình 30 FPS).
      _voiceCoach.onFrame(
        exercise: activeExercise,
        prev: prevMetrics,
        next: nextMetrics,
        now: now,
      );

      _metricsNotifier.value = nextMetrics;
      _overlayNotifier.value = _SkeletonOverlayState(
        poses: poses,
        imageSize: inputImage.metadata!.size,
        rotation: inputImage.metadata!.rotation,
        lensDirection: camera.lensDirection,
        elbowAngle: nextMetrics.elbowAngle,
        bodyLineAngle: nextMetrics.bodyLineAngle,
        kneeAngle: nextMetrics.kneeAngle,
        primaryAngleValue: nextMetrics.primaryAngleValue,
        exerciseType: activeExercise,
        preferLeftSide: _poseAnalyzer.preferLeftSide,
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
    unawaited(HapticFeedback.lightImpact());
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
    unawaited(HapticFeedback.selectionClick());
    _resetMetricsInternal();
  }

  void _resetMetricsInternal() {
    _poseAnalyzer.reset();
    _voiceCoach.resetSession();
    unawaited(_voiceCoach.stop());
    _sessionStartedAt = DateTime.now();
    _lastAnnouncedFiveSecBucket = 0;
    _metricsNotifier.value = PoseMetrics.initial().copyWith(fps: _currentFps);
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
                ? 'Hãy giữ chuẩn ${exercise.shortLabel} ít nhất 1 giây trước khi lưu.'
                : 'Hãy thực hiện ít nhất 1 nhịp ${exercise.shortLabel} trước khi lưu.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      return;
    }

    unawaited(_voiceCoach.stop());

    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) {
      Navigator.of(context).pop();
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
          ? 'Camera tập luyện · Giữ chuẩn ${exercise.shortLabel} ${metrics.formattedHoldTime} (${metrics.holdDuration.inSeconds}s) · Góc lệch ${metrics.horizonTiltAngle.round()}°'
          : exercise == PoseExerciseType.squat
          ? 'Camera tập luyện · ${metrics.reps} reps ${exercise.shortLabel} · Góc gối ${metrics.kneeAngle.round()}°'
          : 'Camera tập luyện · ${metrics.reps} reps ${exercise.shortLabel} · Góc khuỷu ${metrics.elbowAngle.round()}°';

      final aiWorkout = Workout(
        id: exercise.id,
        name: 'Camera tập luyện: ${exercise.title}',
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
          ? 'Giữ ${exercise.shortLabel} ${metrics.formattedHoldTime}'
          : '${metrics.reps} nhịp ${exercise.shortLabel}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.primary,
          content: Text(
            'Đã lưu buổi tập: $resultLabel (~$estimatedKcal kcal)',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
      Navigator.of(context).pop(true);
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
    unawaited(_voiceCoach.dispose());
    unawaited(_poseDetector.close());
    unawaited(_frontLeverEvaluator.close());
    if (widget.formEvaluator != null &&
        !identical(widget.formEvaluator, _frontLeverEvaluator)) {
      unawaited(widget.formEvaluator!.close());
    }
    _exerciseNotifier.dispose();
    _metricsNotifier.dispose();
    _overlayNotifier.dispose();
    _showAnglesNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            _buildViewportContent(),
            SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TopGlassHud(
                        exerciseNotifier: _exerciseNotifier,
                        metricsNotifier: _metricsNotifier,
                        voiceEnabledNotifier: _voiceCoach.voiceEnabled,
                        isSpeakingNotifier: _voiceCoach.isSpeaking,
                        onSelectExercise: _selectExercise,
                        onToggleVoice: () {
                          unawaited(HapticFeedback.selectionClick());
                          unawaited(_voiceCoach.toggleVoice());
                        },
                        onClose: () {
                          unawaited(_voiceCoach.stop());
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  if (_bootStatus == _CameraBootStatus.ready ||
                      _bootStatus == _CameraBootStatus.noCamera ||
                      _bootStatus == _CameraBootStatus.error)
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
                        _showAnglesNotifier.value = !_showAnglesNotifier.value;
                      },
                      onCompleteAndSave: _completeAndSaveSession,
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
        return const ColoredBox(color: Colors.black);

      case _CameraBootStatus.permissionDenied:
        return _PermissionDeniedView(
          onOpenSettings: () async {
            await openAppSettings();
          },
          onRetry: _bootCameraPipeline,
        );

      case _CameraBootStatus.noCamera:
      case _CameraBootStatus.error:
        return const ColoredBox(color: Colors.black);

      case _CameraBootStatus.ready:
        final controller = _cameraController;
        if (controller == null ||
            _isStoppingOrDisposing ||
            !controller.value.isInitialized ||
            controller.value.hasError) {
          return const ColoredBox(color: Colors.black);
        }

        // PreviewSize của Camera plugin luôn ở hướng landscape (width > height);
        // cần đảo tỷ lệ khi màn hình dọc để lấp đầy chuẩn BoxFit.cover.
        final isPortrait =
            MediaQuery.orientationOf(context) == Orientation.portrait;
        final rawPreviewSize = controller.value.previewSize;
        if (rawPreviewSize == null ||
            rawPreviewSize.width <= 0 ||
            rawPreviewSize.height <= 0 ||
            !rawPreviewSize.width.isFinite ||
            !rawPreviewSize.height.isFinite) {
          return const ColoredBox(color: Colors.black);
        }
        final previewW =
            isPortrait ? rawPreviewSize.height : rawPreviewSize.width;
        final previewH =
            isPortrait ? rawPreviewSize.width : rawPreviewSize.height;

        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: previewW,
                  height: previewH,
                  child: _SafeCameraPreview(
                    controller: controller,
                    isDisposing: () =>
                        _isStoppingOrDisposing ||
                        !identical(_cameraController, controller),
                  ),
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
                          kneeAngle: overlay.kneeAngle,
                          primaryAngleValue: overlay.primaryAngleValue,
                          exerciseType: overlay.exerciseType,
                          preferLeftSide: overlay.preferLeftSide,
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

/// Lớp bọc hiển thị preview camera an toàn: khi cảm biến lỗi, mất kết nối hoặc
/// controller đã giải phóng thì tự động trả về nền đen thay vì văng ErrorWidget đỏ.
class _SafeCameraPreview extends StatelessWidget {
  const _SafeCameraPreview({
    required this.controller,
    required this.isDisposing,
  });

  final CameraController controller;
  final bool Function() isDisposing;

  @override
  Widget build(BuildContext context) {
    if (isDisposing()) {
      return const ColoredBox(color: Colors.black);
    }
    try {
      if (!controller.value.isInitialized || controller.value.hasError) {
        return const ColoredBox(color: Colors.black);
      }
      return ValueListenableBuilder<CameraValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          if (isDisposing() || !value.isInitialized || value.hasError) {
            return const ColoredBox(color: Colors.black);
          }
          final size = value.previewSize;
          final ratio = value.aspectRatio;
          if (size == null ||
              size.width <= 0 ||
              size.height <= 0 ||
              !ratio.isFinite ||
              ratio <= 0) {
            return const ColoredBox(color: Colors.black);
          }
          try {
            final preview = controller.buildPreview();
            final orientation = value.isRecordingVideo
                ? (value.recordingOrientation ?? value.deviceOrientation)
                : (value.previewPauseOrientation ??
                    value.lockedCaptureOrientation ??
                    value.deviceOrientation);
            final isLandscape =
                orientation == DeviceOrientation.landscapeLeft ||
                    orientation == DeviceOrientation.landscapeRight;
            final effectiveRatio = isLandscape ? ratio : (1.0 / ratio);
            if (!effectiveRatio.isFinite || effectiveRatio <= 0) {
              return const ColoredBox(color: Colors.black);
            }
            Widget rotated = preview;
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
              final turns = switch (orientation) {
                DeviceOrientation.portraitUp => 0,
                DeviceOrientation.landscapeRight => 1,
                DeviceOrientation.portraitDown => 2,
                DeviceOrientation.landscapeLeft => 3,
              };
              rotated = RotatedBox(quarterTurns: turns, child: preview);
            }
            return AspectRatio(
              aspectRatio: effectiveRatio,
              child: rotated,
            );
          } catch (_) {
            return const ColoredBox(color: Colors.black);
          }
        },
      );
    } catch (_) {
      return const ColoredBox(color: Colors.black);
    }
  }
}

// ── HUD nổi bán trong suốt ở cạnh trên ─────────────────────────────────────────

class _TopGlassHud extends StatelessWidget {
  const _TopGlassHud({
    required this.exerciseNotifier,
    required this.metricsNotifier,
    required this.voiceEnabledNotifier,
    required this.isSpeakingNotifier,
    required this.onSelectExercise,
    required this.onToggleVoice,
    required this.onClose,
  });

  final ValueNotifier<PoseExerciseType> exerciseNotifier;
  final ValueNotifier<PoseMetrics> metricsNotifier;
  final ValueNotifier<bool> voiceEnabledNotifier;
  final ValueNotifier<bool> isSpeakingNotifier;
  final ValueChanged<PoseExerciseType> onSelectExercise;
  final VoidCallback onToggleVoice;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xB8111827),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: ValueListenableBuilder<PoseExerciseType>(
              valueListenable: exerciseNotifier,
              builder: (context, exercise, _) {
                return ValueListenableBuilder<PoseMetrics>(
                  valueListenable: metricsNotifier,
                  builder: (context, metrics, _) {
                    final config = PoseExerciseCatalog.configFor(exercise);
                    final isLiftRatio =
                        config.primarySignal == PoseMetricSignal.heelLift ||
                        config.primarySignal == PoseMetricSignal.ankleLift;
                    final primaryDisplay = isLiftRatio
                        ? '${(metrics.primaryAngleValue * 100).round()}%'
                        : '${metrics.primaryAngleValue.round()}°';
                    final angleLabel = metrics.primaryAngleLabel.isNotEmpty
                        ? metrics.primaryAngleLabel
                        : config.primarySignal.shortLabel;
                    final secondaryDisplay = switch (config.secondarySignal) {
                      PoseMetricSignal.horizonTilt =>
                        'Nghiêng ${metrics.horizonTiltAngle.round()}°',
                      PoseMetricSignal.knee =>
                        'Gối ${metrics.kneeAngle.round()}°',
                      _ => 'Thân ${metrics.bodyLineAngle.round()}°',
                    };
                    final angleSummary =
                        '$angleLabel $primaryDisplay · $secondaryDisplay';
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: onClose,
                              borderRadius: BorderRadius.circular(11),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const ValueKey('pose_exercise_picker_btn'),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _showExercisePickerSheet(
                                    context,
                                    selected: exercise,
                                    onSelect: onSelectExercise,
                                  ),
                                  child: Container(
                                    height: 34,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${exercise.shortLabel} · ${config.cameraAngle.label}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: Colors.white70,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _VoiceCoachToggleButton(
                              voiceEnabledNotifier: voiceEnabledNotifier,
                              isSpeakingNotifier: isSpeakingNotifier,
                              onTap: onToggleVoice,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        transitionBuilder: (child, anim) =>
                                            ScaleTransition(
                                          scale: Tween<double>(
                                            begin: 0.86,
                                            end: 1.0,
                                          ).animate(anim),
                                          child: FadeTransition(
                                            opacity: anim,
                                            child: child,
                                          ),
                                        ),
                                        child: Text(
                                          exercise.isHoldBased
                                              ? metrics.formattedHoldTime
                                              : '${metrics.reps}',
                                          key: ValueKey<String>(
                                            exercise.isHoldBased
                                                ? 'hold_${metrics.formattedHoldTime}'
                                                : 'rep_${metrics.reps}',
                                          ),
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize:
                                                exercise.isHoldBased ? 36 : 44,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            height: 1.0,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        exercise.isHoldBased ? 'HOLD' : 'REPS',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF6EE7B7),
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _StagePill(stage: metrics.stage),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$angleSummary · ${metrics.fps.round()} FPS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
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

class _VoiceCoachToggleButton extends StatelessWidget {
  const _VoiceCoachToggleButton({
    required this.voiceEnabledNotifier,
    required this.isSpeakingNotifier,
    required this.onTap,
  });

  final ValueNotifier<bool> voiceEnabledNotifier;
  final ValueNotifier<bool> isSpeakingNotifier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: voiceEnabledNotifier,
      builder: (context, enabled, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: isSpeakingNotifier,
          builder: (context, speaking, _) {
            final activeSpeaking = enabled && speaking;
            return Tooltip(
              message: enabled ? 'Tắt giọng nói nhắc lỗi' : 'Bật giọng nói nhắc lỗi',
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: enabled
                        ? AppTheme.primary.withValues(alpha: 0.24)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: enabled
                          ? const Color(0xFF6EE7B7).withValues(alpha: 0.45)
                          : Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        enabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: enabled
                            ? const Color(0xFF6EE7B7)
                            : Colors.white54,
                        size: 18,
                      ),
                      if (activeSpeaking) ...[
                        const SizedBox(width: 5),
                        const _SpeakingWaveBars(),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SpeakingWaveBars extends StatefulWidget {
  const _SpeakingWaveBars();

  @override
  State<_SpeakingWaveBars> createState() => _SpeakingWaveBarsState();
}

class _SpeakingWaveBarsState extends State<_SpeakingWaveBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final h1 = 6.0 + 7.0 * t;
        final h2 = 12.0 - 6.0 * (t - 0.5).abs();
        final h3 = 6.0 + 7.0 * (1.0 - t);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _waveBar(h1),
            const SizedBox(width: 2),
            _waveBar(h2),
            const SizedBox(width: 2),
            _waveBar(h3),
          ],
        );
      },
    );
  }

  Widget _waveBar(double h) {
    return Container(
      width: 2.5,
      height: h.clamp(5.0, 14.0),
      decoration: BoxDecoration(
        color: const Color(0xFF6EE7B7),
        borderRadius: BorderRadius.circular(2),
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
        (PoseExerciseCatalog.isSevereFault(metrics.faultKey) ||
            metrics.formStatus == 'Cong tay' ||
            metrics.formStatus == 'Không gồng bụng');

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final Color textColor;
    final IconData iconData;

    if (isGood) {
      bgColor = const Color(0x2E23865B);
      borderColor = const Color(0xFF2BB673).withValues(alpha: 0.58);
      accentColor = const Color(0xFF6EE7B7);
      textColor = const Color(0xFFD1FAE5);
      iconData = Icons.check_circle_outline_rounded;
    } else if (isSevereError) {
      bgColor = const Color(0x33DC2626);
      borderColor = const Color(0xFFEF4444).withValues(alpha: 0.65);
      accentColor = const Color(0xFFFCA5A5);
      textColor = const Color(0xFFFEE2E2);
      iconData = Icons.error_outline_rounded;
    } else {
      bgColor = const Color(0x33D97706);
      borderColor = const Color(0xFFF59E0B).withValues(alpha: 0.65);
      accentColor = const Color(0xFFFCD34D);
      textColor = const Color(0xFFFEF3C7);
      iconData = Icons.info_outline_rounded;
    }

    final displayBadge = metrics.formStatus == 'Sẵn sàng nạp model AI'
        ? 'Tư thế đạt chuẩn'
        : metrics.formattedFormBadge;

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
              displayBadge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ],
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
              color: const Color(0xB8111827),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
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
                                  ? AppTheme.primary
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
                'Cần cấp quyền Camera để theo dõi bài tập',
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

// ── Bottom Sheet chọn 31 bài tập Camera (tìm kiếm không dấu + lọc nhóm) ───────

Future<void> _showExercisePickerSheet(
  BuildContext context, {
  required PoseExerciseType selected,
  required ValueChanged<PoseExerciseType> onSelect,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return _PoseExercisePickerSheet(
        selected: selected,
        onSelect: (type) {
          Navigator.of(sheetCtx).pop();
          onSelect(type);
        },
      );
    },
  );
}

class _PoseExercisePickerSheet extends StatefulWidget {
  const _PoseExercisePickerSheet({
    required this.selected,
    required this.onSelect,
  });

  final PoseExerciseType selected;
  final ValueChanged<PoseExerciseType> onSelect;

  @override
  State<_PoseExercisePickerSheet> createState() =>
      _PoseExercisePickerSheetState();
}

class _PoseExercisePickerSheetState extends State<_PoseExercisePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  PoseExerciseGroup? _activeGroup;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _foldVi(String input) {
    var s = input.toLowerCase();
    const groups = <String, String>{
      'a': 'àáạảãâầấậẩẫăằắặẳẵ',
      'e': 'èéẹẻẽêềếệểễ',
      'i': 'ìíịỉĩ',
      'o': 'òóọỏõôồốộổỗơờớợởỡ',
      'u': 'ùúụủũưừứựửữ',
      'y': 'ỳýỵỷỹ',
      'd': 'đ',
    };
    groups.forEach((ascii, chars) {
      for (var i = 0; i < chars.length; i++) {
        s = s.replaceAll(chars[i], ascii);
      }
    });
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final baseList = PoseExerciseCatalog.configsForGroup(_activeGroup);
    final foldedQuery = _foldVi(_query.trim());
    final filtered = foldedQuery.isEmpty
        ? baseList
        : baseList.where((cfg) {
            final hay = _foldVi(
              '${cfg.type.title} ${cfg.type.shortLabel} ${cfg.group.label} ${cfg.modeLabel}',
            );
            return hay.contains(foldedQuery);
          }).toList(growable: false);

    return FractionallySizedBox(
      heightFactor: 0.78,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xF50F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Color(0x33FFFFFF))),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Chọn bài tập (${PoseExerciseCatalog.allConfigs.length})',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Tìm bài tập (VD: dips, lunges, plank...)',
                  hintStyle: const TextStyle(color: Colors.white54),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Colors.white54,
                    size: 20,
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(
                            Icons.clear_rounded,
                            color: Colors.white54,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.08),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _PickerFilterChip(
                    label:
                        'Tất cả (${PoseExerciseCatalog.countForGroup(null)})',
                    selected: _activeGroup == null,
                    onTap: () => setState(() => _activeGroup = null),
                  ),
                  for (final g in PoseExerciseGroup.values) ...[
                    const SizedBox(width: 6),
                    _PickerFilterChip(
                      label:
                          '${g.label} (${PoseExerciseCatalog.countForGroup(g)})',
                      selected: _activeGroup == g,
                      onTap: () => setState(() => _activeGroup = g),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Không tìm thấy bài tập phù hợp',
                        style: TextStyle(color: Colors.white60, fontSize: 14),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (context, idx) {
                        final cfg = filtered[idx];
                        final isSelected = cfg.type == widget.selected;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => widget.onSelect(cfg.type),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppTheme.primary.withValues(alpha: 0.24)
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF6EE7B7)
                                    : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cfg.type.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${cfg.group.label} · ${cfg.cameraAngle.label}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.white60,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    cfg.modeLabel,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF6EE7B7),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerFilterChip extends StatelessWidget {
  const _PickerFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected
                ? const Color(0xFF6EE7B7)
                : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Colors.white70,
          ),
        ),
      ),
    );
  }
}
