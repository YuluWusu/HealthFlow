import 'package:flutter/material.dart';

import '../../data/health_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/health_metric.dart';
import '../../models/user.dart';
import '../health_visuals.dart';

/// Tab D – Lịch sử chỉ số sức khỏe đầy đủ:
/// Tìm kiếm, lọc theo loại chỉ số, lọc theo khoảng thời gian, sắp xếp
/// mới nhất / cũ nhất, hiển thị nguồn dữ liệu (`sourceLabel`), sửa & xóa có xác nhận.
class HealthHistoryTab extends StatefulWidget {
  const HealthHistoryTab({
    super.key,
    required this.health,
    required this.user,
    required this.metricColor,
    required this.metricIcon,
    required this.onAddMetric,
    required this.onEditMetric,
    required this.onDeleteMetric,
  });

  final HealthRepository health;
  final User? user;
  final Color Function(HealthMetricType type) metricColor;
  final IconData Function(HealthMetricType type) metricIcon;
  final VoidCallback onAddMetric;
  final ValueChanged<HealthMetric> onEditMetric;
  final ValueChanged<HealthMetric> onDeleteMetric;

  @override
  State<HealthHistoryTab> createState() => _HealthHistoryTabState();
}

enum _HistoryPeriod {
  all('Tất cả', null),
  days7('7 ngày', 7),
  days30('30 ngày', 30),
  days90('3 tháng', 90),
  year1('1 năm', 365);

  const _HistoryPeriod(this.label, this.days);
  final String label;
  final int? days;
}

class _HealthHistoryTabState extends State<HealthHistoryTab> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  HealthMetricType? _selectedType; // null = Tất cả
  _HistoryPeriod _period = _HistoryPeriod.all;
  bool _newestFirst = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime date) {
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    if (isToday) return 'Hôm nay, $time';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}, $time';
  }

  List<HealthMetric> _filteredMetrics() {
    final q = _query.trim().toLowerCase();
    final cutoff = _period.days == null
        ? null
        : DateTime.now().subtract(Duration(days: _period.days!));

    final list = widget.health.metrics.where((m) {
      if (m.type.isDerived) return false;
      if (_selectedType != null && m.type != _selectedType) return false;
      if (cutoff != null && m.recordedAt.isBefore(cutoff)) return false;
      if (q.isNotEmpty) {
        final haystack =
            '${m.type.label} ${m.displayValue} ${m.note} ${m.sourceLabel}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();

    list.sort(
      (a, b) => _newestFirst
          ? b.recordedAt.compareTo(a.recordedAt)
          : a.recordedAt.compareTo(b.recordedAt),
    );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final allNonDerived = widget.health.metrics
        .where((m) => !m.type.isDerived)
        .toList(growable: false);

    if (allNonDerived.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HealthEmptyArt(size: 120),
              const SizedBox(height: 16),
              const Text(
                'Chưa có lần ghi nhận nào. Hãy thêm chỉ số đầu tiên của bạn.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.5, color: Colors.white70),
              ),
              const SizedBox(height: 16),
              HFPrimaryButton(
                label: 'Thêm chỉ số',
                icon: Icons.add_rounded,
                onPressed: widget.onAddMetric,
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredMetrics();
    final isDark = HFColors.isDark(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        // Thanh tìm kiếm & nút sắp xếp
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(
                  fontSize: 13.5,
                  color: HFColors.textPrimaryOf(context),
                ),
                decoration: InputDecoration(
                  hintText: 'Tìm loại chỉ số, giá trị, ghi chú, nguồn...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: HFColors.surfaceOf(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: HFRadius.medium,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: _newestFirst ? 'Mới nhất trước' : 'Cũ nhất trước',
              child: HFIconButton(
                icon: _newestFirst
                    ? Icons.south_rounded
                    : Icons.north_rounded,
                size: 46,
                onPressed: () =>
                    setState(() => _newestFirst = !_newestFirst),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Lọc loại chỉ số
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _FilterChipItem(
                label: 'Tất cả',
                selected: _selectedType == null,
                onTap: () => setState(() => _selectedType = null),
              ),
              for (final t in HealthMetricType.userEntered)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _FilterChipItem(
                    label: t.label,
                    selected: _selectedType == t,
                    onTap: () => setState(() => _selectedType = t),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Lọc khoảng thời gian & tổng số kết quả
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final p in _HistoryPeriod.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _FilterChipItem(
                          label: p.label,
                          selected: _period == p,
                          compact: true,
                          onTap: () => setState(() => _period = p),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${filtered.length} bản ghi',
              style: const TextStyle(
                fontFamily: HFTypography.fontFamily,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          HFElevatedCard(
            radius: HFRadius.lg,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  Icons.filter_alt_off_rounded,
                  size: 36,
                  color: HFColors.textSecondaryOf(context),
                ),
                const SizedBox(height: 8),
                Text(
                  'Không tìm thấy bản ghi phù hợp bộ lọc.',
                  textAlign: TextAlign.center,
                  style: HFTypography.bodyMedium(context),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _selectedType = null;
                      _period = _HistoryPeriod.all;
                    });
                  },
                  child: const Text('Xóa bộ lọc'),
                ),
              ],
            ),
          )
        else
          for (final metric in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HFElevatedCard(
                radius: HFRadius.md,
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: widget
                            .metricColor(metric.type)
                            .withValues(alpha: isDark ? 0.22 : 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.metricIcon(metric.type),
                        color: widget.metricColor(metric.type),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  metric.type.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: HFTypography.subheading(context)
                                      .copyWith(fontSize: 14.5),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                metric.displayValue,
                                style: HFTypography.numericSmall(
                                  context,
                                  color: widget.metricColor(metric.type),
                                ).copyWith(fontSize: 14),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _formatDateTime(metric.recordedAt),
                                style: HFTypography.caption(context)
                                    .copyWith(fontSize: 11.5),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : HFColors.softMint,
                                  borderRadius: HFRadius.full,
                                ),
                                child: Text(
                                  metric.sourceLabel,
                                  style: HFTypography.caption(
                                    context,
                                    color: HFColors.primaryOf(context),
                                  ).copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (metric.note.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              metric.note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: HFTypography.caption(context).copyWith(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (widget.user != null) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Sửa bản ghi',
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () => widget.onEditMetric(metric),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Xóa bản ghi',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: HFColors.danger,
                          size: 19,
                        ),
                        onPressed: () => widget.onDeleteMetric(metric),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        const SizedBox(height: 8),
        HFPrimaryButton(
          label: 'Thêm chỉ số',
          icon: Icons.add_rounded,
          expand: true,
          onPressed: widget.onAddMetric,
        ),
      ],
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: HFMotion.of(context, HFMotion.instant),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 4 : 6,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? Colors.white
              : Colors.white.withValues(alpha: 0.16),
          borderRadius: HFRadius.full,
          border: Border.all(
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.24),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: HFTypography.fontFamily,
            fontSize: compact ? 11 : 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? HFColors.deepEmerald : Colors.white,
          ),
        ),
      ),
    );
  }
}
