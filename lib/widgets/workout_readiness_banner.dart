import 'package:flutter/material.dart';

import '../services/cross_module_intelligence.dart';
import '../theme/app_theme.dart';

/// Thẻ hiển thị trạng thái sẵn sàng tập luyện tổng hợp từ Sức khỏe và Dinh dưỡng.
class WorkoutReadinessBanner extends StatelessWidget {
  const WorkoutReadinessBanner({
    super.key,
    required this.readiness,
    this.compact = false,
    this.darkSurface = false,
  });

  final WorkoutReadiness readiness;
  final bool compact;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final accent = switch (readiness.level) {
      ReadinessLevel.high => AppTheme.primary,
      ReadinessLevel.moderate => AppTheme.orange,
      ReadinessLevel.recovery => AppTheme.danger,
    };

    final bgColor = darkSurface
        ? Colors.black.withValues(alpha: 0.62)
        : AppTheme.surfaceOf(context);
    final titleColor = darkSurface
        ? Colors.white
        : AppTheme.textPrimaryOf(context);
    final bodyColor = darkSurface
        ? Colors.white.withValues(alpha: 0.88)
        : AppTheme.textSecondaryOf(context);
    final borderColor = accent.withValues(alpha: darkSurface ? 0.55 : 0.35);

    final icon = switch (readiness.level) {
      ReadinessLevel.high => Icons.bolt_rounded,
      ReadinessLevel.moderate => Icons.shield_outlined,
      ReadinessLevel.recovery => Icons.spa_rounded,
    };

    final advices = _specificAdvices();

    return Container(
      padding: EdgeInsets.all(compact ? 11 : 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(compact ? 14 : 18),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: darkSurface
            ? null
            : AppTheme.softShadow(opacity: 0.05, blur: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 28 : 34,
                height: compact ? 28 : 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: darkSurface ? 0.25 : 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: compact ? 16 : 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Trạng thái sẵn sàng tập luyện',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12.5 : 13.5,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: darkSurface ? 0.25 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${readiness.score}/100 · ${readiness.level.label}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            advices.first,
            maxLines: compact ? 2 : 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11.5 : 12.5,
              height: 1.38,
              fontWeight: FontWeight.w600,
              color: bodyColor,
            ),
          ),
          if (!compact && advices.length > 1) ...[
            const SizedBox(height: 5),
            for (final extra in advices.skip(1).take(2))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• $extra',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: bodyColor,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<String> _specificAdvices() {
    final list = <String>[];
    if (readiness.avoidValsalvaWarning) {
      list.add(
        'Huyết áp đang cao: hãy giảm mức tạ Street-Lifting, tránh nín thở Valsalva khi gồng lực.',
      );
    }
    if (readiness.hypoglycemiaRiskWarning) {
      list.add(
        'Năng lượng hoặc đường huyết thấp: nên ăn nhẹ tinh bột trước khi tập nặng để tránh tụt đường huyết.',
      );
    }
    if (readiness.sleepHours != null && readiness.sleepHours! < 6.0) {
      list.add(
        'Giấc ngủ ngắn (${readiness.sleepHours!.toStringAsFixed(1)} giờ): ưu tiên bài giãn cơ, đi bộ nhẹ hoặc giảm khối lượng tập.',
      );
    }
    if (readiness.hrvMs != null && readiness.hrvMs! < 20.0) {
      list.add(
        'HRV thấp (${readiness.hrvMs!.round()} ms): ưu tiên phục hồi và kiểm soát nhịp thở.',
      );
    }
    if (list.isEmpty) {
      if (readiness.level == ReadinessLevel.high) {
        list.add(
          'Thể trạng ổn định: sẵn sàng tập đúng giáo án hôm nay hoặc thử thách cùng AI Coach Camera!',
        );
      } else {
        list.add(readiness.recommendation);
      }
    }
    return list;
  }
}
