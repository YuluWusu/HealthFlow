import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/pose_telemetry_response.dart';

@immutable
class ColabPlaybackFrame {
  const ColabPlaybackFrame({
    required this.frameIndex,
    required this.timestampMs,
    required this.width,
    required this.height,
    required this.jpegBytes,
    required this.bbox,
    required this.keypoints,
    required this.visibleKeys,
    required this.telemetry,
  });

  final int frameIndex;
  final double timestampMs;
  final int width;
  final int height;
  final Uint8List jpegBytes;
  final Rect? bbox;
  final Map<String, Offset> keypoints;
  final Set<String> visibleKeys;
  final PoseTelemetryResponse telemetry;

  factory ColabPlaybackFrame.fromJson(Map<String, dynamic> json) {
    final rawBbox = json['bbox'] as List<dynamic>?;
    Rect? parsedBox;
    if (rawBbox != null && rawBbox.length == 4) {
      parsedBox = Rect.fromLTRB(
        (rawBbox[0] as num).toDouble(),
        (rawBbox[1] as num).toDouble(),
        (rawBbox[2] as num).toDouble(),
        (rawBbox[3] as num).toDouble(),
      );
    }

    final rawKps = (json['keypoints'] as Map<String, dynamic>?) ?? const {};
    final points = <String, Offset>{};
    final visible = <String>{};
    for (final entry in rawKps.entries) {
      final kp = entry.value as Map<String, dynamic>;
      points[entry.key] = Offset(
        (kp['x'] as num).toDouble(),
        (kp['y'] as num).toDouble(),
      );
      if (kp['visible'] as bool? ?? false) {
        visible.add(entry.key);
      }
    }

    return ColabPlaybackFrame(
      frameIndex: (json['frame_index'] as num).toInt(),
      timestampMs: (json['timestamp_ms'] as num).toDouble(),
      width: (json['width'] as num).toInt(),
      height: (json['height'] as num).toInt(),
      jpegBytes: base64Decode(json['jpeg_b64'] as String),
      bbox: parsedBox,
      keypoints: Map<String, Offset>.unmodifiable(points),
      visibleKeys: Set<String>.unmodifiable(visible),
      telemetry: PoseTelemetryResponse.fromJson(
        json['telemetry'] as Map<String, dynamic>,
      ),
    );
  }
}

@immutable
class ColabAnalysisResult {
  const ColabAnalysisResult({
    required this.modelName,
    required this.exerciseId,
    required this.framesProcessed,
    required this.fps,
    required this.detectionRate,
    required this.meanJitter,
    required this.playbackFrames,
    required this.setReport,
  });

  final String modelName;
  final String exerciseId;
  final int framesProcessed;
  final double fps;
  final double detectionRate;
  final double meanJitter;
  final List<ColabPlaybackFrame> playbackFrames;
  final PoseSetReportResponse setReport;

  factory ColabAnalysisResult.fromJson(Map<String, dynamic> json) {
    final meta = (json['video_meta'] as Map<String, dynamic>?) ?? const {};
    final framesRaw = (json['playback_frames'] as List<dynamic>?) ?? const [];
    return ColabAnalysisResult(
      modelName: json['model_name'] as String? ?? '',
      exerciseId: json['exercise_id'] as String? ?? '',
      framesProcessed: (meta['frames_processed'] as num?)?.toInt() ?? 0,
      fps: (meta['fps'] as num?)?.toDouble() ?? 0.0,
      detectionRate: (meta['detection_rate'] as num?)?.toDouble() ?? 0.0,
      meanJitter: (meta['mean_jitter'] as num?)?.toDouble() ?? 0.0,
      playbackFrames: List<ColabPlaybackFrame>.unmodifiable(
        framesRaw.map(
          (e) => ColabPlaybackFrame.fromJson(e as Map<String, dynamic>),
        ),
      ),
      setReport: PoseSetReportResponse.fromJson(
        json['set_report'] as Map<String, dynamic>,
      ),
    );
  }
}

/// Client HTTP kết nối Flutter Web tới FastAPI server đang chạy trên Google Colab.
class ColabPoseClient {
  ColabPoseClient({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;

  static String normalizeBaseUrl(String rawUrl) {
    var url = rawUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  Future<List<String>> checkHealth(String baseUrl) async {
    final clean = normalizeBaseUrl(baseUrl);
    if (clean.isEmpty) {
      throw const FormatException('Chưa nhập Colab API URL');
    }
    final res = await _client
        .get(Uri.parse('$clean/health'))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Colab /health lỗi HTTP ${res.statusCode}');
    }
    final decoded =
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final models = (decoded['models'] as List<dynamic>?) ?? const [];
    return models.map((e) => e.toString()).toList(growable: false);
  }

  Future<ColabAnalysisResult> analyzeVideo({
    required String baseUrl,
    required Uint8List videoBytes,
    required String filename,
    required String exerciseId,
    required String modelName,
    int maxFrames = 180,
    int maxPlaybackFrames = 45,
  }) async {
    final clean = normalizeBaseUrl(baseUrl);
    if (clean.isEmpty) {
      throw const FormatException('Chưa nhập Colab API URL');
    }
    final req = http.MultipartRequest('POST', Uri.parse('$clean/analyze'))
      ..fields['exercise_id'] = exerciseId
      ..fields['model_name'] = modelName
      ..fields['max_frames'] = '$maxFrames'
      ..fields['max_playback_frames'] = '$maxPlaybackFrames'
      ..files.add(
        http.MultipartFile.fromBytes('file', videoBytes, filename: filename),
      );

    final streamed = await _client
        .send(req)
        .timeout(const Duration(minutes: 3));
    final body = utf8.decode(await streamed.stream.toBytes());
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('Colab /analyze lỗi HTTP ${streamed.statusCode}: $body');
    }
    return ColabAnalysisResult.fromJson(
      jsonDecode(body) as Map<String, dynamic>,
    );
  }
}
