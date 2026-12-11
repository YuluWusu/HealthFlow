import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/food_group.dart';
import 'package:healthcare/screens/create_food_sheet.dart';

void main() {
  test('ước lượng kcal theo cỡ và cách chế biến', () {
    expect(estimateKcal(1, 1), 350);
    expect(estimateKcal(0, 0), 160);
    expect(estimateKcal(2, 3), 740);
  });

  test('từ khóa danh mục khớp đầu từ', () {
    expect(matchesGroupKeyword('phở bò', 'phở'), isTrue);
    expect(matchesGroupKeyword('bún chả', 'phở'), isFalse);
    expect(matchesGroupKeyword('nước cơm', 'cơm'), isTrue);
  });

  test('FoodGroup toMap/fromMap', () {
    final g = FoodGroup(id: 'g1', name: 'Cơm', foodIds: {'a', 'b'});
    expect(FoodGroup.fromMap(g.toMap()).foodIds, {'a', 'b'});
  });
}
