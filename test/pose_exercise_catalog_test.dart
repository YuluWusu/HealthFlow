import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/features/pose_vision/data/pose_exercise_catalog.dart';
import 'package:healthcare/features/pose_vision/models/pose_exercise_config.dart';
import 'package:healthcare/features/pose_vision/models/pose_metrics.dart';
import 'package:healthcare/features/pose_vision/services/pose_engines.dart';
import 'package:healthcare/features/pose_vision/services/pose_voice_coach.dart';

void main() {
  group('PoseExerciseCatalog integrity', () {
    test('has 31 unique configs matching PoseExerciseType.values', () {
      expect(PoseExerciseType.values.length, 31);
      expect(PoseExerciseCatalog.allConfigs.length, 31);

      final seenTypes = <PoseExerciseType>{};
      final seenIds = <String>{};
      for (final cfg in PoseExerciseCatalog.allConfigs) {
        expect(seenTypes.add(cfg.type), isTrue, reason: 'Duplicate ${cfg.type}');
        expect(seenIds.add(cfg.type.id), isTrue, reason: 'Duplicate ${cfg.type.id}');
      }
      expect(seenTypes, PoseExerciseType.values.toSet());
    });

    test('group counts match 7 Push / 5 Pull / 7 Legs / 7 Core / 4 Cardio / 1 Skill', () {
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.push), 7);
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.pull), 5);
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.legs), 7);
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.core), 7);
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.conditioning), 4);
      expect(PoseExerciseCatalog.countForGroup(PoseExerciseGroup.skill), 1);
    });

    test('every configured faultKey resolves to a non-empty voice phrase', () {
      for (final cfg in PoseExerciseCatalog.allConfigs) {
        for (final rule in cfg.rules) {
          expect(
            PoseVoiceCoachService.phraseForFault(rule.faultKey),
            isNotNull,
            reason: 'Missing voice phrase for ${rule.faultKey}',
          );
        }
        for (final fk in <String?>[
          cfg.shallowFaultKey,
          cfg.fastDescentFaultKey,
          cfg.jumpFaultKey,
          cfg.spreadFaultKey,
        ]) {
          if (fk != null) {
            expect(
              PoseVoiceCoachService.phraseForFault(fk),
              isNotNull,
              reason: 'Missing voice phrase for $fk',
            );
          }
        }
      }
    });
  });

  group('RepEngine', () {
    final t0 = DateTime(2027, 1, 1, 8, 0, 0);

    test('inclinePushup counts rep and flags bent back (< 160°)', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.inclinePushup);
      final engine = RepEngine();

      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 165, bodyLineAngle: 172),
        now: t0,
      );
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 82, bodyLineAngle: 170),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      final downOut = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 80, bodyLineAngle: 148),
        now: t0.add(const Duration(milliseconds: 200)),
      );
      expect(downOut.stage, 'DOWN');
      expect(downOut.isGoodForm, isFalse);
      expect(downOut.faultKey, 'incline_pushup_back');

      final upOut = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 162, bodyLineAngle: 175),
        now: t0.add(const Duration(milliseconds: 500)),
      );
      expect(upOut.reps, 1);
      expect(upOut.isGoodForm, isTrue);
    });

    test('declinePushup warns when ankle is not above shoulder', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.declinePushup);
      final engine = RepEngine();

      final badFeet = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          elbowAngle: 160,
          bodyLineAngle: 170,
          primaryShoulderPos: Offset(100, 200),
          primaryAnklePos: Offset(300, 260), // Y lớn hơn = thấp hơn vai
        ),
        now: t0,
      );
      expect(badFeet.isGoodForm, isFalse);
      expect(badFeet.faultKey, 'decline_pushup_feet');

      final goodFeet = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          elbowAngle: 160,
          bodyLineAngle: 170,
          primaryShoulderPos: Offset(100, 200),
          primaryAnklePos: Offset(300, 140),
        ),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      expect(goodFeet.isGoodForm, isTrue);
    });

    test('diamondPushup flags wide hand spacing (> 0.4 * shoulderWidth)', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.diamondPushup);
      final engine = RepEngine();

      final wide = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          elbowAngle: 160,
          bodyLineAngle: 170,
          leftShoulderPos: Offset(100, 100),
          rightShoulderPos: Offset(200, 100),
          leftWristPos: Offset(100, 180),
          rightWristPos: Offset(190, 180), // ratio 0.9
        ),
        now: t0,
      );
      expect(wide.faultKey, 'diamond_pushup_hands');

      final tight = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          elbowAngle: 160,
          bodyLineAngle: 170,
          leftShoulderPos: Offset(100, 100),
          rightShoulderPos: Offset(200, 100),
          leftWristPos: Offset(140, 180),
          rightWristPos: Offset(165, 180), // ratio 0.25
        ),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      expect(tight.isGoodForm, isTrue);
    });

    test('pikePushup checks hip range 65..120 and straight knees', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.pikePushup);
      final engine = RepEngine();

      final badHip = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 160, hipAngle: 145, kneeAngle: 170),
        now: t0,
      );
      expect(badHip.faultKey, 'pike_pushup_hip');

      final badKnee = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 160, hipAngle: 95, kneeAngle: 135),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      expect(badKnee.faultKey, 'pike_pushup_knee');
    });

    test('parallelBarDips warns on shallow dip (100..125°)', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.parallelBarDips);
      final engine = RepEngine();

      engine.process(config: cfg, frame: const PoseFrameSnapshot(elbowAngle: 165), now: t0);
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 112),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      final shallow = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 140),
        now: t0.add(const Duration(milliseconds: 200)),
      );
      expect(shallow.reps, 0);
      expect(shallow.faultKey, 'dips_shallow');
    });

    test('negativePullup warns when eccentric descent < 3s and clears when >= 3s', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.negativePullup);
      final engine = RepEngine();

      // Fast drop (1.2s)
      engine.process(config: cfg, frame: const PoseFrameSnapshot(elbowAngle: 70), now: t0);
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 72),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      final fast = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 168),
        now: t0.add(const Duration(milliseconds: 1200)),
      );
      expect(fast.reps, 1);
      expect(fast.faultKey, 'negative_pullup_fast');

      // Controlled drop (3.5s)
      final t1 = t0.add(const Duration(seconds: 5));
      engine.process(config: cfg, frame: const PoseFrameSnapshot(elbowAngle: 72), now: t1);
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 74),
        now: t1.add(const Duration(milliseconds: 100)),
      );
      final slow = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(elbowAngle: 168),
        now: t1.add(const Duration(milliseconds: 3600)),
      );
      expect(slow.reps, 2);
      expect(slow.isGoodForm, isTrue);
      expect(slow.faultKey, isNull);
    });

    test('sumoSquat checks ankle stance ratio >= 1.5', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.sumoSquat);
      final engine = RepEngine();

      final narrow = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          kneeAngle: 165,
          leftShoulderPos: Offset(100, 100),
          rightShoulderPos: Offset(200, 100),
          leftAnklePos: Offset(100, 400),
          rightAnklePos: Offset(220, 400), // ratio 1.2
        ),
        now: t0,
      );
      expect(narrow.faultKey, 'sumo_squat_stance');
    });

    test('gluteBridge uses extendThenReturn on hip angle', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.gluteBridge);
      final engine = RepEngine();

      engine.process(config: cfg, frame: const PoseFrameSnapshot(hipAngle: 115), now: t0);
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(hipAngle: 170),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      final peak = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(hipAngle: 172),
        now: t0.add(const Duration(milliseconds: 200)),
      );
      expect(peak.stage, 'UP');

      final done = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(hipAngle: 118),
        now: t0.add(const Duration(milliseconds: 500)),
      );
      expect(done.reps, 1);
    });

    test('jumpingJacks checks ankle spread on peak and counts rep on return', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.jumpingJacks);
      final engine = RepEngine();

      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(shoulderAngle: 20),
        now: t0,
      );
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          shoulderAngle: 155,
          leftShoulderPos: Offset(100, 100),
          rightShoulderPos: Offset(200, 100),
          leftAnklePos: Offset(120, 400),
          rightAnklePos: Offset(190, 400), // narrow legs
        ),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(shoulderAngle: 158),
        now: t0.add(const Duration(milliseconds: 200)),
      );
      final closed = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(shoulderAngle: 25),
        now: t0.add(const Duration(milliseconds: 500)),
      );
      expect(closed.reps, 1);
      expect(closed.faultKey, 'jj_legs');
    });

    test('calfRaise counts heelLift peaks and checks knee straight (> 165°)', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.calfRaise);
      final engine = RepEngine();

      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(heelLiftRatio: 0.01, kneeAngle: 175),
        now: t0,
      );
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(heelLiftRatio: 0.12, kneeAngle: 175),
        now: t0.add(const Duration(milliseconds: 100)),
      );
      engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(heelLiftRatio: 0.14, kneeAngle: 174),
        now: t0.add(const Duration(milliseconds: 200)),
      );
      final done = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(heelLiftRatio: 0.01, kneeAngle: 175),
        now: t0.add(const Duration(milliseconds: 500)),
      );
      expect(done.reps, 1);
      expect(done.isGoodForm, isTrue);

      final bentKnee = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(heelLiftRatio: 0.05, kneeAngle: 150),
        now: t0.add(const Duration(milliseconds: 600)),
      );
      expect(bentKnee.faultKey, 'calf_raise_knee');
    });
  });

  group('HoldEngine', () {
    const dt = Duration(milliseconds: 250);

    test('deadHang counts hold when wrist above shoulder and elbow > 165°', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.deadHang);
      final engine = HoldEngine();

      final good = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          hasTorsoVisible: true,
          elbowAngle: 172,
          primaryWristPos: Offset(100, 80),
          primaryShoulderPos: Offset(100, 180),
        ),
        dt: dt,
      );
      expect(good.stage, 'HOLD');
      expect(good.holdDuration, dt);

      final bent = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          hasTorsoVisible: true,
          elbowAngle: 145,
          primaryWristPos: Offset(100, 80),
          primaryShoulderPos: Offset(100, 180),
        ),
        dt: dt,
      );
      expect(bent.stage, 'IDLE');
      expect(bent.faultKey, 'dead_hang_arms');
      expect(bent.holdDuration, dt); // paused
    });

    test('flexedArmHang checks elbow < 90° and nose above wrist', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.flexedArmHang);
      final engine = HoldEngine();

      final lowChin = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          hasTorsoVisible: true,
          elbowAngle: 75,
          nosePos: Offset(100, 120),
          primaryWristPos: Offset(100, 100),
        ),
        dt: dt,
      );
      expect(lowChin.faultKey, 'flexed_hang_chin');

      final good = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          hasTorsoVisible: true,
          elbowAngle: 75,
          nosePos: Offset(100, 80),
          primaryWristPos: Offset(100, 100),
        ),
        dt: dt,
      );
      expect(good.stage, 'HOLD');
      expect(good.holdDuration, dt);
    });

    test('wallSit distinguishes too low vs too high vs valid 80..105°', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.wallSit);
      final engine = HoldEngine();

      expect(
        engine.process(
          config: cfg,
          frame: const PoseFrameSnapshot(
            hasTorsoVisible: true,
            kneeAngle: 70,
            hipAngle: 90,
          ),
          dt: dt,
        ).faultKey,
        'wall_sit_too_low',
      );
      expect(
        engine.process(
          config: cfg,
          frame: const PoseFrameSnapshot(
            hasTorsoVisible: true,
            kneeAngle: 120,
            hipAngle: 90,
          ),
          dt: dt,
        ).faultKey,
        'wall_sit_too_high',
      );
      final good = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          hasTorsoVisible: true,
          kneeAngle: 92,
          hipAngle: 90,
        ),
        dt: dt,
      );
      expect(good.stage, 'HOLD');
      expect(good.holdDuration, dt);
    });

    test('sidePlank, hollowBodyHold, and supermanHold enforce rules', () {
      final sp = PoseExerciseCatalog.configFor(PoseExerciseType.sidePlank);
      final spEngine = HoldEngine();
      expect(
        spEngine.process(
          config: sp,
          frame: const PoseFrameSnapshot(
            hasTorsoVisible: true,
            bodyLineAngle: 170,
            horizonTiltAngle: 12,
            primaryShoulderPos: Offset(100, 200),
            primaryHipPos: Offset(200, 200),
            primaryElbowPos: Offset(108, 280),
          ),
          dt: dt,
        ).isGoodForm,
        isTrue,
      );

      final hb = PoseExerciseCatalog.configFor(PoseExerciseType.hollowBodyHold);
      final hbEngine = HoldEngine();
      expect(
        hbEngine.process(
          config: hb,
          frame: const PoseFrameSnapshot(
            hasTorsoVisible: true,
            hipAngle: 155,
            kneeAngle: 170,
            primaryHipPos: Offset(200, 300),
            primaryAnklePos: Offset(350, 240),
          ),
          dt: dt,
        ).stage,
        'HOLD',
      );

      final sm = PoseExerciseCatalog.configFor(PoseExerciseType.supermanHold);
      final smEngine = HoldEngine();
      expect(
        smEngine.process(
          config: sm,
          frame: const PoseFrameSnapshot(
            hasTorsoVisible: true,
            hipAngle: 155,
            primaryShoulderPos: Offset(100, 220),
            primaryHipPos: Offset(200, 280),
            primaryAnklePos: Offset(320, 230),
          ),
          dt: dt,
        ).stage,
        'HOLD',
      );
    });
  });

  group('AlternatingEngine', () {
    test('mountainClimbers counts left/right independently and checks hip height', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.mountainClimbers);
      final engine = AlternatingEngine();

      final r1 = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          leftHipAngle: 82,
          rightHipAngle: 165,
          horizonTiltAngle: 18,
        ),
      );
      expect(r1.reps, 1);
      expect(r1.isGoodForm, isTrue);

      final r2 = engine.process(
        config: cfg,
        frame: const PoseFrameSnapshot(
          leftHipAngle: 150,
          rightHipAngle: 88,
          horizonTiltAngle: 42, // butt too high
        ),
      );
      expect(r2.reps, 2);
      expect(r2.faultKey, 'mc_hip_high');
    });

    test('highKnees counts alternating knee drives', () {
      final cfg = PoseExerciseCatalog.configFor(PoseExerciseType.highKnees);
      final engine = AlternatingEngine();

      expect(
        engine.process(
          config: cfg,
          frame: const PoseFrameSnapshot(
            leftHipAngle: 92,
            rightHipAngle: 170,
            horizonTiltAngle: 82,
          ),
        ).reps,
        1,
      );
      expect(
        engine.process(
          config: cfg,
          frame: const PoseFrameSnapshot(
            leftHipAngle: 168,
            rightHipAngle: 94,
            horizonTiltAngle: 82,
          ),
        ).reps,
        2,
      );
    });
  });
}
