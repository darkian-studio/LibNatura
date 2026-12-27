import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/simulation_engine.dart';
import '../model/experiment_config.dart';

enum ExperimentState {
  /// No experiment has been created in the engine yet.
  noExperiment,

  /// Experiment exists, simulation is not advancing.
  ready,

  /// A wall-clock timer is advancing the simulation in fixed steps.
  /// Rendering only draws snapshots; it never advances simulation time.
  running,

  /// Experiment exists and was paused (or stepped manually).
  paused,

  /// The engine reported a numerical failure. Stepping is refused until
  /// the user resets (which restores the exact initial state).
  failed,

  /// The native engine library is unavailable on this platform/build.
  engineUnavailable,
}

/// Owns the interaction between UI controls and the engine.
///
/// Simulation/rendering decoupling: [run] starts a periodic *wall-clock*
/// timer whose only job is to call the engine for a fixed number of
/// *simulation* steps and then publish a fresh snapshot. Repaints read the
/// last published snapshot and never touch the engine.
class ExperimentController extends ChangeNotifier {
  ExperimentController({this.engine, this.engineLoadError}) {
    if (engine == null && engineLoadError == null) {
      state = ExperimentState.engineUnavailable;
    } else if (engine == null) {
      state = ExperimentState.engineUnavailable;
    }
  }

  final SimulationEngine? engine;

  /// Set when the native library failed to load (see [state]).
  final String? engineLoadError;

  ExperimentState state = ExperimentState.noExperiment;

  ExperimentConfig? config;
  EngineDiagnostics? diagnostics;
  List<ParticleSnapshot> particles = const [];
  int? selectedParticleId;
  String? errorMessage;

  /// Fixed timesteps advanced per wall-clock tick (and per manual Step).
  /// The tick cadence itself is presentation timing only.
  static const int minStepsPerTick = 1;
  static const int maxStepsPerTick = 200;
  static const Duration tickInterval = Duration(milliseconds: 50);
  int stepsPerTick = 20;

  Timer? _timer;

  bool get engineAvailable => engine != null && engineLoadError == null;
  bool get hasExperiment => config != null;
  bool get isRunning => state == ExperimentState.running;
  String get engineVersion => engine?.engineVersion ?? 'unavailable';
  int? get abiVersionMajor => engine?.abiVersionMajor;

  ParticleSnapshot? get selectedParticle {
    final id = selectedParticleId;
    if (id == null || id < 0 || id >= particles.length) return null;
    return particles[id];
  }

  /// Create/reset the engine experiment from [newConfig].
  /// Returns null on success or an error message to show the user.
  String? createExperiment(ExperimentConfig newConfig) {
    final eng = engine;
    if (eng == null) {
      return engineLoadError ?? 'Native engine unavailable.';
    }
    final errors = newConfig.validate();
    if (errors.isNotEmpty) return errors.join(' ');
    pauseTimer();
    try {
      eng.createExperiment(newConfig);
      config = newConfig;
      selectedParticleId = null;
      errorMessage = null;
      state = ExperimentState.ready;
      _refresh();
      notifyListeners();
      return null;
    } on EngineException catch (e) {
      errorMessage = e.message;
      state = ExperimentState.noExperiment;
      config = null;
      particles = const [];
      diagnostics = null;
      notifyListeners();
      return e.message;
    }
  }

  void _refresh() {
    final eng = engine;
    if (eng == null || config == null) return;
    particles = eng.snapshot();
    diagnostics = eng.diagnostics();
    if (diagnostics!.failed && state != ExperimentState.failed) {
      state = ExperimentState.failed;
      pauseTimer();
    }
  }

  void _fail(EngineException e) {
    pauseTimer();
    state = ExperimentState.failed;
    errorMessage = e.message;
    // Publish whatever state the engine still reports (it refuses to step
    // further until reset); if even that fails, keep the last snapshot.
    try {
      _refresh();
    } catch (_) {
      // Keep previous snapshot/diagnostics; the error above is the story.
    }
    notifyListeners();
  }

  /// Advance [steps] fixed timesteps now (manual Step button).
  void stepNow() {
    final eng = engine;
    if (eng == null || !hasExperiment) return;
    if (state == ExperimentState.failed) {
      errorMessage = 'Simulation is in a failed state. Reset the experiment to restore the initial state.';
      notifyListeners();
      return;
    }
    pauseTimer();
    try {
      eng.step(stepsPerTick);
      errorMessage = null;
      state = ExperimentState.paused;
      _refresh();
      notifyListeners();
    } on EngineException catch (e) {
      _fail(e);
    }
  }

  void run() {
    final eng = engine;
    if (eng == null || !hasExperiment) return;
    if (state == ExperimentState.failed) {
      errorMessage = 'Simulation is in a failed state. Reset the experiment to restore the initial state.';
      notifyListeners();
      return;
    }
    pauseTimer();
    state = ExperimentState.running;
    errorMessage = null;
    notifyListeners();
    _timer = Timer.periodic(tickInterval, (_) {
      try {
        eng.step(stepsPerTick);
        _refresh();
        if (state != ExperimentState.failed) notifyListeners();
      } on EngineException catch (e) {
        _fail(e);
      }
    });
  }

  void pauseTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void pause() {
    pauseTimer();
    if (state == ExperimentState.running) {
      state = ExperimentState.paused;
      notifyListeners();
    }
  }

  /// Restore the exact initial state (time 0, step 0) and clear failures.
  void reset() {
    final eng = engine;
    if (eng == null || !hasExperiment) return;
    pauseTimer();
    try {
      eng.reset();
      errorMessage = null;
      state = ExperimentState.ready;
      _refresh();
      notifyListeners();
    } on EngineException catch (e) {
      _fail(e);
    }
  }

  /// Discard the current experiment (engine handle released) and return to
  /// the configuration form. The engine library stays loaded.
  void discardExperiment() {
    pauseTimer();
    engine?.destroy();
    config = null;
    particles = const [];
    diagnostics = null;
    selectedParticleId = null;
    errorMessage = null;
    state = engineAvailable
        ? ExperimentState.noExperiment
        : ExperimentState.engineUnavailable;
    notifyListeners();
  }

  void setStepsPerTick(int value) {
    stepsPerTick = value.clamp(minStepsPerTick, maxStepsPerTick);
    notifyListeners();
  }

  void selectParticle(int? id) {
    selectedParticleId = id;
    notifyListeners();
  }

  Map<String, Object?>? recordedSnapshot() {
    final d = diagnostics;
    if (d == null || config == null) return null;
    return <String, Object?>{
      'engineVersion': engineVersion,
      'abiVersionMajor': abiVersionMajor,
      'recordedAtStep': d.stepCount,
      'diagnostics': d.toRecordedJson(),
    };
  }

  @override
  void dispose() {
    pauseTimer();
    engine?.destroy();
    super.dispose();
  }
}
