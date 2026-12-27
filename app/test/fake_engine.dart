import 'package:libnatura/engine/simulation_engine.dart';
import 'package:libnatura/model/experiment_config.dart';

/// Test double for [SimulationEngine] used only by widget/controller tests.
///
/// It implements the interface contract (create/step/reset/snapshot/
/// diagnostics counters) without any physics: positions are the initial
/// lattice and never move. Production code never uses this class; the app
/// always talks to the native engine via FFI. Its diagnostics are
/// deliberately trivial so UI tests can assert plumbing (step counts,
/// state transitions, error surfacing) — never physics values.
class FakeEngine implements SimulationEngine {
  ExperimentConfig? _config;
  int _stepCount = 0;
  bool _failed = false;

  /// When true, the next step()/run tick throws a numerical EngineException
  /// and diagnostics report the failed state until reset(), mirroring the
  /// real engine's contract.
  bool failOnStep = false;

  @override
  String get engineVersion => 'fake-test-engine';

  @override
  int get abiVersionMajor => 1;

  @override
  void createExperiment(ExperimentConfig config) {
    _config = config;
    _stepCount = 0;
    _failed = false;
  }

  @override
  void step(int steps) {
    if (_config == null) throw const EngineException(2, 'no experiment');
    if (_failed) throw const EngineException(2, 'failed state');
    if (failOnStep) {
      _failed = true;
      throw const EngineException(3, 'particles at zero separation (fake)');
    }
    _stepCount += steps;
  }

  @override
  void reset() {
    _stepCount = 0;
    _failed = false;
  }

  @override
  int get particleCount => _config?.particleCount ?? 0;

  @override
  List<ParticleSnapshot> snapshot() {
    final config = _config;
    if (config == null) return const [];
    final side = config.latticeSide;
    final spacing = config.latticeSpacing;
    return [
      for (var k = 0; k < config.particleCount; k++)
        ParticleSnapshot(
          id: k,
          mass: config.primarySpecies.mass,
          typeIndex: 0,
          x: ((k % side) + 0.5) * spacing,
          y: (((k ~/ side) % side) + 0.5) * spacing,
          z: ((k ~/ (side * side)) + 0.5) * spacing,
          vx: 0,
          vy: 0,
          vz: 0,
          fx: 0,
          fy: 0,
          fz: 0,
        ),
    ];
  }

  @override
  EngineDiagnostics diagnostics() {
    final config = _config;
    if (config == null) {
      throw const EngineException(2, 'no experiment');
    }
    return EngineDiagnostics(
      time: _stepCount * config.dt,
      stepCount: _stepCount,
      dt: config.dt,
      boxLength: config.boxLength,
      kineticEnergy: 0,
      potentialEnergy: 0,
      totalEnergy: 0,
      momentumX: 0,
      momentumY: 0,
      momentumZ: 0,
      temperature: config.temperature,
      maxForceMagnitude: 0,
      failed: _failed,
    );
  }

  @override
  void destroy() {
    _config = null;
    _stepCount = 0;
    _failed = false;
  }
}
