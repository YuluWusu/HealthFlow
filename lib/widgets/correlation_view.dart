import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/app_scope.dart';
import '../theme/app_theme.dart';
import '../utils/health_correlations.dart';
import '../models/health_metric.dart';
import '../utils/recorded_data.dart';

Future<void> showCorrelations(BuildContext context, String userId) async {
  final app = AppScope.of(context);
  final now = DateTime.now();
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final start = DateTime(now.year, now.month, now.day - 59);
  final records = RecordedData(userId, now, from: start);
  final metrics = records.metrics(app.health.metrics);
  final minutes = <DateTime, double>{};
  for (final w in records.workouts(app.workout.allLogs)) {
    final date = day(w.completedAt);
    minutes[date] = (minutes[date] ?? 0) + w.effectiveSeconds / 60;
  }
  final nutrition = app.nutrition.entriesInRange(userId, start, now);
  final sleep = HealthCorrelations.daily(metrics, HealthMetricType.sleep);
  final weight = HealthCorrelations.daily(metrics, HealthMetricType.weight);
  final pulse = HealthCorrelations.daily(metrics, HealthMetricType.heartRate);
  String date(DateTime d) => '${d.day}/${d.month}/${d.year}';
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: AppTheme.backgroundOf(context),
        body: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff247e60), Color(0xff0b382e)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 18),
                  child: Column(
                    children: [
                      const Row(
                        children: [
                          BackButton(color: Colors.white),
                          Expanded(
                            child: Text(
                              'Tương quan trong 60 ngày',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 13),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${date(start)} – ${date(now)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Mỗi chấm là một ngày có đủ hai chỉ số. Chạm vào chấm để xem ngày và giá trị.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(height: 1.5),
                    ),
                    _Plot(0, sleep, pulse),
                    _Plot(1, sleep, minutes),
                    FutureBuilder(
                      future: nutrition,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Text(
                            'Không tải được nhật ký dinh dưỡng.',
                          );
                        }
                        if (!snapshot.hasData) {
                          return const LinearProgressIndicator();
                        }
                        final totals = records.calories(snapshot.data!);
                        return _Plot(
                          2,
                          totals.map((d, kcal) => MapEntry(d, kcal.toDouble())),
                          weight,
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Hệ số Pearson r nằm trong khoảng −1 đến 1. Giá trị gần 0 cho thấy ít liên hệ tuyến tính. Tương quan không chứng minh nguyên nhân.',
                      style: TextStyle(fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Plot extends StatelessWidget {
  const _Plot(this.kind, this.x, this.y);
  final int kind;
  final Map<DateTime, double> x, y;
  @override
  Widget build(BuildContext context) {
    final dates = x.keys.where(y.containsKey).toList()..sort();
    final n = dates.length;
    const min = HealthCorrelations.minPairs;
    final accent = [
      const Color(0xffc84665),
      AppTheme.primaryDark,
      const Color(0xff5e52ad),
    ][kind];
    final title = [
      'Giấc ngủ và nhịp tim',
      'Giấc ngủ và tập luyện',
      'Calo và cân nặng',
    ][kind];
    final hint = [
      'Ghi giấc ngủ và nhịp tim trong cùng ngày.',
      'Ghi giấc ngủ vào những ngày bạn có tập luyện.',
      'Ghi bữa ăn và cân nặng trong cùng ngày.',
    ][kind];
    final xName = kind == 2 ? 'Calo nạp (kcal)' : 'Giấc ngủ (giờ)';
    final yName = ['Nhịp tim (bpm)', 'Tập luyện (phút)', 'Cân nặng (kg)'][kind];
    final xs = [for (final d in dates) x[d]!],
        ys = [for (final d in dates) y[d]!];
    final r = n < min ? null : HealthCorrelations.pearson(xs, ys);
    final dark = AppTheme.isDark(context);
    final ink = dark ? Color.lerp(accent, Colors.white, .55)! : accent;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: ink.withValues(alpha: .11),
                child: Icon(
                  [
                    Icons.favorite_rounded,
                    Icons.fitness_center_rounded,
                    Icons.monitor_weight_outlined,
                  ][kind],
                  color: ink,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppTheme.textPrimaryOf(context),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      n < min
                          ? '$n / $min ngày có đủ dữ liệu'
                          : '$n ngày có đủ dữ liệu',
                      style: TextStyle(fontSize: 12, color: ink),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (n < min) ...[
            Row(
              children: [
                for (int i = 0; i < min; i++)
                  Expanded(
                    child: Container(
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: i < n ? ink : ink.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Cần thêm ${min - n} ngày. $hint',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            if (n > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Gần nhất · ${dates.last.day}/${dates.last.month}    ${xs.last.toStringAsFixed(kind == 2 ? 0 : 1)} ${kind == 2 ? "kcal" : "giờ"}  ·  ${ys.last.toStringAsFixed(kind == 2 ? 1 : 0)} ${["bpm", "phút", "kg"][kind]}',
                  style: TextStyle(fontSize: 12, color: ink),
                ),
              ),
          ],
          if (n >= 2) ...[
            const SizedBox(height: 8),
            Text(
              yName,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            _Scatter(dates, xs, ys, ink),
            Center(
              child: Text(
                xName,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (n >= min)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                r == null
                    ? 'Một chỉ số không thay đổi nên chưa tính được r.'
                    : 'r = ${r.toStringAsFixed(2)}   ·   ${r.abs() < .3
                          ? "Liên hệ yếu"
                          : r > 0
                          ? "Cùng chiều"
                          : "Ngược chiều"}',
                style: TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Scatter extends StatelessWidget {
  const _Scatter(this.dates, this.xs, this.ys, this.color);
  final List<DateTime> dates;
  final List<double> xs, ys;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final xmin = xs.reduce(math.min), ymin = ys.reduce(math.min);
    final dx = math.max(xs.reduce(math.max) - xmin, .4),
        dy = math.max(ys.reduce(math.max) - ymin, .4);
    String fmt(double v) => v.toStringAsFixed(v.abs() >= 1000 ? 0 : 1);
    const style = TextStyle(fontSize: 10);
    return SizedBox(
      height: 182,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth - 68;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (int j = 0; j <= 4; j++) ...[
                Positioned(
                  top: 18 + j * 33,
                  left: 42,
                  right: 20,
                  child: Divider(
                    height: 1,
                    color: Theme.of(context).dividerColor
                        .withValues(alpha: .15),
                  ),
                ),
                Positioned(
                  top: 10 + j * 33,
                  left: 0,
                  width: 36,
                  child: Text(
                    fmt(ymin + dy * (4 - j) / 4),
                    textAlign: TextAlign.right,
                    style: style,
                  ),
                ),
                Positioned(
                  top: 161,
                  left: 22 + w * j / 4,
                  width: 40,
                  child: Text(
                    fmt(xmin + dx * j / 4),
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                ),
              ],
              for (int i = 0; i < dates.length; i++)
                Positioned(
                  left: 30 + w * (xs[i] - xmin) / dx,
                  top: 138 - 132 * (ys[i] - ymin) / dy,
                  child: Tooltip(
                    triggerMode: TooltipTriggerMode.tap,
                    message:
                        '${dates[i].day}/${dates[i].month}   ·   ${fmt(xs[i])}   /   ${fmt(ys[i])}',
                    child: SizedBox.square(
                      dimension: 24,
                      child: Center(
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: .85),
                            border: Border.all(
                              color: AppTheme.surfaceOf(context),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
