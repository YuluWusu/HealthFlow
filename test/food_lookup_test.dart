import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/services/food_photo_service.dart';
import 'package:healthcare/data/usda_food_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'OCR handles accents, punctuation, specific dishes and word boundaries',
    () {
      expect(matchFoodText('BÚN-BÒ HUẾ 45k')?.keyword, 'bún bò huế');
      expect(matchFoodText('Banh trang tron')?.keyword, 'bánh tráng trộn');
      expect(matchFoodText('MÌ QUẢNG')?.keyword, 'mì quảng');
      expect(matchFoodText('photo studio'), isNull);
      expect(
        matchFoodLabels(['Food', 'Noodles', 'Chicken'])?.keyword,
        'phở gà',
      );
    },
  );
  test('USDA only sends translated query to configured proxy', () async {
    final client = MockClient((req) async {
      expect(req.url.host, 'proxy.example');
      expect(req.url.queryParameters.containsKey('api_key'), isFalse);
      expect(req.url.queryParameters['query'], 'rice');
      return http.Response(
        '{"foods":[{"fdcId":10,"description":"Rice","foodNutrients":[{"nutrientId":1008,"value":123}]}]}',
        200,
      );
    });
    final service = UsdaFoodService(
      client: client,
      baseUrl: 'https://proxy.example',
    );
    expect((await service.search('cơm')).single.calories, 123);
    await expectLater(
      UsdaFoodService(client: client, baseUrl: '').search('rice'),
      throwsA(isA<UsdaException>()),
    );
  });
}
