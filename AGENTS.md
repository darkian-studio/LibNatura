# Engineering Instructions

These instructions apply to every automated or human contributor.

## Product objective

Build LibNatura as a reusable scientific simulation platform, not as a one-off weather demo. The initial deliverable is a credible particle-interaction laboratory that establishes the architecture for later physical and environmental models.

Do not silently redefine the long-term objective to fit the first milestone. Keep v1 bounded, but preserve the abstractions needed to extend the platform.

## Architecture boundaries

1. The simulation engine is C++20 or newer and must be independently buildable and testable.
2. Flutter is a presentation and experiment-control client. Physics, numerical integration, interaction evaluation and simulation state transitions belong in C++.
3. Expose a versioned, stable C ABI. Do not expose C++ classes, STL containers, exceptions or ownership-sensitive implementation details across FFI.
4. Keep the core independent of Android, Flutter, rendering and platform APIs.
5. Keep logical engine modules separable through CMake targets. Avoid premature frameworks and unnecessary dependencies.
6. Python bindings and GPU/distributed execution are future extension points, not v1 requirements.

## Scientific integrity

- Separate physical state, model parameters, numerical algorithms and observation.
- Observation and visualization must be passive: they must not modify simulation state or influence the physics.
- Use a fixed simulation timestep independent of rendering frame rate.
- Make integration and interaction algorithms explicit and testable.
- Track relevant invariants (at minimum energy and momentum for suitable isolated test cases).
- Test conservation behaviour and convergence where applicable; do not merely assert that the simulation runs.
- Distinguish numerical correctness, model fidelity, emergent behaviour and computational performance.
- Label effective/approximate models honestly. Lennard-Jones is an effective potential, not a universal microscopic law.
- A closed system tending toward equilibrium is not evidence that weather or other far-from-equilibrium phenomena have been reproduced.
- Never hardcode expected macroscopic phenomena as if they emerged from microscopic rules.
- Use deterministic seeds for reproducible experiments. Introduce stochasticity only with a documented physical or modelling justification.

## Performance and target devices

- Keep the default CPU path modest and portable.
- Avoid per-particle/per-timestep heap allocation in hot loops.
- Prefer contiguous storage and reusable buffers.
- Do not optimize by silently skipping interactions, reducing accuracy or changing the timestep.
- Spatial acceleration structures must preserve the semantics of the selected interaction cutoff.
- Keep simulation stepping separate from rendering frequency.
- Benchmark before claiming scale or performance.

## Implementation discipline

- Inspect the existing repository before changing it.
- Maintain ROADMAP.md as the project-level source of truth. Update it when scope, status or architecture decisions change.
- Implement in small, verifiable stages.
- Add tests with each meaningful engine feature.
- Run formatting, native tests, Flutter analysis, Flutter tests and Android build where applicable.
- Never report a test, build, benchmark or validation as successful unless it was actually run and passed.
- Do not hide failures, weaken tests to obtain a green build, or replace meaningful tests with smoke tests.
- Avoid TODO-only implementations, placeholder screens presented as finished features, fake simulation data and decorative controls that do nothing.
- Do not add credentials, signing keys, paid services or unnecessary infrastructure.
- Do not commit generated build outputs, local machine state or secrets.
- Preserve user changes. Never reset, force-push, or overwrite unrelated work.

## v1 completion criteria

v1 is complete only when the requirements in ROADMAP.md are implemented and verified. If a requirement cannot be completed, document the exact blocker and leave the project in a buildable, honest state rather than claiming completion.
