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
        'collections': {
          'Bữa sáng': [999, -1, 0]
        },
      }),
    });
    await tester.pumpWidget(const MaterialApp(home: Kitchen()));
    await tester.pumpAndSettle();
    expect(find.text('Theo món ăn'), findsOneWidget);
    await tester.tap(find.text('Theo định lượng (g)'));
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
    expect(saved['checked'], isEmpty);
    expect(saved['collections']['Bữa sáng'], [0]);
  });
}
