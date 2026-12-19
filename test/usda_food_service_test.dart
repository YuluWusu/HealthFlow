import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/usda_food_service.dart';
import 'package:healthcare/data/vietnam_food_source.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  if (const bool.fromEnvironment('RUN_USDA_LIVE_TEST')) {
    test('live Flutter search through the configured Worker', () async {
      final foods = await UsdaFoodService().search('cơm', pageSize: 5);
      expect(foods, isNotEmpty);
      expect(foods.first.source, FoodSource.usda);
      expect(foods.first.calories, greaterThan(0));
    });
  }
  group('UsdaFoodService', () {
    test('retries one transient Worker gateway failure', () async {
      var calls = 0;
      final service = UsdaFoodService(
        baseUrl: 'https://proxy.example.workers.dev',
        client: MockClient(
          (_) async => ++calls == 1
              ? http.Response('{}', 502)
              : http.Response('{"foods":[]}', 200),
        ),
      );
      expect(await service.search('rice'), isEmpty);
      expect(calls, 2);
    });
    test('routes search through Worker proxy without api_key param and parses nutrients', () async {
      Uri? capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'foods': [
              {
                'fdcId': 171077,
                'description': 'CHICKEN, BREAST',
                'foodNutrients': [
                  {'nutrientId': 1008, 'value': 165},
                  {'nutrientId': 1003, 'value': 31},
                  {'nutrientId': 1004, 'value': 3.6},
                  {'nutrientId': 1005, 'value': 0},
                  {'nutrientId': 1079, 'value': 0},
                  {'nutrientId': 1093, 'value': 74},
                ],
              },
            ],
          }),
          200,
        );
      });

      final service = UsdaFoodService(
        client: client,
        baseUrl: 'https://proxy.example.workers.dev/',
      );
      final results = await service.search('ức gà', pageSize: 200);

      expect(capturedUri, isNotNull);
      expect(capturedUri!.path, '/api/v1/usda/foods/search');
      expect(capturedUri!.queryParameters.containsKey('api_key'), isFalse);
      expect(capturedUri!.queryParameters['query'], 'chicken breast');
      expect(capturedUri!.queryParameters['pageSize'], '60');

      expect(results, hasLength(1));
      expect(results.first.id, 'usda-171077');
      expect(results.first.name, 'Chicken, breast');
      expect(results.first.calories, 165);
      expect(results.first.protein, 31.0);
      expect(results.first.source, FoodSource.usda);
    });

    test('evicts oldest entry when cache exceeds maxCacheEntries', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final q = request.url.queryParameters['query'] ?? 'food';
        return http.Response(
          jsonEncode({
            'foods': [
              {
                'fdcId': calls,
                'description': q,
                'foodNutrients': [
                  {'nutrientId': 1008, 'value': 100},
                ],
              },
            ],
          }),
          200,
        );
      });

      final service = UsdaFoodService(
        client: client,
        baseUrl: 'https://proxy.example.workers.dev',
        maxCacheEntries: 2,
      );

      await service.search('apple');
      await service.search('banana');
      await service.search('apple'); // refresh apple as MRU
      await service.search('carrot'); // evicts banana
      await service.search('apple'); // cache hit
      expect(calls, 3);
      await service.search('banana'); // cache miss after eviction
      expect(calls, 4);
    });

    test(
      'throws UsdaException when proxy base URL is not configured',
      () async {
        final service = UsdaFoodService(baseUrl: '');
        expect(service.isConfigured, isFalse);
        await expectLater(
          () => service.search('chicken'),
          throwsA(isA<UsdaException>()),
        );
      },
    );

    test('maps HTTP 429 to user-friendly rate limit error', () async {
      final client = MockClient((_) async => http.Response('{}', 429));
      final service = UsdaFoodService(
        client: client,
        baseUrl: 'https://proxy.example.workers.dev',
      );
      await expectLater(
        () => service.search('chicken'),
        throwsA(isA<UsdaException>()),
      );
    });
  });
}
