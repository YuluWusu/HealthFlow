import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/generated_meal_plan.dart';
import '../models/meal_planner_constants.dart';

class GroceryExport {
  GroceryExport(this.plan, Set<String> checked) : checked = Set.of(checked);
  final GeneratedMealPlan plan;
  final Set<String> checked;

  String get text => [
    'Danh sách đi chợ · HealthFlow',
    for (final item in plan.toBuyItems)
      '${checked.contains(item.key) ? "☑" : "☐"} ${item.name} · ${item.formattedAmount} · ${formatVnd(item.estimatedCostVnd)}',
    'Tổng dự kiến: ${formatVnd(plan.totalNetShoppingCostVnd)}',
  ].join('\n');

  String get csv {
    String quote(String value) => '"${value.replaceAll('"', '""')}"';
    return [
      '\uFEFFNguyên liệu,Số lượng,Đơn vị,Chi phí (VND),Trạng thái',
      for (final item in plan.toBuyItems)
        [
          quote(item.name),
          item.totalAmount,
          quote(item.unit),
          item.estimatedCostVnd,
          checked.contains(item.key) ? 'Đã mua' : 'Cần mua',
        ].join(','),
      'Tổng dự kiến,,,${plan.totalNetShoppingCostVnd},',
    ].join('\r\n');
  }

  Future<void> share(BuildContext context, {required bool asFile}) async {
    final box = context.findRenderObject() as RenderBox;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          subject: 'Danh sách đi chợ',
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          text: asFile ? null : text,
          files: asFile
              ? [
                  XFile.fromData(
                    Uint8List.fromList(utf8.encode(csv)),
                    mimeType: 'text/csv',
                  ),
                ]
              : null,
          fileNameOverrides: asFile ? ['danh-sach-di-cho.csv'] : null,
        ),
      );
      if (result.status != ShareResultStatus.unavailable) return;
    } catch (_) {
      // Một số nền tảng không có trình chia sẻ hệ thống.
    }
    if (messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Không thể mở bảng chia sẻ trên thiết bị này.'),
        ),
      );
    }
  }
}
