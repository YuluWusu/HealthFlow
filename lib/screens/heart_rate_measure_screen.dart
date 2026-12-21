import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemUiOverlayStyle;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../models/health_metric.dart';
import '../theme/app_theme.dart';
import '../utils/health_assessor.dart';
import '../utils/ppg_analyzer.dart';
import 'breathing_screen.dart';

enum _Phase { intro, measuring, done, failed }

/// Đo nhịp tim bằng camera: đặt ngón tay lên camera sau và đèn flash, mỗi nhịp
/// tim làm độ sáng đầu ngón dao động nhẹ (PPG). Hiển thị sóng mạch trực tiếp,
/// nhịp tim và ước lượng biến thiên nhịp tim (HRV).
///
/// Đây KHÔNG phải điện tâm đồ (ECG) và không phải thiết bị y tế.
class HeartRateMeasureScreen extends StatefulWidget {
  const HeartRateMeasureScreen({super.key});

  @override
  State<HeartRateMeasureScreen> createState() => _HeartRateMeasureScreenState();
}

class _HeartRateMeasureScreenState extends State<HeartRateMeasureScreen>
    with WidgetsBindingObserver {
  static const int _durationMs = 30000;
  static const int _warmUpMs = 2000;

  _Phase _phase = _Phase.intro;
  CameraController? _camera;
  bool _torchOk = true;
  String? _error;

  final List<PpgSample> _samples = [];
  final ValueNotifier<int> _frame = ValueNotifier(0);
  bool _finger = false;
  bool _finishing = false;
  int? _startMs;
  int _lastFingerMs = 0;
  int _lastPaintMs = 0;
  double? _signalQuality;
  int _checkedAt = 0;
  double _progress = 0;
  PpgResult? _result;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Rời app giữa chừng: dừng đo, tắt đèn flash.
    if (state != AppLifecycleState.resumed && _phase == _Phase.measuring) {
      _abort('Phiên đo bị gián đoạn vì bạn rời khỏi ứng dụng. Hãy đo lại.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopCamera();
    _frame.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // Camera
  // ---------------------------------------------------------------------

  Future<void> _start() async {
    _samples.clear();
    _signalQuality = null;
    _checkedAt = 0;
    _finishing = false;
    _finger = false;
    _startMs = null;
    _progress = 0;
    _result = null;
    setState(() {
      _phase = _Phase.measuring;
      _error = null;
      _torchOk = true;
    });

    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('Thiết bị không có camera.');
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        back,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup:
            Platform.isAndroid ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888,
      );
      _camera = controller;
      await controller.initialize();
      if (!mounted) {
        await _stopCamera();
        return;
      }
      try {
        await controller.setFlashMode(FlashMode.torch);
      } catch (_) {
        _torchOk = false;
      }
      await controller.startImageStream(_onImage);
      if (mounted) setState(() {});
    } on CameraException catch (e) {
      await _stopCamera();
      _abort(e.code.startsWith('CameraAccess')
          ? 'Ứng dụng chưa có quyền dùng camera. Hãy cấp quyền trong Cài đặt rồi thử lại.'
          : 'Không mở được camera (${e.description ?? e.code}).');
    } catch (e) {
      await _stopCamera();
      _abort('Không mở được camera: $e');
    }
  }

  Future<void> _stopCamera() async {
    final controller = _camera;
    _camera = null;
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) await controller.stopImageStream();
    } catch (_) {}
    try {
      await controller.setFlashMode(FlashMode.off);
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  void _abort(String message) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.failed;
      _error = message;
    });
  }

  /// Đọc một khung hình: tín hiệu (độ sáng đã đảo dấu) và có ngón tay hay không.
  ///
  /// Ngón tay che kín camera dưới đèn flash làm ảnh đỏ và sáng: kênh V (Android)
  /// hoặc R (iOS) cao. Có máu nhiều hơn thì ánh sáng đi qua ít hơn nên đảo dấu để
  /// đỉnh sóng ứng với đỉnh tâm thu.
  ({double signal, bool finger})? _read(CameraImage image) {
    if (image.planes.isEmpty) return null;
    final w = image.width;
    final h = image.height;

    if (image.format.group == ImageFormatGroup.bgra8888) {
      final plane = image.planes[0];
      final bytes = plane.bytes;
      final stride = plane.bytesPerRow;
      var r = 0.0;
      var g = 0.0;
      var n = 0;
      for (var y = h ~/ 4; y < h * 3 ~/ 4; y += 4) {
        for (var x = w ~/ 4; x < w * 3 ~/ 4; x += 4) {
          final i = y * stride + x * 4;
          if (i + 2 >= bytes.length) continue;
          g += bytes[i + 1];
          r += bytes[i + 2];
          n++;
        }
      }
      if (n == 0) return null;
      r /= n;
      g /= n;
      return (signal: -r, finger: r >= 150 && g < r * 0.65);
    }

    final yPlane = image.planes[0];
    final yBytes = yPlane.bytes;
    final yStride = yPlane.bytesPerRow;
    var ySum = 0.0;
    var n = 0;
    for (var y = h ~/ 4; y < h * 3 ~/ 4; y += 4) {
      for (var x = w ~/ 4; x < w * 3 ~/ 4; x += 4) {
        final i = y * yStride + x;
        if (i >= yBytes.length) continue;
        ySum += yBytes[i];
        n++;
      }
    }
    if (n == 0) return null;
    final meanY = ySum / n;

    var meanV = 128.0;
    if (image.planes.length >= 3) {
      final vPlane = image.planes[2];
      final step = (vPlane.bytesPerPixel ?? 1) * 8;
      var vSum = 0.0;
      var count = 0;
      for (var i = 0; i < vPlane.bytes.length; i += step) {
        vSum += vPlane.bytes[i];
        count++;
      }
      if (count > 0) meanV = vSum / count;
    }
    return (signal: -meanY, finger: meanY >= 35 && meanV >= 150);
  }

  void _onImage(CameraImage image) {
    if (_finishing || _phase != _Phase.measuring) return;
    final reading = _read(image);
    if (reading == null) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (!reading.finger) {
      _finger = false;
      _signalQuality = null;
      // Mất ngón tay hơn 1,2 giây thì làm lại từ đầu để dữ liệu không bị đứt đoạn.
      if (_startMs != null && nowMs - _lastFingerMs > 1200) {
        _samples.clear();
        _checkedAt = 0;
        _startMs = null;
        _progress = 0;
      }
      _frame.value++;
      return;
    }

    _finger = true;
    _lastFingerMs = nowMs;
    _startMs ??= nowMs;
    final t = nowMs - _startMs!;
    _samples.add(PpgSample(t, reading.signal));
    _progress = (t / _durationMs).clamp(0.0, 1.0).toDouble();

    if (t >= _warmUpMs + 8100 && t - _checkedAt >= 1000) {
      _checkedAt = t;
      final window = _samples
          .where((s) => s.timeMs >= _warmUpMs && s.timeMs >= t - 10000)
          .toList();
      _signalQuality = PpgAnalyzer.analyze(window)?.quality ?? 0;
    }
    if (_progress >= 1) {
      _finish();
      return;
    }
    if (nowMs - _lastPaintMs >= 66) {
      _lastPaintMs = nowMs;
      _frame.value++;
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await _stopCamera();
    // Bỏ vài giây đầu: camera còn đang tự chỉnh phơi sáng.
    final usable = [for (final s in _samples) if (s.timeMs >= _warmUpMs) s];
    final result = PpgAnalyzer.analyze(usable);
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _result = result;
      if (result != null && result.isReliable) {
        _phase = _Phase.done;
      } else {
        _phase = _Phase.failed;
        _error = 'Tín hiệu chưa đủ rõ để đo chính xác. Hãy đặt ngón tay nhẹ nhàng, '
            'che kín cả camera và đèn flash, giữ yên tay rồi đo lại.';
      }
    });
  }

  Future<void> _save() async {
    final r = _result;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (r == null || user == null || _saving) return;
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);

    final now = DateTime.now();
    final hrv = r.hrvReliable ? ' · HRV ${r.rmssd!.round()} ms' : '';
    await app.health.addMetric(
      HealthMetric(
        id: 'metric-${HealthMetricType.heartRate.storeName}-${now.microsecondsSinceEpoch}',
        userId: user.id,
        type: HealthMetricType.heartRate,
        value: r.bpm.toDouble(),
        recordedAt: now,
        note: 'Đo bằng camera (PPG)$hrv',
      ),
      heightCm: user.heightCm,
    );
    messenger.showSnackBar(
      SnackBar(content: Text('Đã lưu nhịp tim ${r.bpm} bpm')),
    );
    navigator.pop();
  }

  // ---------------------------------------------------------------------
  // Giao diện
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A1F2B), Color(0xFF14080D)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          elevation: 0,
          title: const Text(
            'Đo nhịp tim',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: switch (_phase) {
              _Phase.intro => _buildIntro(),
              _Phase.measuring => _buildMeasuring(),
              _Phase.done => _buildDone(),
              _Phase.failed => _buildFailed(),
            },
          ),
        ),
      ),
    );
  }

  Widget _step(int n, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppTheme.pink,
            child: Text('$n',
                style: const TextStyle(
                    color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: Colors.white, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback? onTap, {IconData? icon}) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon ?? Icons.favorite_rounded),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.pink,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return ListView(
      children: [
        const SizedBox(height: 12),
        const Center(child: _PulsingHeart()),
        const SizedBox(height: 24),
        const Text(
          'Đo nhịp tim bằng camera',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        _step(1, 'Ngồi yên, thả lỏng tay và hít thở bình thường.'),
        _step(2, 'Đặt nhẹ đầu ngón tay che kín camera sau VÀ đèn flash. Đừng ấn mạnh.'),
        _step(3, 'Giữ yên khoảng 30 giây cho đến khi đo xong.'),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            'Phương pháp quang thể tích (PPG) cho kết quả tham khảo, không phải '
            'điện tâm đồ (ECG) và không thay thế thiết bị y tế. Nếu bạn thấy đau '
            'ngực, khó thở hay chóng mặt, hãy gọi cấp cứu thay vì tự đo.',
            style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
          ),
        ),
        const SizedBox(height: 20),
        _primaryButton('Bắt đầu đo', _start),
      ],
    );
  }

  Widget _buildMeasuring() {
    return ValueListenableBuilder<int>(
      valueListenable: _frame,
      builder: (context, _, _) {
        final quality = _signalQuality;
        final label = !_finger
            ? 'Chưa nhận ngón tay'
            : quality == null
            ? 'Đang thu tín hiệu'
            : quality >= .8
            ? 'Tín hiệu tốt'
            : quality >= .5
            ? 'Tín hiệu khá'
            : 'Tín hiệu yếu · Giữ yên, không ấn mạnh';
        final remaining = ((1 - _progress) * _durationMs / 1000).ceil();
        final hint = !_finger
            ? 'Đặt nhẹ ngón tay che kín camera sau và đèn flash'
            : 'Giữ yên… còn ${remaining}s';
        return ListView(
          children: [
            const SizedBox(height: 12),
            SizedBox(
              width: 210,
              height: 210,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 210,
                    height: 210,
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 10,
                      color: AppTheme.pink,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _finger ? Icons.favorite_rounded : Icons.touch_app_rounded,
                        color: AppTheme.pink,
                        size: 44,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _finger ? '${(_progress * 100).round()}%' : '--',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            if (!_torchOk)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Máy không bật được đèn flash nên kết quả có thể kém chính xác. '
                  'Hãy đo ở nơi đủ sáng.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.orange, fontSize: 12.5),
                ),
              ),
            const SizedBox(height: 18),
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(18),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CustomPaint(
                  painter: _WavePainter(_samples, active: _finger),
                ),
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              semanticsLabel: label,
              value: !_finger ? 0 : quality,
              backgroundColor: Colors.white12,
              color: (quality ?? 0) >= .8
                  ? Colors.greenAccent
                  : (quality ?? 0) >= .5
                  ? Colors.amber
                  : Colors.orangeAccent,
              minHeight: 7,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () async {
                await _stopCamera();
                if (mounted) setState(() => _phase = _Phase.intro);
              },
              child: const Text('Hủy', style: TextStyle(color: Colors.white70)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDone() {
    final r = _result!;
    final status = HealthAssessor.heartRate(r.bpm.toDouble());
    final color = switch (status.level) {
      HealthLevel.normal => const Color(0xFF5BE3A0),
      HealthLevel.caution => AppTheme.orange,
      HealthLevel.alert => const Color(0xFFFF7A7A),
      HealthLevel.unknown => Colors.white54,
    };

    String? stress;
    var suggestBreathing = r.bpm > 90;
    if (r.hrvReliable) {
      final v = r.rmssd!;
      if (v < 20) {
        stress = 'HRV thấp: cơ thể có thể đang căng thẳng hoặc mệt.';
        suggestBreathing = true;
      } else if (v < 50) {
        stress = 'HRV trung bình.';
      } else {
        stress = 'HRV tốt: cơ thể đang khá thư giãn.';
      }
    }
    final quality = r.quality >= 0.8 ? 'Tốt' : 'Khá';

    return ListView(
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 6),
              color: Colors.white.withValues(alpha: 0.06),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${r.bpm}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 60,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                ),
                const Text('bpm', style: TextStyle(color: Colors.white70, fontSize: 16)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Nhịp tim lúc nghỉ: ${status.label}',
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _InfoRow(label: 'Độ tin cậy', value: quality),
        _InfoRow(label: 'Số nhịp ghi nhận', value: '${r.beatCount}'),
        if (r.hrvReliable)
          _InfoRow(label: 'HRV (RMSSD, ước lượng)', value: '${r.rmssd!.round()} ms'),
        if (stress != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(stress,
                style: const TextStyle(color: Colors.white, height: 1.4)),
          ),
        const SizedBox(height: 8),
        const Text(
          'Kết quả tham khảo từ camera điện thoại, không phải ECG hay thiết bị y tế.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 20),
        _primaryButton(
          _saving ? 'Đang lưu…' : 'Lưu vào chỉ số nhịp tim',
          _saving ? null : _save,
          icon: Icons.save_alt_rounded,
        ),
        const SizedBox(height: 10),
        if (suggestBreathing)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
              ),
              icon: const Icon(Icons.self_improvement_rounded),
              label: const Text('Thở thư giãn để hạ nhịp tim'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white38),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        TextButton(
          onPressed: () => setState(() => _phase = _Phase.intro),
          child: const Text('Đo lại', style: TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }

  Widget _buildFailed() {
    return Column(
      children: [
        const Spacer(),
        const Icon(Icons.error_outline_rounded, color: AppTheme.orange, size: 56),
        const SizedBox(height: 16),
        Text(
          _error ?? 'Không đo được.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45),
        ),
        const Spacer(),
        _primaryButton('Thử lại', () => setState(() => _phase = _Phase.intro),
            icon: Icons.refresh_rounded),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white70)),
          ),
          Text(value,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _PulsingHeart extends StatefulWidget {
  const _PulsingHeart();

  @override
  State<_PulsingHeart> createState() => _PulsingHeartState();
}

class _PulsingHeartState extends State<_PulsingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween<double>(begin: 0.88, end: 1.08).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: Container(
        width: 110,
        height: 110,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.pink.withValues(alpha: 0.2),
        ),
        child: const Icon(Icons.favorite_rounded, color: AppTheme.pink, size: 60),
      ),
    );
  }
}

/// Vẽ sóng mạch đã lọc từ vài giây gần nhất.
class _WavePainter extends CustomPainter {
  _WavePainter(this.samples, {required this.active});

  final List<PpgSample> samples;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final grid = Paint()
      ..color = Colors.white10
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), grid);

    if (!active || samples.length < 40) return;

    // 7 giây gần nhất (lọc cần đủ dữ liệu hai bên), chỉ vẽ phần cuối.
    final lastT = samples.last.timeMs;
    final recent = [for (final s in samples) if (s.timeMs >= lastT - 7000) s];
    final wave = PpgAnalyzer.liveWave(recent);
    if (wave.length < 30) return;
    final shown = wave.length > 150 ? wave.sublist(wave.length - 150) : wave;

    var peak = 1e-6;
    for (final v in shown) {
      if (v.abs() > peak) peak = v.abs();
    }
    final path = Path();
    for (var i = 0; i < shown.length; i++) {
      final x = i / (shown.length - 1) * size.width;
      final y = mid - (shown[i] / peak) * (size.height * 0.4);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.pink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) => true;
}
