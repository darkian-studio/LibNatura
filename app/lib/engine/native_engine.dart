import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';

import '../model/experiment_config.dart';
import 'simulation_engine.dart';

// ---------------------------------------------------------------------------
// FFI structs. Field order/types/alignment must match include/libnatura/
// libnatura_c.h exactly (both sides use the platform C ABI layout).
// ---------------------------------------------------------------------------

final class _LnConfig extends ffi.Struct {
  @ffi.Uint32()
  external int structSize;

  @ffi.Uint32()
  external int configVersion;

  @ffi.Double()
  external double dt;

  @ffi.Double()
  external double cutoff;

  @ffi.Double()
  external double boxLength;

  @ffi.Uint32()
  external int particleCount;

  @ffi.Uint32()
  external int typeCount;

  external ffi.Pointer<ffi.Double> sigma;
  external ffi.Pointer<ffi.Double> epsilon;
  external ffi.Pointer<ffi.Double> mass;
  external ffi.Pointer<ffi.Uint32> particleTypes;

  @ffi.Double()
  external double temperature;

  @ffi.Uint64()
  external int seed;
}

final class _LnDiagnostics extends ffi.Struct {
  @ffi.Uint32()
  external int structSize;

  @ffi.Uint32()
  external int state;

  @ffi.Double()
  external double time;

  @ffi.Uint64()
  external int stepCount;

  @ffi.Double()
  external double dt;

  @ffi.Double()
  external double boxLength;

  @ffi.Double()
  external double kineticEnergy;

  @ffi.Double()
  external double potentialEnergy;

  @ffi.Double()
  external double totalEnergy;

  @ffi.Double()
  external double momentumX;

  @ffi.Double()
  external double momentumY;

  @ffi.Double()
  external double momentumZ;

  @ffi.Double()
  external double temperature;

  @ffi.Double()
  external double maxForceMagnitude;
}

final class _LnSimulation extends ffi.Opaque {}

// Native (C) signature first, matching Dart signature second, for each
// lookupFunction call.
typedef _AbiVersionNative = ffi.Uint32 Function();
typedef _AbiVersionDart = int Function();
typedef _StringNative = ffi.Pointer<Utf8> Function();
typedef _StringDart = ffi.Pointer<Utf8> Function();
typedef _CreateNative = ffi.Int32 Function(
  ffi.Pointer<_LnConfig>,
  ffi.Pointer<ffi.Pointer<_LnSimulation>>,
);
typedef _CreateDart = int Function(
  ffi.Pointer<_LnConfig>,
  ffi.Pointer<ffi.Pointer<_LnSimulation>>,
);
typedef _DestroyNative = ffi.Void Function(ffi.Pointer<_LnSimulation>);
typedef _DestroyDart = void Function(ffi.Pointer<_LnSimulation>);
typedef _StepNative = ffi.Int32 Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Uint32,
);
typedef _StepDart = int Function(ffi.Pointer<_LnSimulation>, int);
typedef _ResetNative = ffi.Int32 Function(ffi.Pointer<_LnSimulation>);
typedef _ResetDart = int Function(ffi.Pointer<_LnSimulation>);
typedef _CountNative = ffi.Uint32 Function(ffi.Pointer<_LnSimulation>);
typedef _CountDart = int Function(ffi.Pointer<_LnSimulation>);
typedef _CopyDoublesNative = ffi.Int32 Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<ffi.Double>,
  ffi.Uint32,
);
typedef _CopyDoublesDart = int Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<ffi.Double>,
  int,
);
typedef _CopyTypesNative = ffi.Int32 Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<ffi.Uint32>,
  ffi.Uint32,
);
typedef _CopyTypesDart = int Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<ffi.Uint32>,
  int,
);
typedef _DiagnosticsNative = ffi.Int32 Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<_LnDiagnostics>,
);
typedef _DiagnosticsDart = int Function(
  ffi.Pointer<_LnSimulation>,
  ffi.Pointer<_LnDiagnostics>,
);

const int _lnOk = 0;
const int _lnConfigVersion = 1;
const int _expectedAbiMajor = 1;

/// Loads the native engine library. Throws [EngineUnavailable] with a
/// user-readable reason when the library cannot be loaded or its ABI major
/// version does not match this client.
SimulationEngine createNativeEngine() {
  ffi.DynamicLibrary lib;
  try {
    lib = ffi.DynamicLibrary.open('liblibnatura.so');
  } catch (e) {
    throw EngineUnavailable(
      'The native LibNatura engine (liblibnatura.so) could not be loaded '
      'on this platform/build ($e). Simulation controls are disabled; '
      'this client never simulates in Dart as a fallback.',
    );
  }
  final abiVersion = lib.lookupFunction<_AbiVersionNative, _AbiVersionDart>(
    'ln_abi_version',
  )();
  final major = abiVersion >> 16;
  if (major != _expectedAbiMajor) {
    throw EngineUnavailable(
      'Native engine ABI major version $major is incompatible with this '
      'client (expected $_expectedAbiMajor).',
    );
  }
  return NativeSimulationEngine(lib);
}

/// [SimulationEngine] backed by the C++ engine through the stable C ABI.
class NativeSimulationEngine implements SimulationEngine {
  NativeSimulationEngine(this._lib);

  final ffi.DynamicLibrary _lib;
  ffi.Pointer<_LnSimulation> _handle = ffi.nullptr;

  late final _StringDart _engineVersionFn = _lib
      .lookupFunction<_StringNative, _StringDart>('ln_engine_version');
  late final _StringDart _lastErrorFn = _lib
      .lookupFunction<_StringNative, _StringDart>('ln_last_error_message');
  late final _CreateDart _create = _lib
      .lookupFunction<_CreateNative, _CreateDart>('ln_create');
  late final _DestroyDart _destroy = _lib
      .lookupFunction<_DestroyNative, _DestroyDart>('ln_destroy');
  late final _StepDart _step = _lib.lookupFunction<_StepNative, _StepDart>(
    'ln_step',
  );
  late final _ResetDart _reset = _lib.lookupFunction<_ResetNative, _ResetDart>(
    'ln_reset',
  );
  late final _CountDart _count = _lib.lookupFunction<_CountNative, _CountDart>(
    'ln_particle_count',
  );
  late final _CopyDoublesDart _copyPositions = _lib
      .lookupFunction<_CopyDoublesNative, _CopyDoublesDart>(
        'ln_copy_positions',
      );
  late final _CopyDoublesDart _copyVelocities = _lib
      .lookupFunction<_CopyDoublesNative, _CopyDoublesDart>(
        'ln_copy_velocities',
      );
  late final _CopyDoublesDart _copyForces = _lib
      .lookupFunction<_CopyDoublesNative, _CopyDoublesDart>('ln_copy_forces');
  late final _CopyDoublesDart _copyMasses = _lib
      .lookupFunction<_CopyDoublesNative, _CopyDoublesDart>('ln_copy_masses');
  late final _CopyTypesDart _copyTypes = _lib
      .lookupFunction<_CopyTypesNative, _CopyTypesDart>(
        'ln_copy_particle_types',
      );
  late final _DiagnosticsDart _diagnosticsFn = _lib
      .lookupFunction<_DiagnosticsNative, _DiagnosticsDart>(
        'ln_get_diagnostics',
      );

  @override
  String get engineVersion => _engineVersionFn().toDartString();

  @override
  int get abiVersionMajor =>
      _lib.lookupFunction<_AbiVersionNative, _AbiVersionDart>(
        'ln_abi_version',
      )() >>
      16;

  String get _lastError => _lastErrorFn().toDartString();

  void _check(int status) {
    if (status != _lnOk) {
      throw EngineException(status, _lastError);
    }
  }

  void _requireHandle() {
    if (_handle == ffi.nullptr) {
      throw const EngineException(2, 'No experiment exists in the engine.');
    }
  }

  @override
  void createExperiment(ExperimentConfig config) {
    destroy();
    final errors = config.validate();
    if (errors.isNotEmpty) {
      throw EngineException(1, errors.join(' '));
    }
    final typeCount = config.species.length;
    final sigmaPtr = calloc<ffi.Double>(typeCount);
    final epsilonPtr = calloc<ffi.Double>(typeCount);
    final massPtr = calloc<ffi.Double>(typeCount);
    ffi.Pointer<ffi.Uint32> typesPtr = ffi.nullptr;
    final configPtr = calloc<_LnConfig>();
    final outPtr = calloc<ffi.Pointer<_LnSimulation>>();
    try {
      for (var i = 0; i < typeCount; i++) {
        sigmaPtr[i] = config.species[i].sigma;
        epsilonPtr[i] = config.species[i].epsilon;
        massPtr[i] = config.species[i].mass;
      }
      if (config.particleTypes != null) {
        typesPtr = calloc<ffi.Uint32>(config.particleCount);
        for (var i = 0; i < config.particleCount; i++) {
          typesPtr[i] = config.particleTypes![i];
        }
      }
      final cfg = configPtr.ref;
      cfg.structSize = ffi.sizeOf<_LnConfig>();
      cfg.configVersion = _lnConfigVersion;
      cfg.dt = config.dt;
      cfg.cutoff = config.cutoff;
      cfg.boxLength = config.boxLength;
      cfg.particleCount = config.particleCount;
      cfg.typeCount = typeCount;
      cfg.sigma = sigmaPtr;
      cfg.epsilon = epsilonPtr;
      cfg.mass = massPtr;
      cfg.particleTypes = typesPtr;
      cfg.temperature = config.temperature;
      cfg.seed = config.seed;

      _check(_create(configPtr, outPtr));
      _handle = outPtr.value;
      if (_handle == ffi.nullptr) {
        throw const EngineException(5, 'Engine returned a null handle.');
      }
    } finally {
      calloc.free(sigmaPtr);
      calloc.free(epsilonPtr);
      calloc.free(massPtr);
      if (typesPtr != ffi.nullptr) calloc.free(typesPtr);
      calloc.free(configPtr);
      calloc.free(outPtr);
    }
  }

  @override
  void step(int steps) {
    _requireHandle();
    _check(_step(_handle, steps));
  }

  @override
  void reset() {
    _requireHandle();
    _check(_reset(_handle));
  }

  @override
  int get particleCount {
    if (_handle == ffi.nullptr) return 0;
    return _count(_handle);
  }

  List<double> _copyVec3(_CopyDoublesDart fn) {
    final n = particleCount;
    final ptr = calloc<ffi.Double>(3 * n);
    try {
      _check(fn(_handle, ptr, 3 * n));
      return [for (var i = 0; i < 3 * n; i++) ptr[i]];
    } finally {
      calloc.free(ptr);
    }
  }

  @override
  List<ParticleSnapshot> snapshot() {
    _requireHandle();
    final n = particleCount;
    final positions = _copyVec3(_copyPositions);
    final velocities = _copyVec3(_copyVelocities);
    final forces = _copyVec3(_copyForces);

    final massPtr = calloc<ffi.Double>(n);
    final typePtr = calloc<ffi.Uint32>(n);
    final masses = <double>[];
    final types = <int>[];
    try {
      _check(_copyMasses(_handle, massPtr, n));
      _check(_copyTypes(_handle, typePtr, n));
      for (var i = 0; i < n; i++) {
        masses.add(massPtr[i]);
        types.add(typePtr[i]);
      }
    } finally {
      calloc.free(massPtr);
      calloc.free(typePtr);
    }

    return [
      for (var i = 0; i < n; i++)
        ParticleSnapshot(
          id: i,
          mass: masses[i],
          typeIndex: types[i],
          x: positions[3 * i],
          y: positions[3 * i + 1],
          z: positions[3 * i + 2],
          vx: velocities[3 * i],
          vy: velocities[3 * i + 1],
          vz: velocities[3 * i + 2],
          fx: forces[3 * i],
          fy: forces[3 * i + 1],
          fz: forces[3 * i + 2],
        ),
    ];
  }

  @override
  EngineDiagnostics diagnostics() {
    _requireHandle();
    final ptr = calloc<_LnDiagnostics>();
    try {
      ptr.ref.structSize = ffi.sizeOf<_LnDiagnostics>();
      _check(_diagnosticsFn(_handle, ptr));
      final d = ptr.ref;
      return EngineDiagnostics(
        time: d.time,
        stepCount: d.stepCount,
        dt: d.dt,
        boxLength: d.boxLength,
        kineticEnergy: d.kineticEnergy,
        potentialEnergy: d.potentialEnergy,
        totalEnergy: d.totalEnergy,
        momentumX: d.momentumX,
        momentumY: d.momentumY,
        momentumZ: d.momentumZ,
        temperature: d.temperature,
        maxForceMagnitude: d.maxForceMagnitude,
        failed: d.state != 0,
      );
    } finally {
      calloc.free(ptr);
    }
  }

  @override
  void destroy() {
    if (_handle != ffi.nullptr) {
      _destroy(_handle);
      _handle = ffi.nullptr;
    }
  }
}
