import 'package:flutter/foundation.dart';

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

/// Giao diện trừu tượng để cắm mô hình AI chấm Form (ví dụ `TfliteFormEvaluator`)
/// mà không cần chỉnh sửa tầng giao diện hay `PoseAnalyzer`.
abstract class FormEvaluator {
  FormFeedback evaluate(PoseExerciseType type, List<double> features9);
}

/// Bộ đánh giá mặc định khi chưa nạp file `.tflite`, giữ sẵn đường ống 9 đặc trưng.
class PlaceholderFormEvaluator implements FormEvaluator {
  const PlaceholderFormEvaluator();

  @override
  FormFeedback evaluate(PoseExerciseType type, List<double> features9) {
    return const FormFeedback(
      status: 'Sẵn sàng nạp model AI',
      isGoodForm: true,
      confidence: 1.0,
    );
  }
}
