import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/user.dart';

/// Trả về [ImageProvider] chuẩn cho ảnh đại diện của [user]:
/// Ưu tiên tệp trên máy (`avatarPath`) -> ảnh đồng bộ Base64 (`avatarBase64`) -> ảnh mặc định theo giới tính.
ImageProvider resolveUserAvatarImage(User? user, {int resizeWidth = 150}) {
  final avatarPath = user?.avatarPath;
  if (avatarPath != null && avatarPath.isNotEmpty) {
    final file = File(avatarPath);
    if (file.existsSync()) {
      return ResizeImage(FileImage(file), width: resizeWidth);
    }
  }

  final b64 = user?.avatarBase64;
  if (b64 != null && b64.isNotEmpty) {
    try {
      return ResizeImage(MemoryImage(base64Decode(b64)), width: resizeWidth);
    } catch (_) {}
  }

  return ResizeImage(
    AssetImage(
      user?.gender == 'female'
          ? 'assets/images/auth/female.jpg'
          : 'assets/images/auth/male.jpg',
    ),
    width: resizeWidth,
  );
}
