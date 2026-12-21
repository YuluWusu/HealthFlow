import 'package:flutter/material.dart';

import '../nutrition_screen.dart';

class NutritionLandscapeView extends StatelessWidget {
  const NutritionLandscapeView({super.key});

  @override
  Widget build(BuildContext context) =>
      const SafeArea(top: false, bottom: false, child: NutritionScreen());
}

/// Dùng chung thanh chọn ngày, kho dữ liệu và các tab với màn dọc.
class NutritionColumns extends StatelessWidget {
  const NutritionColumns({
    super.key,
    required this.overview,
    required this.diary,
  });
  final List<Widget> overview;
  final List<Widget> diary;

  @override
  Widget build(BuildContext context) {
    Widget pane(String id, List<Widget> cards) => Expanded(
      child: ListView(
        key: PageStorageKey(id),
        primary: false,
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 88),
        children: cards,
      ),
    );
    return Row(
      children: [
        pane('nutrition-overview', overview),
        const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE2EFE9)),
        pane('nutrition-diary', diary),
      ],
    );
  }
}
