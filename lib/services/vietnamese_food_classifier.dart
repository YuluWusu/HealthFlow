import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:path_provider/path_provider.dart';

/// A candidate describes a dish, never a portion or a nutrient measurement.
class DishCandidate {
  const DishCandidate(this.name, this.score);
  final String name;
  final double score;

  // The local catalog uses species-specific names, e.g. "Cá lóc kho tộ".
  String get searchTerm => name == 'Cá kho tộ' ? 'kho tộ' : name;
}

class VietnameseFoodClassifier {
  static const _fileName = 'vn_food_lite0_v1.tflite';
  static const _asset = 'assets/models/$_fileName';
  static const _labels = 'assets/models/vn_dishes.txt';
  static Future<({String path, List<String> labels})>? _pending;

  /// ML Kit needs a filesystem path on both platforms. Share installation
  /// across requests and replace the cache atomically on first use.
  static Future<({String path, List<String> labels})> _install() async {
    final names = (await rootBundle.loadString(_labels))
        .trim()
        .split(RegExp(r'\r?\n'));
    if (names.length != 30 || names.toSet().length != 30) {
      throw const FormatException('Invalid Vietnamese dish label map');
    }
    final dir = await getApplicationCacheDirectory();
    await dir.create(recursive: true);
    final file = File('${dir.path}/$_fileName');
    if (!await file.exists() || await file.length() != modelBytes) {
      final data = await rootBundle.load(_asset);
      if (data.lengthInBytes != modelBytes) {
        throw const FormatException('Incomplete dish model');
      }
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await tmp.rename(file.path);
    }
    return (path: file.path, labels: names);
  }

  static const modelBytes = 13601901;

  static Future<List<DishCandidate>> predict(String path) async {
    if (!Platform.isAndroid && !Platform.isIOS) return const [];
    final install = _pending ??= _install();
    try {
      final model = await install;
      final labeler = ImageLabeler(
        options: LocalLabelerOptions(
          modelPath: model.path,
          confidenceThreshold: 0.0,
          maxCount: 3,
        ),
      );
      try {
        final labels = await labeler.processImage(
          InputImage.fromFilePath(path),
        );
        return rank(labels, model.labels);
      } finally {
        await labeler.close();
      }
    } finally {
      if (identical(_pending, install)) _pending = null;
    }
  }

  static List<DishCandidate> rank(
    Iterable<ImageLabel> labels,
    List<String> names,
  ) {
    final scores = <String, double>{};
    for (final label in labels) {
      final index = label.index;
      if (index < 0 ||
          index >= names.length ||
          !label.confidence.isFinite ||
          label.confidence <= 0 ||
          label.confidence > 1) {
        continue;
      }
      final name = names[index];
      if (label.confidence > (scores[name] ?? 0)) {
        scores[name] = label.confidence;
      }
    }
    final sorted =
        scores.entries.map((e) => DishCandidate(e.key, e.value)).toList()
          ..sort((a, b) => b.score.compareTo(a.score));
    return sorted.take(3).toList(growable: false);
  }

  // This is a display policy, not a guarantee that the image contains food.
  static bool hasClearLead(List<DishCandidate> ranked) =>
      ranked.isNotEmpty &&
      ranked.first.score >= .55 &&
      (ranked.length == 1 || ranked.first.score - ranked[1].score >= .15);
}
