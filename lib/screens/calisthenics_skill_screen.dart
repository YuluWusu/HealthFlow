import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/workout_repository.dart';
import '../models/calisthenics_models.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import 'calisthenics_timer_screen.dart';

/// Màn hình lộ trình Kỹ năng 5 bước — giao diện sáng, gọn chữ, dễ nhìn.
class CalisthenicsSkillScreen extends StatelessWidget {
  const CalisthenicsSkillScreen({
    super.key,
    required this.repository,
    required this.tree,
  });

  final WorkoutRepository repository;
  final CalisthenicsSkillTree tree;

  @override
  Widget build(BuildContext context) {
    final accent = Color(tree.accentColorValue);
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final user = AuthScope.of(context).currentUser;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        toolbarHeight: isLandscape ? 46 : kToolbarHeight,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          tree.name,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: repository,
          builder: (context, _) {
            final records = repository.calisthenicsRecords;
            final unlockedCount = records.unlockedCountForTree(tree);

            final headerCard = Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: AppTheme.softShadow(opacity: 0.04),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          tree.imageAsset,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tree.vietnameseTitle,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tree.summary,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: unlockedCount / tree.steps.length,
                            minHeight: 7,
                            backgroundColor: accent.withValues(alpha: 0.12),
                            valueColor: AlwaysStoppedAnimation(accent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '$unlockedCount/${tree.steps.length} bước',
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

            final stepWidgets = [
              for (final step in tree.steps)
                _ProgressionStepCard(
                  step: step,
                  accent: accent,
                  unlocked: records.isUnlocked(step.id),
                  onToggleUnlock: user == null
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          AudioService().playTap();
                          repository.toggleSkillStepUnlocked(user.id, step.id);
                        },
                  onTrainStep: () {
                    AudioService().playTap();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CalisthenicsTimerScreen(
                          repository: repository,
                          initialMode: step.isHold
                              ? CalisthenicsMode.staticHold
                              : CalisthenicsMode.emom,
                          initialMovementName: step.name,
                          initialTargetValue: step.targetValue,
                          prKey: tree.prKey,
                          met: step.met,
                        ),
                      ),
                    );
                  },
                ),
            ];

            if (isLandscape) {
              return AdaptiveTwoPane(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                leftFlex: 5,
                rightFlex: 6,
                left: headerCard,
                right: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: stepWidgets,
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                headerCard,
                const SizedBox(height: 16),
                ...stepWidgets,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProgressionStepCard extends StatelessWidget {
  const _ProgressionStepCard({
    required this.step,
    required this.accent,
    required this.unlocked,
    required this.onToggleUnlock,
    required this.onTrainStep,
  });

  final SkillProgressionStep step;
  final Color accent;
  final bool unlocked;
  final VoidCallback? onToggleUnlock;
  final VoidCallback onTrainStep;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unlocked ? accent : Colors.transparent,
          width: 1.4,
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: unlocked ? accent : accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: unlocked
                    ? const Icon(Icons.check_rounded,
                        color: Colors.white, size: 17)
                    : Text(
                        '${step.level}',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.name,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                step.targetStandard,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (step.formCues.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              step.formCues.first,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: onTrainStep,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text(
                  'Tập ngay',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (onToggleUnlock != null)
                OutlinedButton.icon(
                  onPressed: onToggleUnlock,
                  icon: Icon(
                    unlocked
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                  ),
                  label: Text(
                    unlocked ? 'Đã đạt' : 'Đánh dấu đạt',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        unlocked ? accent : AppTheme.textSecondary,
                    side: BorderSide(
                      color: unlocked ? accent : Colors.black12,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bảng Kỷ lục cá nhân (sáng, tối giản).
Future<void> showCalisthenicsPrBoardSheet(
  BuildContext context,
  WorkoutRepository repository,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CalisthenicsPrBoardSheet(repository: repository),
  );
}

class _CalisthenicsPrBoardSheet extends StatelessWidget {
  const _CalisthenicsPrBoardSheet({required this.repository});

  final WorkoutRepository repository;

  Future<void> _editPr(
    BuildContext context,
    PrDefinition def,
    int current,
    String userId,
  ) async {
    final updated = await showDialog<int>(
      context: context,
      builder: (_) => _EditPrDialog(definition: def, initialValue: current),
    );
    if (updated == null || !context.mounted) return;
    final isNew = await repository.updatePersonalRecord(
      userId,
      key: def.key,
      value: updated,
      isHold: def.isHold,
    );
    if (isNew) {
      await AudioService().playSuccess();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final records = repository.calisthenicsRecords;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          builder: (context, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Kỷ lục cá nhân',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                for (final def in CalisthenicsCatalog.prDefinitions)
                  Builder(
                    builder: (context) {
                      final val =
                          records.valueOf(def.key, isHold: def.isHold);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          onTap: user == null
                              ? null
                              : () => _editPr(context, def, val, user.id),
                          title: Text(
                            def.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            def.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          trailing: Text(
                            val > 0 ? def.formatValue(val) : 'Nhập >',
                            style: TextStyle(
                              color: val > 0
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _EditPrDialog extends StatefulWidget {
  const _EditPrDialog({
    required this.definition,
    required this.initialValue,
  });

  final PrDefinition definition;
  final int initialValue;

  @override
  State<_EditPrDialog> createState() => _EditPrDialogState();
}

class _EditPrDialogState extends State<_EditPrDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.initialValue > 0 ? '${widget.initialValue}' : '',
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_ctrl.text.trim());
    if (parsed == null || parsed < 0 || parsed > 5000) return;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.definition.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText:
              widget.definition.isHold ? 'Số giây giữ được' : 'Số lần tối đa',
          suffixText: widget.definition.isHold ? 'giây' : 'lần',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
