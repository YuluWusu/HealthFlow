import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/pose_metrics.dart';

/// Kết quả chấm điểm tư thế trả về từ bộ đánh giá Form (Rule-based hoặc TFLite).
@immutable
class FormFeedback {
  final String status;
  final bool isGoodForm;
  final double confidence;

  const FormFeedback({
    required this.status,
    required this.isGoodForm,
    required this.confidence,
  });
}

/// Giao diện trừu tượng để cắm mô hình AI chấm Form (`TfliteFrontLeverEvaluator`)
/// mà không cần chỉnh sửa tầng giao diện hay `PoseAnalyzer`.
abstract class FormEvaluator {
  FormFeedback evaluate(PoseExerciseType type, List<double> features12);

  void reset();

  Future<void> close();
}

/// Bộ đánh giá mặc định dùng cho Push-up hoặc khi chưa kích hoạt model TFLite.
class PlaceholderFormEvaluator implements FormEvaluator {
  const PlaceholderFormEvaluator();

  @override
  FormFeedback evaluate(PoseExerciseType type, List<double> features12) {
    return const FormFeedback(
      status: 'Sẵn sàng nạp model AI',
      isGoodForm: true,
      confidence: 1.0,
    );
  }

  @override
  void reset() {}

  @override
  Future<void> close() async {}
}

/// Bộ đánh giá tư thế Front Lever chạy TFLite trực tiếp trên thiết bị (`front_lever_form.tflite`):
/// - Đầu vào: `[1, 12]` float32 khớp 1-1 `scripts/pose_features.py`.
/// - Đầu ra: `[1, 5]` xác suất (hoặc logits tự qua Softmax) cho 5 nhãn từ `labels.csv`.
/// - Chống nhấp nháy bằng trung bình động trượt trên cửa sổ 5 frame gần nhất (Zero-GC per frame).
class TfliteFrontLeverEvaluator implements FormEvaluator {
  TfliteFrontLeverEvaluator({
    this.smoothingWindow = 5,
    this.minGoodConfidence = 0.55,
    this.customPredictor,
  }) : assert(smoothingWindow >= 1),
       _historyRing = List<List<double>>.generate(
         smoothingWindow,
         (_) => List<double>.filled(numClasses, 0.0, growable: false),
         growable: false,
       );

  static const String defaultAssetPath = 'assets/models/front_lever_form.tflite';
  static const int numFeatures = 12;
  static const int numClasses = 5;

  /// Thứ tự nhãn gốc khớp `labels.csv` & `baseline/model_info.json` (`label_id 0..4`).
  static const List<String> labelKeys = <String>[
    'correct',
    'legs_too_high',
    'legs_too_low',
    'bent_arms',
    'hip_sag',
  ];

  /// Ánh xạ nhãn tiếng Việt theo đúng thứ tự index `0..4`.
  static const List<String> labelsVi = <String>[
    'Chuẩn form',
    'Chân cao',
    'Chân thấp',
    'Cong tay',
    'Không gồng bụng',
  ];

  final int smoothingWindow;
  final double minGoodConfidence;
  @visibleForTesting
  final List<double> Function(List<double> features12)? customPredictor;

  Interpreter? _interpreter;
  bool _isClosed = false;

  // Tái sử dụng toàn bộ buffer input/output & vòng đệm 5 frame để đạt 30 FPS ổn định, 0 cấp phát rác.
  final List<List<double>> _inputBuffer = <List<double>>[
    List<double>.filled(numFeatures, 0.0, growable: false),
  ];
  final List<List<double>> _outputBuffer = <List<double>>[
    List<double>.filled(numClasses, 0.0, growable: false),
  ];
  final List<double> _frameProbs = List<double>.filled(
    numClasses,
    0.0,
    growable: false,
  );
  final List<List<double>> _historyRing;
  final List<double> _avgProbs = List<double>.filled(
    numClasses,
    0.0,
    growable: false,
  );

  int _historyCount = 0;
  int _historyCursor = 0;

  bool get isModelLoaded => _interpreter != null && !_isClosed;

  /// Nạp model từ asset Flutter (`assets/models/front_lever_form.tflite`) và kiểm tra shape `[1, 12]` -> `[1, 5]`.
  /// Bắt ngoại lệ an toàn khi chạy trên môi trường test không hỗ trợ thư viện native C/JNI.
  Future<bool> loadModel({String assetPath = defaultAssetPath}) async {
    if (_isClosed || customPredictor != null) return false;
    if (_interpreter != null) return true;

    try {
      final interpreter = await Interpreter.fromAsset(assetPath);
      if (_isClosed) {
        interpreter.close();
        return false;
      }

      final inputTensor = interpreter.getInputTensor(0);
      final outputTensor = interpreter.getOutputTensor(0);
      final inShape = inputTensor.shape;
      final outShape = outputTensor.shape;

      final validInput =
          inShape.length == 2 &&
          inShape[0] == 1 &&
          inShape[1] == numFeatures &&
          inputTensor.type == TensorType.float32;
      final validOutput =
          outShape.length == 2 &&
          outShape[0] == 1 &&
          outShape[1] == numClasses &&
          outputTensor.type == TensorType.float32;

      if (!validInput || !validOutput) {
        interpreter.close();
        return false;
      }

      _interpreter = interpreter;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Chuẩn hóa đầu ra `[5]` từ model thành phân phối xác suất hợp lệ `[0..1]`:
  /// - Nếu đã qua Softmax (`[0..1]` và tổng ~ `1.0`), giữ nguyên và chuẩn hóa nhẹ sai số dấu phẩy động.
  /// - Nếu là logits thô, áp dụng Softmax ổn định số học (`exp(x - max) / sumExp`).
  static void normalizeProbabilities(List<double> raw, List<double> target5) {
    var allUnit = true;
    var sum = 0.0;
    for (var i = 0; i < numClasses; i++) {
      final v = i < raw.length && raw[i].isFinite ? raw[i] : 0.0;
      if (v < -1e-4 || v > 1.0 + 1e-4) {
        allUnit = false;
      }
      sum += v;
    }

    if (allUnit && sum > 0.0 && (sum - 1.0).abs() <= 1e-2) {
      for (var i = 0; i < numClasses; i++) {
        final v = i < raw.length && raw[i].isFinite ? raw[i] : 0.0;
        target5[i] = math.max(0.0, v) / sum;
      }
      return;
    }

    var maxLogit = double.negativeInfinity;
    for (var i = 0; i < numClasses; i++) {
      final v = i < raw.length && raw[i].isFinite ? raw[i] : 0.0;
      if (v > maxLogit) maxLogit = v;
    }

    var expSum = 0.0;
    for (var i = 0; i < numClasses; i++) {
      final v = i < raw.length && raw[i].isFinite ? raw[i] : 0.0;
      final e = math.exp((v - maxLogit).clamp(-40.0, 40.0));
      target5[i] = e;
      expSum += e;
    }

    if (expSum <= 0.0 || !expSum.isFinite) {
      for (var i = 0; i < numClasses; i++) {
        target5[i] = 1.0 / numClasses;
      }
      return;
    }

    for (var i = 0; i < numClasses; i++) {
      target5[i] /= expSum;
    }
  }

  /// Fallback sinh cơ học dùng khi chạy trên môi trường test không có native `.dll`/`.so`
  /// hoặc ở những frame đầu tiên trước khi model kịp nạp xong từ asset.
  static void _fallbackProbabilities(
    List<double> f,
    List<double> target5,
  ) {
    final minElbow = math.min(f[0], f[1]);
    final minHip = math.min(f[4], f[5]);
    final legTiltSin = f[9];
    final bodyTiltSin = f[10];
    final hipSagRatio = f[11];

    for (var i = 0; i < numClasses; i++) {
      target5[i] = 0.03;
    }

    if (minElbow < 150.0 / 180.0) {
      target5[3] = 0.88; // Cong tay
    } else if (minHip < 150.0 / 180.0 || hipSagRatio.abs() > 0.08) {
      target5[4] = 0.88; // Không gồng bụng
    } else if (legTiltSin < -0.22) {
      target5[1] = 0.88; // Chân cao
    } else if (legTiltSin > 0.22 || bodyTiltSin > 0.28) {
      target5[2] = 0.88; // Chân thấp
    } else {
      target5[0] = 0.88; // Chuẩn form
    }
  }

  @override
  FormFeedback evaluate(PoseExerciseType type, List<double> features12) {
    if (features12.length < numFeatures) {
      return const FormFeedback(
        status: 'Đang thu thập tư thế',
        isGoodForm: false,
        confidence: 0.0,
      );
    }

    final predictor = customPredictor;
    if (predictor != null) {
      final raw = predictor(features12);
      normalizeProbabilities(raw, _frameProbs);
    } else if (_interpreter != null && !_isClosed) {
      final row = _inputBuffer[0];
      for (var i = 0; i < numFeatures; i++) {
        final v = features12[i];
        row[i] = v.isFinite ? v : 0.0;
      }
      _interpreter!.run(_inputBuffer, _outputBuffer);
      normalizeProbabilities(_outputBuffer[0], _frameProbs);
    } else {
      _fallbackProbabilities(features12, _frameProbs);
    }

    // Ghi đè slot cũ nhất trong ring-buffer 5 frame.
    final slot = _historyRing[_historyCursor];
    for (var i = 0; i < numClasses; i++) {
      slot[i] = _frameProbs[i];
    }
    _historyCursor = (_historyCursor + 1) % smoothingWindow;
    if (_historyCount < smoothingWindow) {
      _historyCount += 1;
    }

    // Tính xác suất trung bình trên tối đa `smoothingWindow` (5) frame gần nhất.
    for (var c = 0; c < numClasses; c++) {
      var sum = 0.0;
      for (var k = 0; k < _historyCount; k++) {
        sum += _historyRing[k][c];
      }
      _avgProbs[c] = sum / _historyCount;
    }

    var bestIdx = 0;
    var bestConf = _avgProbs[0];
    for (var c = 1; c < numClasses; c++) {
      if (_avgProbs[c] > bestConf) {
        bestConf = _avgProbs[c];
        bestIdx = c;
      }
    }

    final clampedConf = bestConf.clamp(0.0, 1.0);
    final label = labelsVi[bestIdx];
    final isGood = bestIdx == 0 && clampedConf >= minGoodConfidence;

    return FormFeedback(
      status: label,
      isGoodForm: isGood,
      confidence: clampedConf,
    );
  }

  @override
  void reset() {
    _historyCount = 0;
    _historyCursor = 0;
    for (var k = 0; k < smoothingWindow; k++) {
      for (var c = 0; c < numClasses; c++) {
        _historyRing[k][c] = 0.0;
      }
    }
    for (var c = 0; c < numClasses; c++) {
      _avgProbs[c] = 0.0;
      _frameProbs[c] = 0.0;
    }
  }

  @override
  Future<void> close() async {
    _isClosed = true;
    reset();
    final interp = _interpreter;
    _interpreter = null;
    if (interp != null) {
      try {
        interp.close();
      } catch (_) {}
    }
  }
}
