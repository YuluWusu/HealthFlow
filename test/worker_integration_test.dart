import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/usda_food_service.dart';
import 'package:healthcare/data/vietnam_food_source.dart';

// Exercise the production Flutter client and Worker over HTTP, without USDA quota.
void main() {
  test('Flutter -> local Worker -> USDA fixture -> CatalogFood', () async {
    final server = await Process.start('node', [
      '--input-type=module',
      '-e',
      r"""
      import { usdaProxy } from './backend/usda.mjs';
      const server = usdaProxy('fixture', async url => {
        const params = new URL(url).searchParams;
        if (params.get('query') !== 'rice' || params.get('pageSize') !== '5') {
          return new Response(null, {status: 400});
        }
        return Response.json({foods: [{
          fdcId: 123, description: 'RICE',
          foodNutrients: [{nutrientId: 1008, value: 130}]
        }]});
      });
      server.listen(0, '127.0.0.1', () => console.log(server.address().port));
      """,
    ]);
    addTearDown(() async {
      server.kill();
      await server.exitCode;
    });
    final port = await server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 10));
    final foods = await UsdaFoodService(baseUrl: 'http://127.0.0.1:$port')
        .search('cơm', pageSize: 5);
    expect(foods.single.name, 'Rice');
    expect(foods.single.calories, 130);
    expect(foods.single.source, FoodSource.usda);
  }, skip: !const bool.fromEnvironment('RUN_WORKER_TEST'));
}
