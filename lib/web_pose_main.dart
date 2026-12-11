import 'package:flutter/material.dart';

import 'features/pose_vision/screens/web_pose_screen.dart';

void main() {
  runApp(const HealthFlowWebPoseApp());
}

/// Entry point riêng cho Flutter Web Demo: quay/chọn video → gửi Colab FastAPI →
/// hiển thị skeleton overlay, PoseTelemetryPanel và PoseSetReportSheet.
class HealthFlowWebPoseApp extends StatelessWidget {
  const HealthFlowWebPoseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HealthFlow Pose Web Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: WebPoseScreen(),
    );
  }
}
