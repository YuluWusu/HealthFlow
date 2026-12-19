import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Bộ chuyển đổi hoàn chỉnh và an toàn `CameraImage` -> `InputImage` cho Google ML Kit
/// trên cả Android (`NV21` 1 plane & `YUV_420_888` đa plane có padding `bytesPerRow`)
/// và iOS (`BGRA8888`).
class CameraInputConverter {
  const CameraInputConverter._();

  static const Map<DeviceOrientation, int> _orientations =
      <DeviceOrientation, int>{
        DeviceOrientation.portraitUp: 0,
        DeviceOrientation.landscapeLeft: 90,
        DeviceOrientation.portraitDown: 180,
        DeviceOrientation.landscapeRight: 270,
      };

  /// Định dạng luồng ảnh tối ưu cho từng nền tảng.
  static ImageFormatGroup get preferredImageFormatGroup =>
      Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888;

  /// Tính chính xác góc xoay [InputImageRotation] từ `sensorOrientation` của camera
  /// kết hợp hướng xoay màn hình hiện tại ([DeviceOrientation]) trên cả Android & iOS.
  static InputImageRotation? resolveRotation({
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final sensorOrientation = camera.sensorOrientation;
    if (Platform.isIOS) {
      return InputImageRotationValue.fromRawValue(sensorOrientation);
    }
    if (Platform.isAndroid) {
      var rotationCompensation = _orientations[deviceOrientation];
      if (rotationCompensation == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        rotationCompensation = (sensorOrientation + rotationCompensation) % 360;
      } else {
        rotationCompensation =
            (sensorOrientation - rotationCompensation + 360) % 360;
      }
      return InputImageRotationValue.fromRawValue(rotationCompensation);
    }
    return InputImageRotationValue.fromRawValue(sensorOrientation);
  }

  /// Chuyển đổi [CameraImage] sang [InputImage] không cắt xén dữ liệu và khử chuẩn
  /// `bytesPerRow` padding trên các cảm biến camera Android khác nhau.
  static InputImage? convert({
    required CameraImage image,
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    if (image.planes.isEmpty || image.width <= 0 || image.height <= 0) {
      return null;
    }

    final rotation = resolveRotation(
      camera: camera,
      deviceOrientation: deviceOrientation,
    );
    if (rotation == null) return null;

    final size = Size(image.width.toDouble(), image.height.toDouble());

    // 1. iOS (BGRA8888 1 plane hoặc YUV420 bi-planar).
    if (Platform.isIOS) {
      final format =
          InputImageFormatValue.fromRawValue(image.format.raw) ??
          InputImageFormat.bgra8888;
      if (format != InputImageFormat.bgra8888 &&
          format != InputImageFormat.yuv420) {
        return null;
      }
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: size,
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    // 2. Android: ML Kit Android yêu cầu byte buffer chuẩn NV21 (Y + interleaved VU).
    if (Platform.isAndroid) {
      final nv21Bytes = toNv21Bytes(image);
      if (nv21Bytes == null) return null;
      return InputImage.fromBytes(
        bytes: nv21Bytes,
        metadata: InputImageMetadata(
          size: size,
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      );
    }

    return null;
  }

  /// Chuyển đổi cả 2 trường hợp camera Android:
  /// - 1 plane `NV21` (có hoặc không có padding `bytesPerRow`).
  /// - Fallback 3 plane `YUV_420_888` (có xử lý `bytesPerRow` và `bytesPerPixel` 1 hoặc 2).
  static Uint8List? toNv21Bytes(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final ySize = width * height;
    final uvHeight = height ~/ 2;
    final uvWidth = width ~/ 2;
    final totalSize = ySize + 2 * uvWidth * uvHeight;

    // Trường hợp 1: CameraX / Camera2 trả thẳng 1 plane NV21.
    if (image.planes.length == 1) {
      final plane = image.planes.first;
      final stride = plane.bytesPerRow;
      final src = plane.bytes;

      if (stride == width && src.length >= totalSize) {
        return src.length == totalSize
            ? src
            : Uint8List.sublistView(src, 0, totalSize);
      }

      // Khử row-padding khi stride > width trên 1-plane NV21.
      if (stride > width && src.length >= stride * (height + uvHeight)) {
        final out = Uint8List(totalSize);
        var dstOffset = 0;
        for (var row = 0; row < height; row++) {
          final srcStart = row * stride;
          out.setRange(dstOffset, dstOffset + width, src, srcStart);
          dstOffset += width;
        }
        final chromaRowBytes = uvWidth * 2;
        for (var row = 0; row < uvHeight; row++) {
          final srcStart = (height + row) * stride;
          out.setRange(
            dstOffset,
            dstOffset + chromaRowBytes,
            src,
            srcStart,
          );
          dstOffset += chromaRowBytes;
        }
        return out;
      }
      return src;
    }

    // Trường hợp 2: Fallback 3 plane YUV_420_888 -> đóng gói sang NV21 (Y + V,U xen kẽ).
    if (image.planes.length >= 3) {
      final yPlane = image.planes[0];
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];

      final yBytes = yPlane.bytes;
      final uBytes = uPlane.bytes;
      final vBytes = vPlane.bytes;

      final yRowStride = yPlane.bytesPerRow;
      final yPixelStride = yPlane.bytesPerPixel ?? 1;
      final uRowStride = uPlane.bytesPerRow;
      final vRowStride = vPlane.bytesPerRow;
      final uPixelStride = uPlane.bytesPerPixel ?? 1;
      final vPixelStride = vPlane.bytesPerPixel ?? 1;

      final nv21 = Uint8List(totalSize);
      var dstIndex = 0;

      // Sao chép kênh độ sáng Y (loại bỏ padding cuối mỗi dòng).
      if (yPixelStride == 1 && yRowStride == width && yBytes.length >= ySize) {
        nv21.setRange(0, ySize, yBytes, 0);
        dstIndex = ySize;
      } else {
        for (var row = 0; row < height; row++) {
          var rowOffset = row * yRowStride;
          if (yPixelStride == 1) {
            nv21.setRange(dstIndex, dstIndex + width, yBytes, rowOffset);
            dstIndex += width;
          } else {
            for (var col = 0; col < width; col++) {
              nv21[dstIndex++] = yBytes[rowOffset];
              rowOffset += yPixelStride;
            }
          }
        }
      }

      // Đan xen kênh màu V rồi U theo chuẩn NV21.
      for (var row = 0; row < uvHeight; row++) {
        final uRowStart = row * uRowStride;
        final vRowStart = row * vRowStride;
        for (var col = 0; col < uvWidth; col++) {
          final vIdx = vRowStart + col * vPixelStride;
          final uIdx = uRowStart + col * uPixelStride;
          if (vIdx < vBytes.length && uIdx < uBytes.length) {
            nv21[dstIndex++] = vBytes[vIdx];
            nv21[dstIndex++] = uBytes[uIdx];
          } else {
            nv21[dstIndex++] = 128;
            nv21[dstIndex++] = 128;
          }
        }
      }
      return nv21;
    }

    return null;
  }
}
