import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/calisthenics_catalog.dart';
import 'package:healthcare/data/exercise_catalog_source.dart';
import 'package:healthcare/data/leverage_progression_graph.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/calisthenics_models.dart';
import 'package:healthcare/screens/calisthenics_guides_screen.dart';
import 'package:healthcare/screens/calisthenics_level_test_sheet.dart';
import 'package:healthcare/screens/calisthenics_toolkit_sheet.dart';
import 'package:healthcare/screens/exercise_detail_sheet.dart';
import 'package:healthcare/screens/leverage_roadmap_screen.dart';
import 'package:healthcare/theme/app_theme.dart';
import 'package:healthcare/widgets/workout_dashboard/workout_drawer.dart';

void main() {
  group('LeverageBiomechanics & Grading (A–H+)', () {
    test('Full Planche is anchored at LDI 100 / Grade F', () {
      final fp = ExerciseCatalogSource.instance.byId('full_planche');
      expect(fp, isNotNull);
      final meta = LeverageProgressionGraph.metaFor(fp!);
      expect(meta.baseLdi, 100);
      expect(meta.grade, LeverageGrade.f);
    });

    test('Taller height increases horizontal lever torque more strongly', () {
      final shorter = LeverageBiomechanics.computePersonalLdi(
        baseLdi: 100,
        pattern: MovementPattern.horizontalPush,
        isStraightArmOrHorizontalLever: true,
        heightCm: 165,
        weightKg: 68,
      );
      final taller = LeverageBiomechanics.computePersonalLdi(
        baseLdi: 100,
        pattern: MovementPattern.horizontalPush,
        isStraightArmOrHorizontalLever: true,
        heightCm: 185,
        weightKg: 68,
      );
      expect(taller.effectiveLdi, greaterThan(shorter.effectiveLdi));
      expect(taller.torqueDeltaPercent, greaterThan(0));
      expect(shorter.torqueDeltaPercent, lessThan(0));
    });

    test('Heavier body mass and added weight increase vertical pull/dip LDI', () {
      final light = LeverageBiomechanics.computePersonalLdi(
        baseLdi: 24,
        pattern: MovementPattern.verticalPull,
        isStraightArmOrHorizontalLever: false,
        heightCm: 172,
        weightKg: 60,
      );
      final weighted = LeverageBiomechanics.computePersonalLdi(
        baseLdi: 24,
        pattern: MovementPattern.verticalPull,
        isStraightArmOrHorizontalLever: false,
        heightCm: 172,
        weightKg: 75,
        addedWeightKg: 15,
      );
      expect(weighted.effectiveLdi, greaterThan(light.effectiveLdi));
    });

    test('Readiness status maps Green / Amber / Coral accurately', () {
      expect(
        LeverageBiomechanics.evaluateReadiness(
          exerciseGrade: LeverageGrade.b,
          userPillarGrade: LeverageGrade.b,
        ),
        ProgressionReadiness.mastered,
      );
      expect(
        LeverageBiomechanics.evaluateReadiness(
          exerciseGrade: LeverageGrade.bPlus,
          userPillarGrade: LeverageGrade.b,
        ),
        ProgressionReadiness.nextMilestone,
      );
      expect(
        LeverageBiomechanics.evaluateReadiness(
          exerciseGrade: LeverageGrade.f,
          userPillarGrade: LeverageGrade.b,
        ),
        ProgressionReadiness.needsFoundation,
      );
    });
  });

  group('Calisthenics Catalog & LeverageProgressionGraph Integrity', () {
    test('Catalog expanded beyond 150 unique exercises with valid assets', () {
      final all = ExerciseCatalogSource.instance.all;
      expect(all.length, greaterThanOrEqualTo(155));
      final ids = <String>{};
      for (final ex in all) {
        expect(ids.add(ex.id), isTrue, reason: 'Duplicate ID: ${ex.id}');
        expect(
          File(ex.imageAsset).existsSync(),
          isTrue,
          reason: 'Missing asset for ${ex.id}: ${ex.imageAsset}',
        );
      }
    });

    test('All 166 exercises have valid LeverageNodeMeta and zero broken links',
        () {
      final all = ExerciseCatalogSource.instance.all;
      final idSet = {for (final e in all) e.id};

      for (final ex in all) {
        final meta = LeverageProgressionGraph.metaFor(ex);
        expect(meta.exerciseId, ex.id);
        expect(meta.baseLdi, greaterThan(0));
        expect(meta.regressionId, isNot(equals(ex.id)));
        expect(meta.progressionId, isNot(equals(ex.id)));
        if (meta.regressionId != null) {
          expect(
            idSet.contains(meta.regressionId),
            isTrue,
            reason: 'Broken regressionId ${meta.regressionId} on ${ex.id}',
          );
        }
        if (meta.progressionId != null) {
          expect(
            idSet.contains(meta.progressionId),
            isTrue,
            reason: 'Broken progressionId ${meta.progressionId} on ${ex.id}',
          );
        }
        for (final pid in meta.prerequisiteIds) {
          expect(
            pid,
            isNot(equals(ex.id)),
            reason: 'Self-loop prerequisite on ${ex.id}',
          );
          expect(
            idSet.contains(pid),
            isTrue,
            reason: 'Broken prerequisiteId $pid on ${ex.id}',
          );
        }
      }
    });

    test('All 6 chains contain unique valid exercise IDs', () {
      expect(LeverageProgressionGraph.chains.length, 6);
      for (final chain in LeverageProgressionGraph.chains) {
        final seen = <String>{};
        for (final id in chain.exerciseIds) {
          expect(
            seen.add(id),
            isTrue,
            reason: 'Duplicate $id in chain ${chain.id}',
          );
          expect(
            ExerciseCatalogSource.instance.byId(id),
            isNotNull,
            reason: 'Missing $id in chain ${chain.id}',
          );
        }
      }
    });

    test('All 12 static + 4 dynamic skill trees have >=3 drills per step & valid assets',
        () {
      expect(CalisthenicsCatalog.staticSkillTrees.length, 12);
      expect(CalisthenicsCatalog.dynamicSkillTrees.length, 4);
      var totalSteps = 0;
      for (final tree in CalisthenicsCatalog.skillTrees) {
        expect(
          File(tree.imageAsset).existsSync(),
          isTrue,
          reason: 'Missing tree asset for ${tree.id}: ${tree.imageAsset}',
        );
        for (final step in tree.steps) {
          totalSteps++;
          expect(
            ExerciseCatalogSource.instance.byId(step.exerciseId),
            isNotNull,
            reason:
                'Missing step exerciseId ${step.exerciseId} in tree ${tree.id}',
          );
          final plan = step.buildDayPlan(1);
          expect(
            plan.exercises.length,
            greaterThanOrEqualTo(3),
            reason: 'Step ${step.id} should have >=3 concrete drills',
          );
          for (final d in plan.exercises) {
            expect(
              File(d.imageAsset).existsSync(),
              isTrue,
              reason: 'Missing drill asset ${d.imageAsset} in ${step.id}',
            );
          }
        }
      }
      expect(totalSteps, 95);
    });

    test('All 5 visual branching trees & 2D Master Graph reference valid unique exercises',
        () {
      expect(LeverageProgressionGraph.visualTrees.length, 5);
      for (final tree in LeverageProgressionGraph.visualTrees) {
        final seen = <String>{};
        for (final tier in tree.tiers) {
          for (final id in tier.nodeIds) {
            expect(seen.add(id), isTrue, reason: 'Duplicate $id in ${tree.title}');
            final ex = ExerciseCatalogSource.instance.byId(id);
            expect(ex, isNotNull, reason: 'Missing $id in ${tree.title}');
            final session =
                LeverageProgressionGraph.buildSessionForExercise(ex!);
            expect(session.exercises.length, greaterThanOrEqualTo(3));
          }
        }
      }

      final nodeIds = <String>{};
      for (final n in LeverageProgressionGraph.master2dNodes) {
        expect(nodeIds.add(n.exerciseId), isTrue,
            reason: 'Duplicate 2D node ${n.exerciseId}');
        expect(ExerciseCatalogSource.instance.byId(n.exerciseId), isNotNull);
      }
      for (final edge in LeverageProgressionGraph.master2dEdges) {
        expect(nodeIds.contains(edge.fromId), isTrue,
            reason: 'Missing 2D edge fromId ${edge.fromId}');
        expect(nodeIds.contains(edge.toId), isTrue,
            reason: 'Missing 2D edge toId ${edge.toId}');
      }

      final suppIds = {
        for (final p in CalisthenicsCatalog.supplementaryWorkouts) p.id,
      };
      expect(
        suppIds,
        containsAll(<String>[
          'supp-dynamic-swing-360',
          'supp-dynamic-ollie-hops',
          'supp-dynamic-giant-circle',
          'supp-dynamic-geinger-release',
        ]),
      );
    });

    test('saveCalisthenicsLevelTest unlocks matching skill steps and builds 4 personal workouts',
        () async {
      final repo = WorkoutRepository();
      await repo.saveCalisthenicsLevelTest('u_test', {
        LeveragePillar.push: LeverageGrade.c,
        LeveragePillar.pull: LeverageGrade.bPlus,
        LeveragePillar.core: LeverageGrade.b,
        LeveragePillar.legs: LeverageGrade.b,
      });

      final records = repo.calisthenicsRecords;
      expect(records.hasCompletedLevelTest, isTrue);
      // Should unlock steps at or below selected pillar grade
      final pushTree =
          CalisthenicsCatalog.staticSkillTrees.firstWhere((t) => t.id == 'hspu_90deg');
      expect(records.isUnlocked(pushTree.coreSteps.first.id), isTrue);

      final personal = CalisthenicsCatalog.personalLevelWorkoutsFor(records);
      expect(personal.length, 4);
      for (final p in personal) {
        expect(p.exercises.length, greaterThanOrEqualTo(3));
      }
    });
  });

  group('CalisthenicsRecords Level Test Persistence', () {
    test('Encodes and decodes pillar grades accurately and preserves legacy',
        () {
      const legacy = CalisthenicsRecords(
        maxReps: {'pullup': 12, 'pushup': 25},
        unlockedSteps: {'planche_1_tuck'},
      );
      final decodedLegacy = CalisthenicsRecords.decode(legacy.encode());
      expect(decodedLegacy.hasCompletedLevelTest, isFalse);
      expect(decodedLegacy.effectiveGradeFor(LeveragePillar.pull),
          LeverageGrade.b);

      final updated = decodedLegacy.withLevelTestGrades({
        LeveragePillar.push: LeverageGrade.cPlus,
        LeveragePillar.pull: LeverageGrade.c,
        LeveragePillar.core: LeverageGrade.bPlus,
        LeveragePillar.legs: LeverageGrade.b,
      });
      final roundTrip = CalisthenicsRecords.decode(updated.encode());
      expect(roundTrip.hasCompletedLevelTest, isTrue);
      expect(roundTrip.testedGradeFor(LeveragePillar.push),
          LeverageGrade.cPlus);
      expect(
          roundTrip.testedGradeFor(LeveragePillar.pull), LeverageGrade.c);
      expect(roundTrip.testedGradeFor(LeveragePillar.core),
          LeverageGrade.bPlus);
      expect(
          roundTrip.testedGradeFor(LeveragePillar.legs), LeverageGrade.b);
      expect(roundTrip.maxReps['pullup'], 12);
    });
  });

  group('UI Rendering Smoke Tests (Light & Dark Mode)', () {
    testWidgets('LeverageRoadmapScreen renders 5 tabs & switches to 2D Master Graph',
        (tester) async {
      final repo = WorkoutRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: LeverageRoadmapScreen(workout: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sơ đồ cây kỹ năng'), findsOneWidget);
      expect(find.byKey(const ValueKey('tree_tab_push')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree_tab_dynamic')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree_node_wall_pushups')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tree_tab_dynamic')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tree_node_hook_grip_hang')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('toggle_2d_graph_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('master_2d_interactive_viewer')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CalisthenicsGuidesScreen, ToolkitSheet & WorkoutDrawer render cleanly',
        (tester) async {
      final repo = WorkoutRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: CalisthenicsGuidesScreen(workout: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cẩm nang Calisthenics'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: const CalisthenicsToolkitSheet(),
            endDrawer: WorkoutDrawer(workout: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Công cụ Đòn bẩy & Tạ 1RM'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('toolkit_tab_1')));
      await tester.pumpAndSettle();
      expect(find.text('1RM Tạ đeo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CalisthenicsLevelTestSheet renders 4-tab picker cleanly in light mode',
        (tester) async {
      final repo = WorkoutRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CalisthenicsLevelTestSheet(workout: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chọn mốc kỹ năng'), findsOneWidget);
      expect(find.byKey(const ValueKey('save_level_test_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ExerciseDetailSheet displays leverage card and chain links safely without AppScope',
        (tester) async {
      final tuck = ExerciseCatalogSource.instance.byId('tuck_planche_hold')!;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showExerciseDetailSheet(
                  context,
                  exercise: tuck,
                  userWeightKg: 70,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Hạng C'), findsOneWidget);
      expect(find.text('Bước dễ hơn'), findsOneWidget);
      expect(find.text('Bước nâng cấp'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
