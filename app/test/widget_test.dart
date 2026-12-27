import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libnatura/main.dart';
import 'package:libnatura/state/experiment_controller.dart';

import 'fake_engine.dart';

/// Widget tests drive the real UI against the engine test double
/// (see fake_engine.dart). They assert presentation/plumbing only:
/// configuration, controls, state labels and error surfacing.
void main() {
  Future<ExperimentController> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = ExperimentController(engine: FakeEngine());
    addTearDown(controller.dispose);
    await tester.pumpWidget(LibNaturaApp(controller: controller));
    await tester.pump();
    return controller;
  }

  testWidgets('create experiment shows canvas, controls and diagnostics', (
    tester,
  ) async {
    final controller = await pumpApp(tester);
    expect(find.text('LibNatura — Particle Laboratory'), findsOneWidget);
    expect(find.byKey(const Key('particleCountField')), findsOneWidget);
    expect(find.byKey(const Key('createExperimentButton')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('createExperimentButton')));
    await tester.tap(find.byKey(const Key('createExperimentButton')));
    await tester.pump();

    expect(controller.hasExperiment, isTrue);
    expect(find.byKey(const Key('particleCanvas')), findsOneWidget);
    expect(find.byKey(const Key('runPauseButton')), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
    expect(find.byKey(const Key('stepCountValue')), findsOneWidget);
    expect(find.text('0'), findsWidgets);

    // Manual step advances the engine by stepsPerTick fixed timesteps and
    // the diagnostics panel reflects the new step count.
    await tester.tap(find.byKey(const Key('stepButton')));
    await tester.pump();
    expect(controller.diagnostics!.stepCount, controller.stepsPerTick);
    expect(find.text('${controller.stepsPerTick}'), findsWidgets);
  });

  testWidgets('invalid configuration is refused visibly, no experiment', (
    tester,
  ) async {
    final controller = await pumpApp(tester);
    await tester.enterText(find.byKey(const Key('dtField')), '0');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('createExperimentButton')));
    await tester.tap(find.byKey(const Key('createExperimentButton')));
    await tester.pump();

    expect(find.byKey(const Key('configError')), findsOneWidget);
    expect(
        find.text('Timestep dt must be a positive finite number.'),
        findsOneWidget);
    expect(controller.hasExperiment, isFalse);
    expect(find.byKey(const Key('particleCanvas')), findsNothing);
  });

  testWidgets('reset returns the step counter to zero', (tester) async {
    final controller = await pumpApp(tester);
    await tester.ensureVisible(find.byKey(const Key('createExperimentButton')));
    await tester.tap(find.byKey(const Key('createExperimentButton')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('stepButton')));
    await tester.pump();
    expect(controller.diagnostics!.stepCount, controller.stepsPerTick);

    await tester.tap(find.byKey(const Key('resetButton')));
    await tester.pump();
    expect(controller.diagnostics!.stepCount, 0);
  });
}
