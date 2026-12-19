import 'package:flutter/material.dart';

import '../models/smart_recipe.dart';

/// The 4x4 sheets follow the stable sr-NN recipe IDs, independent of list order.
class RecipeThumbnail extends StatelessWidget {
  const RecipeThumbnail({super.key, required this.recipe, required this.size});

  final SmartRecipe recipe;
  final double size;

  static int? tileFor(String id) {
    final number = int.tryParse(
      RegExp(r'^sr-(\d{2})-').firstMatch(id)?.group(1) ?? '',
    );
    return number == null || number < 1 || number > 63 ? null : number - 1;
  }

  @override
  Widget build(BuildContext context) {
    final tile = tileFor(recipe.id);
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.restaurant_rounded)),
    );
    // Keep a small inset to avoid sampling pixels from the next tile.
    final cell = size * 1.06;
    final inset = (cell - size) / 2;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: tile == null
              ? fallback
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    fallback,
                    Positioned(
                      left: -(tile % 4) * cell - inset,
                      top: -(tile ~/ 4 % 4) * cell - inset,
                      width: cell * 4,
                      height: cell * 4,
                      child: Image.asset(
                        'assets/images/food/recipes_${tile ~/ 16 + 1}.jpg',
                        fit: BoxFit.fill,
                        errorBuilder: (context, error, stack) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
