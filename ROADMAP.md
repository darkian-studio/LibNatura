# LibNatura Roadmap

This document is the source of truth for project scope and progress.

## Product direction

LibNatura is intended to become a reusable platform for computationally investigating natural systems through constituent entities, general interaction rules, numerical dynamics and passive observation.

The long-term ambition is broad. v1 establishes a scientifically honest foundation; it is not expected to reproduce weather, ecosystems or reality as a whole.

## v1: Particle Interaction Laboratory

### 1. Repository and build foundation
- [ ] C++20 project with CMake and clear library/test targets.
- [ ] Flutter application in a separate app directory.
- [ ] Reproducible local build instructions.
- [ ] Android NDK/CMake integration for the native engine.
- [ ] Stable C ABI between Flutter/Dart and the C++ engine.
- [ ] CI builds and tests native code and produces an Android release APK.

### 2. Simulation core
- [ ] Explicit particle/entity state with at least mass, position, velocity and model identity/properties needed by the selected interaction.
- [ ] General interaction abstraction; avoid pair-specific branches for every species combination.
- [ ] Initial Lennard-Jones pair potential with documented parameters and cutoff treatment.
- [ ] Force evaluation with correct handling of pair symmetry and zero-distance/singular cases.
- [ ] Fixed-timestep simulation clock independent of UI frame rate.
- [ ] Velocity Verlet integration.
- [ ] Reproducible initial conditions and deterministic seed handling.
- [ ] Clear lifecycle and ownership rules through the C ABI.

### 3. Numerical verification
- [ ] Unit tests for interaction energy, force and limiting behaviour.
- [ ] Tests for Newton's third-law symmetry where applicable.
- [ ] Tests for integration against analytically tractable cases where possible.
- [ ] Energy and momentum diagnostics.
- [ ] Conservation tests for suitable isolated configurations, with documented tolerances.
- [ ] Tests for invalid parameters, overlapping particles and numerical failure handling.
- [ ] Native test suite runnable without Flutter or Android.

### 4. Flutter experiment client
- [ ] Create, configure, run, pause, step and reset an experiment.
- [ ] Configure particle count, initial conditions, model parameters and timestep within validated ranges.
- [ ] Visualize particle positions and velocities without changing simulation state.
- [ ] Inspect selected particle properties and simulation diagnostics.
- [ ] Show simulation time and distinguish it from wall-clock/render time.
- [ ] Handle engine errors and invalid configurations visibly.
- [ ] Keep rendering decoupled from simulation stepping.

### 5. Reproducibility and usability
- [ ] Save/load experiment configurations in a documented, versioned format.
- [ ] Record model, parameters, timestep, seed and relevant engine version with experiment results.
- [ ] Provide at least one documented example experiment.
- [ ] Explain what the Lennard-Jones model does and does not represent.
- [ ] Provide build, test and architecture documentation.

### 6. Performance baseline
- [ ] Benchmark at 1,000 particles on the CI runner or documented reference machine.
- [ ] Report timestep throughput and memory observations with hardware context.
- [ ] Keep a straightforward reference implementation for correctness comparisons.
- [ ] Add cell lists or another spatial acceleration only if required by measured performance, with correctness tests against the reference implementation.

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
