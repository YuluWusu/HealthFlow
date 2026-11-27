import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemUiOverlayStyle;

import '../theme/app_theme.dart';

/// Một giai đoạn của nhịp thở: nhãn, số giây, cỡ vòng tròn đầu và cuối giai đoạn.
class _BreathPhase {
  const _BreathPhase(this.label, this.seconds, this.from, this.to);

  final String label;
  final int seconds;
  final double from;
  final double to;
}

class _BreathPattern {
  const _BreathPattern(this.name, this.description, this.phases);

  final String name;
  final String description;
  final List<_BreathPhase> phases;

  int get cycleSeconds => phases.fold(0, (sum, p) => sum + p.seconds);

  /// Giai đoạn đang diễn ra tại giây [t] của chu kỳ.
  ({int index, _BreathPhase phase, double frac, double scale}) at(double t) {
    var start = 0.0;
    for (var i = 0; i < phases.length; i++) {
      final p = phases[i];
      if (t < start + p.seconds || i == phases.length - 1) {
        final frac = ((t - start) / p.seconds).clamp(0.0, 1.0).toDouble();
        final eased = Curves.easeInOut.transform(frac);
        return (
          index: i,
          phase: p,
          frac: frac,
          scale: p.from + (p.to - p.from) * eased,
        );
      }
      start += p.seconds;
    }
    throw StateError('Nhịp thở không có giai đoạn nào.');
  }
}

const List<_BreathPattern> _patterns = [
  _BreathPattern('Thư giãn 4-6', 'Thở ra dài hơn hít vào, dịu nhịp tim nhanh nhất.', [
    _BreathPhase('Hít vào', 4, 0.5, 1.0),
    _BreathPhase('Thở ra', 6, 1.0, 0.5),
  ]),
  _BreathPattern('4-7-8 dễ ngủ', 'Giữ hơi lâu, hợp để chuẩn bị đi ngủ.', [
    _BreathPhase('Hít vào', 4, 0.5, 1.0),
    _BreathPhase('Giữ hơi', 7, 1.0, 1.0),
    _BreathPhase('Thở ra', 8, 1.0, 0.5),
  ]),
  _BreathPattern('Thở hộp 4-4-4-4', 'Đều và tập trung, hợp khi cần bình tĩnh trước việc căng thẳng.', [
    _BreathPhase('Hít vào', 4, 0.5, 1.0),
    _BreathPhase('Giữ hơi', 4, 1.0, 1.0),
    _BreathPhase('Thở ra', 4, 1.0, 0.5),
    _BreathPhase('Nghỉ', 4, 0.5, 0.5),
  ]),
];

/// Bài thở thư giãn có hướng dẫn bằng hình động và rung nhẹ mỗi lần đổi nhịp.
class BreathingScreen extends StatefulWidget {
  const BreathingScreen({super.key});

  @override
  State<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends State<BreathingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final Stopwatch _watch = Stopwatch();

  _BreathPattern _pattern = _patterns.first;
  int _minutes = 3;
  bool _running = false;
  bool _finished = false;
  int _lastPhase = -1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: _pattern.cycleSeconds),
    )..addListener(_onTick);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!_running) return;
    final info = _pattern.at(_controller.value * _pattern.cycleSeconds);
    if (info.index != _lastPhase) {
      _lastPhase = info.index;
      HapticFeedback.selectionClick();
    }
    if (_watch.elapsed >= Duration(minutes: _minutes)) {
      _stop(finished: true);
    }
  }

  void _start() {
    _controller.duration = Duration(seconds: _pattern.cycleSeconds);
    _watch
      ..reset()
      ..start();
    _lastPhase = -1;
    setState(() {
      _running = true;
      _finished = false;
    });
    _controller.repeat();
  }

  void _stop({bool finished = false}) {
    _controller.stop();
    _controller.value = 0;
    _watch.stop();
    if (finished) HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _running = false;
      _finished = finished;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final startStopButton = SizedBox(
      width: double.infinity,
      height: isLandscape ? 46 : 52,
      child: ElevatedButton.icon(
        onPressed: _running ? () => _stop() : _start,
        icon: Icon(
          _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
        ),
        label: Text(
          _running ? 'Dừng' : (_finished ? 'Thở lại' : 'Bắt đầu'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _running ? Colors.white24 : AppTheme.blue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16405F), Color(0xFF081A2A)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: isLandscape
            ? null
            : AppBar(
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
                  'Thở thư giãn',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
        body: SafeArea(
          child: isLandscape
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Quay lại',
                                  onPressed: () =>
                                      Navigator.of(context).maybePop(),
                                  icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                const Expanded(
                                  child: Text(
                                    'Thở thư giãn',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: _buildCircle(compact: true),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 5,
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_finished)
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 12),
                                    child: Text(
                                      'Hoàn thành! Hãy để ý cơ thể bạn đã dịu hơn chưa. '
                                      'Bạn có thể đo lại nhịp tim để so sánh.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                if (!_running) ...[
                                  _buildPatternPicker(),
                                  const SizedBox(height: 10),
                                  _buildDurationPicker(),
                                  const SizedBox(height: 14),
                                ],
                                startStopButton,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      Expanded(child: Center(child: _buildCircle())),
                      if (_finished)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Hoàn thành! Hãy để ý cơ thể bạn đã dịu hơn chưa. '
                            'Bạn có thể đo lại nhịp tim để so sánh.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(color: Colors.white, height: 1.4),
                          ),
                        ),
                      if (!_running) ...[
                        _buildPatternPicker(),
                        const SizedBox(height: 12),
                        _buildDurationPicker(),
                        const SizedBox(height: 16),
                      ],
                      startStopButton,
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildCircle({bool compact = false}) {
    final boxDim = compact ? 200.0 : 290.0;
    final minCircle = compact ? 90.0 : 120.0;
    final rangeCircle = compact ? 95.0 : 160.0;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final running = _running;
        final info = running
            ? _pattern.at(_controller.value * _pattern.cycleSeconds)
            : null;
        final scale = info?.scale ?? 0.6;
        final size = minCircle + rangeCircle * scale;
        final remain = info == null
            ? 0
            : (info.phase.seconds * (1 - info.frac)).ceil();
        final leftTotal = running
            ? (Duration(minutes: _minutes) - _watch.elapsed)
                .inSeconds
                .clamp(0, _minutes * 60)
            : _minutes * 60;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: boxDim,
              height: boxDim,
              child: Center(
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppTheme.blue.withValues(alpha: 0.9),
                        AppTheme.blue.withValues(alpha: 0.25),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.blue.withValues(alpha: 0.45),
                        blurRadius: 40 * scale,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    running ? '${info!.phase.label}\n$remain' : 'Sẵn sàng',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              running
                  ? 'Còn ${leftTotal ~/ 60}:${(leftTotal % 60).toString().padLeft(2, '0')}'
                  : _pattern.description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPatternPicker() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final p in _patterns)
          ChoiceChip(
            label: Text(p.name),
            selected: identical(p, _pattern),
            onSelected: (_) => setState(() => _pattern = p),
            selectedColor: AppTheme.blue,
            backgroundColor: Colors.white.withValues(alpha: 0.92),
            checkmarkColor: Colors.white,
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: identical(p, _pattern) ? Colors.white : AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }

  Widget _buildDurationPicker() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final m in const [1, 3, 5])
          ChoiceChip(
            label: Text('$m phút'),
            selected: _minutes == m,
            onSelected: (_) => setState(() => _minutes = m),
            selectedColor: AppTheme.blue,
            backgroundColor: Colors.white.withValues(alpha: 0.92),
            checkmarkColor: Colors.white,
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: _minutes == m ? Colors.white : AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}
