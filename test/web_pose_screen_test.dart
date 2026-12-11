import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/features/pose_vision/screens/web_pose_screen.dart';
import 'package:healthcare/features/pose_vision/services/web_pose_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// 1x1 transparent PNG bytes valid for Image.memory decoding in widget tests.
final Uint8List _kSampleImageBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Map<String, Object?> _mockAnalyzePayload() {
  return <String, Object?>{
    'schema_version': '1.0.0',
    'model_name': 'mediapipe_lite',
    'exercise_id': 'pushups',
    'video_meta': <String, Object?>{
      'frames_processed': 2,
      'playback_frames': 1,
      'fps': 37.3,
      'detection_rate': 1.0,
      'mean_jitter': 0.03,
    },
    'playback_frames': <Object?>[
      <String, Object?>{
        'frame_index': 0,
        'timestamp_ms': 0.0,
        'width': 320,
        'height': 180,
        'jpeg_b64': base64Encode(_kSampleImageBytes),
        'bbox': <double>[0.2, 0.3, 0.8, 0.7],
        'keypoints': <String, Object?>{
          'left_shoulder': <String, Object?>{
            'x': 0.35,
            'y': 0.4,
            'confidence': 0.95,
            'visible': true,
          },
          'left_elbow': <String, Object?>{
            'x': 0.35,
            'y': 0.55,
            'confidence': 0.95,
            'visible': true,
          },
          'left_wrist': <String, Object?>{
            'x': 0.35,
            'y': 0.7,
            'confidence': 0.95,
            'visible': true,
          },
        },
        'telemetry': <String, Object?>{
          'schema_version': '1.0.0',
          'session_id': 'colab_s1',
          'exercise': <String, Object?>{
            'id': 'ai_pose_pushup',
            'display_name': 'PUSH-UP',
            'detected_variant': 'Chống đẩy chuẩn',
            'camera_view': 'side',
            'is_hold_based': false,
          },
          'frame': <String, Object?>{
            'frame_index': 0,
            'timestamp_ms': 0,
            'fps': 37.3,
            'pose_detected': true,
            'pose_confidence': 0.95,
            'is_calibrated': false,
          },
          'summary': <String, Object?>{
            'overall_score': 94,
            'current_rep_index': 1,
            'target_reps': 1,
            'active_phase': 'lockout',
            'phases': <String>['up', 'down', 'lockout'],
            'status_banner': <String, Object?>{
              'text': 'Chuẩn form',
              'severity': 'good',
            },
          },
          'rep_scores': <Object?>[
            <String, Object?>{'rep_index': 1, 'score': 94, 'status': 'completed'},
          ],
          'kinematics': <String, Object?>{
            'primary_speed': <String, Object?>{
              'value': 0.5,
              'unit': 'bh/s',
              'direction': 'rising',
              'label': 'tốc độ chuẩn hóa',
            },
            'chart': <String, Object?>{
              'title': 'Độ cao chuẩn hóa (bh)',
              'y_unit': 'bh',
              'series': <Object?>[
                <String, Object?>{'t_s': 0.0, 'y': -0.8, 'rep_index': 1, 'speed': 0.5},
              ],
            },
          },
          'rep_numbers': <Object?>[],
          'live_metrics': <Object?>[
            <String, Object?>{
              'pin_number': 1,
              'key': 'elbow_angle',
              'label': 'Khuỷu tay',
              'value': 170.0,
              'unit': '°',
              'formatted': '170°',
              'anchor_landmark': 'leftElbow',
              'severity': 'good',
            },
          ],
          'overlay_guides': <String, Object?>{'plumb_lines': <Object?>[]},
          'rep_checks': <Object?>[],
        },
      },
    ],
    'set_report': <String, Object?>{
      'schema_version': '1.0.0',
      'session_id': 'colab_s1',
      'exercise_id': 'ai_pose_pushup',
      'title': 'Phân tích kỹ thuật Hít đất (Push-up)',
      'subtitle': 'Model Colab: mediapipe_lite',
      'per_rep_gauges': <Object?>[
        <String, Object?>{'rep_index': 1, 'label': 'lần 1', 'score': 94},
      ],
      'kpis': <String, Object?>{
        'reps_analyzed': 1,
        'frames_valid': 2,
        'frames_total': 2,
        'average_score': 94,
        'detected_variant_label': 'Chống đẩy chuẩn',
        'detected_variant_note': 'mediapipe_lite',
        'error_count': 0,
        'caution_count': 0,
        'avg_speed': 0.5,
        'speed_unit': 'bh/s',
        'speed_drop_pct': 0.0,
        'is_calibrated': false,
      },
      'sections': <String, Object?>{
        'assessment': 'Ổn định.',
        'variant_explanation': 'Đo góc khuỷu.',
        'measurement_method': '2/2 khung hình.',
      },
      'next_session_action_items': <Object?>[
        <String, Object?>{
          'priority': 1,
          'title': 'Giữ nhịp',
          'detail': 'Hạ 1,5-2s',
        },
      ],
    },
  };
}

void main() {
  test('ColabPoseClient kiểm tra /health và parse /analyze payload', () async {
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/health')) {
        return http.Response(
          jsonEncode(<String, Object?>{
            'status': 'ok',
            'models': <String>['mediapipe_lite', 'yolov8'],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/analyze')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode(_mockAnalyzePayload())),
          200,
          headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not found', 404);
    });

    final client = ColabPoseClient(httpClient: mockHttp);
    final models = await client.checkHealth('https://demo.trycloudflare.com/');
    expect(models, <String>['mediapipe_lite', 'yolov8']);

    final res = await client.analyzeVideo(
      baseUrl: 'https://demo.trycloudflare.com',
      videoBytes: Uint8List.fromList(<int>[1, 2, 3]),
      filename: 'test.webm',
      exerciseId: 'pushups',
      modelName: 'mediapipe_lite',
    );
    expect(res.fps, closeTo(37.3, 0.01));
    expect(res.playbackFrames.length, 1);
    expect(res.playbackFrames.single.telemetry.liveMetrics.single.anchorLandmark, 'leftElbow');
    expect(res.setReport.averageScore, 94);
  });

  testWidgets('WebPoseScreen kiểm tra kết nối Colab qua MockClient', (tester) async {
    final mockHttp = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, Object?>{
          'status': 'ok',
          'models': <String>['mediapipe_lite', 'yolo26'],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: WebPoseScreen(
          client: ColabPoseClient(httpClient: mockHttp),
          initialServerUrl: 'https://demo.trycloudflare.com',
        ),
      ),
    );

    await tester.tap(find.text('Kiểm tra'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Colab sẵn sàng'), findsOneWidget);
    expect(find.text('Mở Camera Web'), findsOneWidget);
    expect(find.text('Chọn file .mp4/.webm'), findsOneWidget);
  });
}
