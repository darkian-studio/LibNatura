# LibNatura Roadmap

This document is the source of truth for project scope and progress.

## Product direction

LibNatura is intended to become a reusable platform for computationally investigating natural systems through constituent entities, general interaction rules, numerical dynamics and passive observation.

The long-term ambition is broad. v1 establishes a scientifically honest foundation; it is not expected to reproduce weather, ecosystems or reality as a whole.

## v1: Particle Interaction Laboratory

### 1. Repository and build foundation
- [x] C++20 project with CMake and clear library/test targets.
- [x] Flutter application in a separate app directory.
- [x] Reproducible local build instructions.
- [x] Android NDK/CMake integration for the native engine.
- [x] Stable C ABI between Flutter/Dart and the C++ engine.
- [x] CI builds and tests native code and produces an Android release APK.

### 2. Simulation core
- [x] Explicit particle/entity state with at least mass, position, velocity and model identity/properties needed by the selected interaction.
- [x] General interaction abstraction; avoid pair-specific branches for every species combination.
- [x] Initial Lennard-Jones pair potential with documented parameters and cutoff treatment.
- [x] Force evaluation with correct handling of pair symmetry and zero-distance/singular cases.
- [x] Fixed-timestep simulation clock independent of UI frame rate.
- [x] Velocity Verlet integration.
- [x] Reproducible initial conditions and deterministic seed handling.
- [x] Clear lifecycle and ownership rules through the C ABI.

### 3. Numerical verification
- [x] Unit tests for interaction energy, force and limiting behaviour.
- [x] Tests for Newton's third-law symmetry where applicable.
- [x] Tests for integration against analytically tractable cases where possible.
- [x] Energy and momentum diagnostics.
- [x] Conservation tests for suitable isolated configurations, with documented tolerances.
- [x] Tests for invalid parameters, overlapping particles and numerical failure handling.
- [x] Native test suite runnable without Flutter or Android.

### 4. Flutter experiment client
- [x] Create, configure, run, pause, step and reset an experiment.
- [x] Configure particle count, initial conditions, model parameters and timestep within validated ranges.
- [x] Visualize particle positions and velocities without changing simulation state.
- [x] Inspect selected particle properties and simulation diagnostics.
- [x] Show simulation time and distinguish it from wall-clock/render time.
- [x] Handle engine errors and invalid configurations visibly.
- [x] Keep rendering decoupled from simulation stepping.

### 5. Reproducibility and usability
- [x] Save/load experiment configurations in a documented, versioned format.
- [x] Record model, parameters, timestep, seed and relevant engine version with experiment results.
- [x] Provide at least one documented example experiment.
- [x] Explain what the Lennard-Jones model does and does not represent.
- [x] Provide build, test and architecture documentation.

### 6. Performance baseline
- [x] Benchmark at 1,000 particles on the CI runner or documented reference machine.
- [x] Report timestep throughput and memory observations with hardware context.
- [x] Keep a straightforward reference implementation for correctness comparisons.
- [x] Add cell lists or another spatial acceleration only if required by measured performance, with correctness tests against the reference implementation.


## Completion evidence (v1)

Verified by running, not merely written (see docs/BUILDING.md for commands):

- Native: `cmake -S . -B build/native -G Ninja -DCMAKE_BUILD_TYPE=Release`,
  build, and `ctest` — 28 tests pass, covering analytic LJ energy/force,
  force = −∇U by finite differences, shifted-force cutoff behaviour,
  Newton's third law, exact free-particle motion, O(dt²) Velocity Verlet
  convergence, NVE energy and momentum conservation, seeded reproducibility,
  reset/observation passivity, minimum-image pairs across the boundary,
  invalid/overlapping configurations, the failed state, and the C ABI.
- Flutter: `flutter analyze` clean; `flutter test` — 22 tests pass
  (config validation/JSON round-trip incl. the shipped example file,
  controller state machine against an engine test double, widget flows).
  The real Dart↔C++ FFI path was additionally exercised against the
  host-built `liblibnatura.so` (create/step/snapshot/reset/error).
- Android: `flutter build apk --release` succeeds; the APK contains
  `liblibnatura.so` for arm64-v8a/armeabi-v7a/x86_64 and is signed with
  the default **debug** configuration (no keystore/secrets anywhere).
- Performance (item 6): 1,000 particles, 200 steps ≈ 212 timesteps/s
  single-threaded on the documented reference machine (AMD EPYC 9V74,
  4 vCPU, g++ 15.2 -O3; full table in docs/PERFORMANCE.md). Measured
  throughput is comfortably interactive at v1 client scale, so per the
  roadmap's condition **no cell list was added**; the brute-force loop is
  retained as the correctness reference for any future accelerator.
- Multi-species note (items 2/5): the engine core and C ABI support
  multiple species with Lorentz–Berthelot combining and per-particle
  types (native-tested). The v1 Flutter form edits a single species and
  the importer refuses multi-species files explicitly rather than
  silently reinterpreting them.

## Explicitly out of v1 scope

- A faithful weather or climate simulator.
- Molecular quantum mechanics or ab initio chemistry.
- Full chemical reaction networks or universal chemistry.
- GPU, distributed or cloud execution.
- Multi-user collaboration, accounts or hosted services.
- Biological/ecological simulation.
- Claims that macroscopic phenomena have emerged unless the relevant model, boundary conditions and validation support that claim.

These are not rejected as future directions. They are excluded from v1 so that its foundations can be tested properly.

## Definition of done

v1 may be tagged only when:
1. The standalone C++ engine builds and its meaningful tests pass.
2. The Flutter client communicates with the engine through the C ABI.
3. The particle experiment can be configured, run, inspected, paused and reset.
4. Numerical diagnostics and reproducibility metadata work.
5. Android release APK builds successfully using the default debug signing configuration.
6. Documentation accurately describes the model's assumptions and limitations.
7. No critical requirement is represented by fake data, placeholder logic or an unimplemented control.

The agent must update this roadmap as work progresses and must not mark a criterion complete without evidence.


## v2: Atomistic Foundation and Structure Discovery

**Status: planned.** v1 remains the completed baseline. v2 moves from one generic particle species to explicitly identified atoms and multi-species experiments, while preserving the long-term goal of bottom-up macroscopic natural-system simulation.

### Scientific boundary

The periodic table is an element-identity catalogue, not a force field. Atomic number and mass do not supply the interaction parameters needed to simulate an element. Distinguish:
- element metadata available;
- element supported by a particular interaction model and parameter set;
- structures detected by observation;
- chemical species whose bonding/identity is justified by the physical model.

A non-reactive Lennard-Jones or other fixed pair-potential model cannot, by itself, establish chemical bond formation. Geometric proximity supports cluster detection, not chemical identification. Reactive chemistry is only in scope if a documented, validated reactive model and parameter set can be implemented and independently tested. Otherwise v2 delivers honest multi-species dynamics and cluster discovery, and explicitly defers chemical reactions.

### Planned capabilities

- [ ] Element registry with atomic number, symbol, atomic mass, provenance and licence; metadata coverage separated from simulation support.
- [ ] Periodic-table UI visibly distinguishes metadata-only elements from elements supported by the active model.
- [ ] Multi-species atoms in engine state, C ABI, experiment files and Flutter configuration.
- [ ] Explicit model applicability and parameter validation for supported species combinations; no invented parameters.
- [ ] Documented interaction-model selection note comparing candidate atomistic models and limitations.
- [ ] Observation-only structure discovery; geometric clusters are not labelled molecules.
- [ ] Structure tracking across snapshots, including formation, growth, merging, splitting and disappearance.
- [ ] Inspection of structure composition, constituents, lifetime and history.
- [ ] Versioned experiment format with v1 import compatibility and reproducibility metadata.
- [ ] Independent numerical, model-reference, tracking, passivity and regression tests.
- [ ] Updated documentation, benchmark and Android debug-signed release APK.

### v2 definition of done

1. At least two distinct atomic species can be configured and simulated with a documented, validated interaction model.
2. Unsupported species/model combinations are rejected clearly before simulation.
3. The periodic table accurately communicates metadata versus actual model support.
4. Structure discovery/tracking is reproducible and demonstrably passive.
5. No structure receives a chemical identity unsupported by the selected physics.
6. v1 experiments and tests remain compatible and pass.
7. Native tests, Flutter analysis/tests and Android release build pass.
8. Documentation states exactly which physical phenomena the selected model can and cannot represent.
