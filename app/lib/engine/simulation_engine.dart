import 'dart:math' as math;

import '../model/experiment_config.dart';

/// Error reported by the native engine (status code from the C ABI plus the
/// engine's message). Shown verbatim in the UI — failures are never hidden.
class EngineException implements Exception {
  const EngineException(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => 'Engine error (status $status): $message';
}

/// The native library could not be loaded/used at all (e.g. this build has
/// no engine). The client surfaces this and disables experiment controls
/// rather than simulating anything in Dart.
class EngineUnavailable implements Exception {
  const EngineUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Immutable snapshot of one particle (observation only).
/// Coordinates are in reduced units inside the periodic box [0, boxLength).
class ParticleSnapshot {
  const ParticleSnapshot({
    required this.id,
    required this.mass,
    required this.typeIndex,
    required this.x,
    required this.y,
    required this.z,
    required this.vx,
    required this.vy,
    required this.vz,
    required this.fx,
    required this.fy,
    required this.fz,
  });

  final int id;
  final double mass;
  final int typeIndex;
  final double x;
  final double y;
  final double z;
  final double vx;
  final double vy;
  final double vz;
  final double fx;
  final double fy;
  final double fz;

  double get speed => math.sqrt(vx * vx + vy * vy + vz * vz);
  double get forceMagnitude => math.sqrt(fx * fx + fy * fy + fz * fz);
}

/// Diagnostics snapshot from the engine at the current step.
class EngineDiagnostics {
  const EngineDiagnostics({
    required this.time,
    required this.stepCount,
    required this.dt,
    required this.boxLength,
    required this.kineticEnergy,
    required this.potentialEnergy,
    required this.totalEnergy,
    required this.momentumX,
    required this.momentumY,
    required this.momentumZ,
    required this.temperature,
    required this.maxForceMagnitude,
    required this.failed,
  });

  /// Simulation time (reduced units) — not wall-clock time.
  final double time;
  final int stepCount;
  final double dt;
  final double boxLength;
  final double kineticEnergy;
  final double potentialEnergy;
  final double totalEnergy;
  final double momentumX;
  final double momentumY;
  final double momentumZ;

  /// Reduced temperature derived from kinetic energy (kB = 1).
  final double temperature;
  final double maxForceMagnitude;
  final bool failed;

  double get momentumMagnitude {
    final m2 =
        momentumX * momentumX + momentumY * momentumY + momentumZ * momentumZ;
    return math.sqrt(m2);
  }

  Map<String, Object?> toRecordedJson() => <String, Object?>{
    'simulationTime': time,
    'stepCount': stepCount,
    'dt': dt,
    'kineticEnergy': kineticEnergy,
    'potentialEnergy': potentialEnergy,
    'totalEnergy': totalEnergy,
    'momentum': [momentumX, momentumY, momentumZ],
    'temperature': temperature,
    'maxForceMagnitude': maxForceMagnitude,
  };
}

/// Boundary between the Flutter client and the C++ engine.
///
/// The client owns no physics: creating, stepping, resetting and reading
/// state all go through this interface to the engine (production:
/// [NativeSimulationEngine] over the C ABI; tests may substitute a double).
abstract class SimulationEngine {
  String get engineVersion;
  int get abiVersionMajor;

  /// Create (or replace) the experiment. Throws [EngineException].
  void createExperiment(ExperimentConfig config);

  /// Advance [steps] fixed timesteps. Throws [EngineException] on failure.
  void step(int steps);

  /// Restore the initial state exactly. Throws [EngineException].
  void reset();

  /// Current particle states (copied out of the engine). Passive.
  List<ParticleSnapshot> snapshot();

  /// Current diagnostics. Passive.
  EngineDiagnostics diagnostics();

  int get particleCount;

  /// Release the native handle, if any. Safe to call repeatedly.
  void destroy();
}
