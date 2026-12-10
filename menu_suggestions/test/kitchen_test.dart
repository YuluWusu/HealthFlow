import 'dart:convert';

import 'package:bep_xanh/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Loads valid meals on a narrow screen and matches pantry names',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'kitchen': jsonEncode({
        'plan': {'${DateTime.now().weekday - 1}-0': 0, '0-1': 999, 'bad': 1},
        'pantry': {' cà chua ': '2 quả'},
        'avoid': ['bÚn'],
        'portions': {
          '0-3': {'Cơm trắng (chín)': 50, 'Đậu hũ': 120, 'Cà chua': 90}
        },
        'collections': {
          'Bữa sáng': [999, -1, 0]
        },
      }),
    });
    await tester.pumpWidget(const MaterialApp(home: Kitchen()));
    await tester.pumpAndSettle();
    expect(find.text('Thực đơn tuần'), findsOneWidget);
    expect(find.text('Đậu hũ sốt cà chua'), findsOneWidget);
    await tester.tap(find.text('Công thức'));
    await tester.pumpAndSettle();
    expect(find.text('Kho công thức'), findsOneWidget);
    await tester.tap(find.byTooltip('Dinh dưỡng'));
    await tester.pumpAndSettle();
    expect(find.text('Theo món ăn'), findsOneWidget);
    await tester.tap(find.text('Theo định lượng (g)'));
    await tester.pumpAndSettle();
    final bun = find.byTooltip('Thêm Bún tươi');
    await tester.ensureVisible(bun);
    await tester.tap(bun);
    await tester.pumpAndSettle();
    expect(find.text('Bún tươi nằm trong danh sách nguyên liệu cần tránh.'),
        findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await Scrollable.ensureVisible(
        tester.element(find.byTooltip('Thêm Cơm trắng (chín)')),
        alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm Cơm trắng (chín)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Đi chợ'));
    await tester.pumpAndSettle();
    expect(find.text('Đậu hũ'), findsOneWidget);
    expect(find.text('Cà chua'), findsNothing);
    expect(find.text('150 g theo định lượng'), findsOneWidget);
    expect(find.text('Dùng trong 1 phần món · 120 g theo định lượng'),
        findsOneWidget);
    expect(find.text('25.000 đ'), findsOneWidget);
    await tester.tap(find.text('Đậu hũ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thực đơn'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('kitchen')!);
    expect(saved['plan'], isEmpty);
    expect(
        saved['portions']['${DateTime.now().weekday - 1}-2']
            ['Cơm trắng (chín)'],
        100);
    expect(saved['checked'], ['Đậu hũ']);
    expect(saved['collections']['Bữa sáng'], [0]);
  });

  testWidgets('Generating a week asks before replacing a main meal',
      (tester) async {
    final original = {'0-0': 9, '0-3': 5};
    SharedPreferences.setMockInitialValues({
      'kitchen': jsonEncode({'plan': original})
    });
    await tester.pumpWidget(const MaterialApp(home: Kitchen()));
    await tester.pumpAndSettle();
    final generate = find.text('Tạo thực đơn 7 ngày');
    await tester.tap(generate);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('kitchen')!)['plan'], original);
    await tester.tap(generate);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo lại'));
    await tester.pumpAndSettle();
    final plan = jsonDecode(prefs.getString('kitchen')!)['plan'];
    expect(plan.length, 22);
    expect(plan['0-0'], 0);
    expect(plan['0-3'], 5);
  });
}
