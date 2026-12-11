import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/pose_metrics.dart';
import '../models/pose_telemetry_response.dart';
import '../services/web_pose_client.dart';
import '../widgets/pose_set_report_sheet.dart';
import '../widgets/pose_telemetry_panel.dart';
import '../widgets/web_pose_skeleton_painter.dart';

/// Giao diện Flutter Web: quay Camera hoặc chọn video → gửi sang Colab FastAPI →
/// playback khung xương + PoseTelemetryPanel + PoseSetReportSheet (RAG).
class WebPoseScreen extends StatefulWidget {
  WebPoseScreen({
    super.key,
    ColabPoseClient? client,
    this.initialServerUrl = '',
  }) : client = client ?? ColabPoseClient();

  final ColabPoseClient client;
  final String initialServerUrl;

  @override
  State<WebPoseScreen> createState() => _WebPoseScreenState();
}

class _WebPoseScreenState extends State<WebPoseScreen> {
  static const List<(String, String)> _exerciseOptions = <(String, String)>[
    ('pushups', 'Hít đất (Push-up)'),
    ('squat', 'Squat'),
    ('front_lever', 'Front Lever'),
  ];

  static const List<String> _modelOptions = <String>[
    'mediapipe_lite',
    'mediapipe_heavy',
    'yolov8',
    'yolo26',
  ];

  late final TextEditingController _urlController;
  late final ValueNotifier<PoseTelemetryResponse> _telemetryNotifier;
  late final ValueNotifier<bool> _telemetryExpandedNotifier;

  String _exerciseId = 'pushups';
  String _modelName = 'mediapipe_lite';

  CameraController? _cameraController;
  bool _cameraOpen = false;
  bool _recording = false;

  Uint8List? _pendingBytes;
  String? _pendingFilename;
  String? _statusNote;
  bool _checkingHealth = false;
  bool? _healthOk;
  bool _analyzing = false;

  ColabAnalysisResult? _result;
  int _playbackIdx = 0;
  bool _isPlaying = false;
  Timer? _playTimer;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialServerUrl);
    _telemetryNotifier = ValueNotifier<PoseTelemetryResponse>(
      PoseTelemetryResponse.initial(PoseExerciseType.pushup),
    );
    _telemetryExpandedNotifier = ValueNotifier<bool>(true);
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    unawaited(_disposeCamera());
    _urlController.dispose();
    _telemetryNotifier.dispose();
    _telemetryExpandedNotifier.dispose();
    super.dispose();
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  Future<void> _checkHealth() async {
    setState(() {
      _checkingHealth = true;
      _healthOk = null;
      _statusNote = 'Đang kiểm tra kết nối Colab...';
    });
    try {
      final models = await widget.client.checkHealth(_urlController.text);
      if (!mounted) return;
      setState(() {
        _healthOk = true;
        _statusNote = 'Colab sẵn sàng (${models.join(', ')})';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _healthOk = false;
        _statusNote = 'Không kết nối được Colab: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _checkingHealth = false);
      }
    }
  }

  Future<void> _toggleWebCamera() async {
    if (_cameraOpen) {
      await _disposeCamera();
      if (mounted) {
        setState(() {
          _cameraOpen = false;
          _recording = false;
        });
      }
      return;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _statusNote = 'Không tìm thấy camera trên trình duyệt.');
        }
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraOpen = true;
        _statusNote = 'Camera Web đã sẵn sàng — bấm "Bắt đầu quay".';
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _statusNote =
              'Lỗi mở camera (cần chạy ở localhost hoặc HTTPS): $e',
        );
      }
    }
  }

  Future<void> _toggleRecording() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (!_recording) {
      try {
        await controller.startVideoRecording();
        if (mounted) {
          setState(() {
            _recording = true;
            _statusNote = 'Đang quay video... Bấm "Dừng quay" khi xong.';
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _statusNote = 'Không thể bắt đầu quay: $e');
        }
      }
      return;
    }

    try {
      final file = await controller.stopVideoRecording();
      final bytes = await file.readAsBytes();
      final name = file.name.isEmpty ? 'web_recording.webm' : file.name;
      if (!mounted) return;
      setState(() {
        _recording = false;
        _pendingBytes = bytes;
        _pendingFilename = name;
        _statusNote =
            'Đã quay $name (${(bytes.lengthInBytes / 1024).round()} KB). Bấm "Gửi Colab phân tích".';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _recording = false;
          _statusNote = 'Lỗi dừng quay: $e';
        });
      }
    }
  }

  Future<void> _pickVideoFile() async {
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingBytes = bytes;
        _pendingFilename = picked.name;
        _statusNote =
            'Đã chọn ${picked.name} (${(bytes.lengthInBytes / 1024).round()} KB). Bấm "Gửi Colab phân tích".';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _statusNote = 'Không đọc được file video: $e');
      }
    }
  }

  Future<void> _sendToColab() async {
    final bytes = _pendingBytes;
    final filename = _pendingFilename;
    if (bytes == null || filename == null) return;

    _stopPlaybackTimer();
    setState(() {
      _analyzing = true;
      _statusNote = 'Đang gửi video sang Colab ($_modelName)...';
    });

    try {
      final res = await widget.client.analyzeVideo(
        baseUrl: _urlController.text,
        videoBytes: bytes,
        filename: filename,
        exerciseId: _exerciseId,
        modelName: _modelName,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _playbackIdx = 0;
        _statusNote =
            'Hoàn tất: ${res.framesProcessed} frames · ${res.fps.toStringAsFixed(1)} FPS · '
            'Detect ${(res.detectionRate * 100).toStringAsFixed(1)}% · Jitter ${res.meanJitter.toStringAsFixed(4)}';
      });
      if (res.playbackFrames.isNotEmpty) {
        _telemetryNotifier.value = res.playbackFrames.first.telemetry;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _statusNote = 'Phân tích thất bại: $e');
    } finally {
      if (mounted) {
        setState(() => _analyzing = false);
      }
    }
  }

  void _seekFrame(int idx) {
    final frames = _result?.playbackFrames;
    if (frames == null || frames.isEmpty) return;
    final safeIdx = idx.clamp(0, frames.length - 1);
    setState(() => _playbackIdx = safeIdx);
    _telemetryNotifier.value = frames[safeIdx].telemetry;
  }

  void _togglePlayback() {
    final frames = _result?.playbackFrames;
    if (frames == null || frames.length < 2) return;
    if (_isPlaying) {
      _stopPlaybackTimer();
      return;
    }
    setState(() => _isPlaying = true);
    _playTimer = Timer.periodic(const Duration(milliseconds: 140), (_) {
      if (!mounted) return;
      final next = (_playbackIdx + 1) % frames.length;
      _seekFrame(next);
    });
  }

  void _stopPlaybackTimer() {
    _playTimer?.cancel();
    _playTimer = null;
    if (mounted && _isPlaying) {
      setState(() => _isPlaying = false);
    }
  }

  Future<void> _openSetReport() async {
    final res = _result;
    if (res == null) return;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PoseSetReportSheet(
        initialReport: res.setReport,
        onSaveWorkout: () async {},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: const Color(0xFF070B12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Text(
          'HealthFlow Pose · Web ↔ Colab',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: _openSetReport,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                ),
                icon: const Icon(Icons.analytics_rounded, size: 18),
                label: const Text('Báo cáo chi tiết'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 6, child: _buildLeftWorkspace()),
                    const SizedBox(width: 12),
                    Expanded(flex: 5, child: _buildRightTelemetry()),
                  ],
                )
              : ListView(
                  children: [
                    _buildLeftWorkspace(),
                    const SizedBox(height: 12),
                    _buildRightTelemetry(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildLeftWorkspace() {
    final frames = _result?.playbackFrames ?? const <ColabPlaybackFrame>[];
    final currentFrame = frames.isNotEmpty
        ? frames[_playbackIdx.clamp(0, frames.length - 1)]
        : null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildConnectionBar(),
          const SizedBox(height: 10),
          _buildCaptureControls(),
          if (_statusNote != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusNote!,
              style: TextStyle(
                fontSize: 12,
                color: _healthOk == false
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFF93C5FD),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _buildViewport(currentFrame),
          if (frames.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  onPressed: _togglePlayback,
                  icon: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _playbackIdx.toDouble(),
                    min: 0,
                    max: (frames.length - 1).toDouble().clamp(0.0, 9999.0),
                    divisions: frames.length > 1 ? frames.length - 1 : null,
                    onChanged: (v) => _seekFrame(v.round()),
                  ),
                ),
                Text(
                  'Frame ${currentFrame?.frameIndex ?? 0}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConnectionBar() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          child: TextField(
            controller: _urlController,
            style: const TextStyle(color: Colors.white, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Colab Tunnel URL',
              hintText: 'https://xxx.trycloudflare.com',
              labelStyle: const TextStyle(color: Colors.white70),
              hintStyle: const TextStyle(color: Colors.white38),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        OutlinedButton(
          onPressed: _checkingHealth ? null : _checkHealth,
          child: Text(_checkingHealth ? 'Đang check...' : 'Kiểm tra'),
        ),
        DropdownButton<String>(
          value: _modelName,
          dropdownColor: const Color(0xFF1E293B),
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          items: [
            for (final m in _modelOptions)
              DropdownMenuItem(value: m, child: Text(m)),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _modelName = v);
          },
        ),
        DropdownButton<String>(
          value: _exerciseId,
          dropdownColor: const Color(0xFF1E293B),
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          items: [
            for (final (id, label) in _exerciseOptions)
              DropdownMenuItem(value: id, child: Text(label)),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _exerciseId = v);
          },
        ),
      ],
    );
  }

  Widget _buildCaptureControls() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _analyzing ? null : _toggleWebCamera,
          icon: Icon(_cameraOpen ? Icons.videocam_off : Icons.videocam),
          label: Text(_cameraOpen ? 'Đóng Camera' : 'Mở Camera Web'),
        ),
        if (_cameraOpen)
          FilledButton.icon(
            onPressed: _analyzing ? null : _toggleRecording,
            style: FilledButton.styleFrom(
              backgroundColor: _recording
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF0EA5E9),
            ),
            icon: Icon(_recording ? Icons.stop : Icons.fiber_manual_record),
            label: Text(_recording ? 'Dừng quay' : 'Bắt đầu quay'),
          ),
        OutlinedButton.icon(
          onPressed: _analyzing ? null : _pickVideoFile,
          icon: const Icon(Icons.video_file_rounded),
          label: const Text('Chọn file .mp4/.webm'),
        ),
        FilledButton.icon(
          onPressed: (_pendingBytes == null || _analyzing) ? null : _sendToColab,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
          ),
          icon: _analyzing
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.cloud_upload_rounded),
          label: Text(_analyzing ? 'Đang xử lý...' : 'Gửi Colab phân tích'),
        ),
      ],
    );
  }

  Widget _buildViewport(ColabPlaybackFrame? currentFrame) {
    if (_cameraOpen && _cameraController != null && _cameraController!.value.isInitialized) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CameraPreview(_cameraController!),
        ),
      );
    }

    if (currentFrame != null) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                currentFrame.jpegBytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
              CustomPaint(
                painter: WebPoseSkeletonPainter(frame: currentFrame),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 260,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        'Mở Camera Web để quay hoặc chọn file video rồi bấm "Gửi Colab phân tích".',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white54, fontSize: 13),
      ),
    );
  }

  Widget _buildRightTelemetry() {
    return SingleChildScrollView(
      child: PoseTelemetryPanel(
        telemetryListenable: _telemetryNotifier,
        expandedListenable: _telemetryExpandedNotifier,
        onToggleExpanded: () {
          _telemetryExpandedNotifier.value = !_telemetryExpandedNotifier.value;
        },
      ),
    );
  }
}
