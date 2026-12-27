# LibNatura architecture

## Layers

```
┌──────────────────────────────────────────────────────────────┐
│ Flutter client (app/) — presentation & experiment control    │
│   config form · run/pause/step/reset · canvas · diagnostics  │
│   JSON import/export · errors                               │
│        │  dart:ffi (SimulationEngine interface)             │
├────────▼─────────────────────────────────────────────────────┤
│ Stable C ABI (include/libnatura/libnatura_c.h)               │
│   opaque handle · LnConfig/LnDiagnostics (versioned layouts) │
│   status codes + thread-local last-error message             │
├──────────────────────────────────────────────────────────────┤
│ C++20 engine core (libnatura_core)                           │
│   Simulation (Velocity Verlet, periodic box, diagnostics)    │
│   PairInteraction abstraction ← LennardJonesInteraction      │
│   Particle / SpeciesParameters / Vec3 (contiguous storage)   │
└──────────────────────────────────────────────────────────────┘
```

Physics, integration and state transitions live **only** in C++. The
Flutter client integrates nothing: if the native library cannot be loaded,
the client shows an explicit "engine unavailable" state and disables
experiment controls.

## CMake targets

| Target            | Contents                                            | Used by |
|-------------------|-----------------------------------------------------|---------|
| `libnatura_core`  | C++20 engine (simulation + interactions), static    | tests, benchmark, C ABI |
| `libnatura`       | Shared library exporting the C ABI                  | Android APK, host FFI tests |
| `libnatura_tests` | Native test suite (host only)                       | `ctest` |
| `libnatura_benchmark` | Throughput measurement (host only)              | manual / CI reporting |

On Android the AGP CMake integration configures the repo-root
`CMakeLists.txt` with the NDK toolchain and builds only `libnatura.so`
(`lib/arm64-v8a`, `armeabi-v7a`, `x86_64` in the APK).

## C ABI contract (v1)

- Header: `include/libnatura/libnatura_c.h`; ABI version **1.0**
  (`ln_abi_version()` packs major/minor; the client requires major 1).
- No C++ types, exceptions, STL containers or ownership-sensitive pointers
  cross the boundary. Status codes are plain integers; failures carry a
  message via thread-local `ln_last_error_message()`.
- Ownership: the caller owns all input/output buffers. The engine copies
  configuration arrays at `ln_create`. A simulation handle is owned by the
  caller and released once with `ln_destroy` (NULL-safe).
- Layout versioning: callers set `structSize` (and `LnConfig.configVersion`)
  so future layout changes fail loudly instead of corrupting memory.

## Simulation / rendering decoupling

- The engine advances in **fixed timesteps** (`dt` from the config) via
  Velocity Verlet. Simulation time is `stepCount × dt` in reduced units.
- The client advances the engine from a 50 ms wall-clock timer calling
  `step(stepsPerTick)` — presentation cadence only. Repaints read the last
  published snapshot; drawing, selecting and reading diagnostics are
  passive reads that cannot mutate engine state (covered by a native test).
- Failures: if a step hits a singular/numerical breakdown the engine enters
  a failed state, the client stops its timer, shows the engine's message,
  and requires Reset (restores the exact initial state) or a new experiment.

## Interaction abstraction

`PairInteraction` models receive the minimum-image displacement and
pair parameters (from species combining rules) and return an energy/force
pair that must be mutually consistent. The core applies +F/−F (Newton's
third law by construction) and never branches on species identity. The
shipped model is `LennardJonesInteraction` (shifted-force cutoff); a second
model only needs to implement the same interface.

## Experiment JSON format (`formatVersion: 1`)

Documented in `docs/EXAMPLE_EXPERIMENT.md` and
`examples/example-experiment.json`. Top-level keys: `format`
(`libnatura.experiment`), `formatVersion`, `engine` (name/ABI/engine
version recorded at export), `model` (model + integrator + boundary
conditions), `parameters` (particle count, box, dt, cutoff, initial
temperature, seed, species list, optional `particleTypes`), and an
optional `recorded` block (step/time/diagnostics) when exporting results.
Unknown/missing/mistyped fields and unsupported versions are rejected with
an explanatory error; nothing is guessed or defaulted on import.

## Known v1 limits (honest scope)

- CPU brute-force pair evaluation (the reference implementation); see
  `docs/PERFORMANCE.md` for the measured baseline and why no spatial
  acceleration was added in v1.
- The Flutter form edits a single species. The engine core and C ABI accept
  multiple species with per-particle types and Lorentz–Berthelot combining
  (tested natively); the client refuses multi-species imports loudly rather
  than silently dropping species.
- No thermostat, bonds, reactions, or external fields. NVE dynamics in a
  periodic box only.
