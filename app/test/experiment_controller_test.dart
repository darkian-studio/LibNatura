import 'package:flutter_test/flutter_test.dart';
import 'package:libnatura/model/experiment_config.dart';
import 'package:libnatura/state/experiment_controller.dart';

import 'fake_engine.dart';

void main() {
  group('ExperimentController (engine test double)', () {
    late FakeEngine engine;
    late ExperimentController controller;

    setUp(() {
      engine = FakeEngine();
      controller = ExperimentController(engine: engine);
    });

    tearDown(() => controller.dispose());

    test('create -> ready with snapshot; step advances fixed timesteps', () {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      expect(controller.state, ExperimentState.ready);
      expect(controller.particles.length, 125);
      expect(controller.diagnostics!.stepCount, 0);

      controller.stepNow();
      expect(controller.state, ExperimentState.paused);
      expect(controller.diagnostics!.stepCount, controller.stepsPerTick);
      expect(
        controller.diagnostics!.time,
        closeTo(controller.stepsPerTick * 0.005, 1e-12),
      );
    });

    test('run advances via timer, pause stops it, reset zeroes it', () async {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      controller.run();
      expect(controller.state, ExperimentState.running);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      controller.pause();
      expect(controller.state, ExperimentState.paused);
      expect(
        controller.diagnostics!.stepCount,
        greaterThanOrEqualTo(controller.stepsPerTick),
      );

      controller.reset();
      expect(controller.state, ExperimentState.ready);
      expect(controller.diagnostics!.stepCount, 0);
      expect(controller.diagnostics!.time, 0);
    });

    test('engine numerical failure surfaces and blocks stepping til reset', () {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      engine.failOnStep = true;
      controller.stepNow();
      expect(controller.state, ExperimentState.failed);
      expect(controller.errorMessage, contains('zero separation'));

      // Still refused while failed.
      controller.stepNow();
      expect(controller.state, ExperimentState.failed);

      engine.failOnStep = false;
      controller.reset();
      expect(controller.state, ExperimentState.ready);
      expect(controller.errorMessage, isNull);
    });

    test('invalid config is refused before touching the engine', () {
      final bad = ExperimentConfig.example().copyWith(dt: -1);
      final error = controller.createExperiment(bad);
      expect(error, contains('Timestep dt'));
      expect(controller.state, ExperimentState.noExperiment);
      expect(controller.hasExperiment, isFalse);
    });

    test('discard releases the experiment', () {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      controller.discardExperiment();
      expect(controller.hasExperiment, isFalse);
      expect(controller.state, ExperimentState.noExperiment);
      expect(engine.particleCount, 0);
    });

    test('selection exposes the chosen particle', () {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      controller.selectParticle(3);
      expect(controller.selectedParticle!.id, 3);
      controller.selectParticle(null);
      expect(controller.selectedParticle, isNull);
    });

    test('recorded snapshot carries engine version and diagnostics', () {
      expect(controller.createExperiment(ExperimentConfig.example()), isNull);
      controller.stepNow();
      final recorded = controller.recordedSnapshot()!;
      expect(recorded['engineVersion'], 'fake-test-engine');
      expect(
        (recorded['diagnostics'] as Map)['stepCount'],
        controller.stepsPerTick,
      );
    });
  });

  test('unavailable engine is an explicit state, not a silent no-op', () {
    final c = ExperimentController(engineLoadError: 'lib missing');
    addTearDown(c.dispose);
    expect(c.state, ExperimentState.engineUnavailable);
    expect(c.engineAvailable, isFalse);
    expect(
      c.createExperiment(ExperimentConfig.example()),
      contains('lib missing'),
    );
  });
}
