# LibNatura

**A computational model of reality.**

LibNatura is a general-purpose, bottom-up simulation platform. Its purpose is to investigate how complex macroscopic behaviour can arise from constituent entities and general interaction rules.

The long-term research ambition spans physical, chemical, environmental and eventually biological systems. The project must distinguish genuine emergence from behaviour explicitly encoded by the model.

## Status: v1 particle-interaction laboratory

v1 is implemented: a standalone C++20 simulation engine (fixed-step Velocity Verlet, shifted-force Lennard-Jones interaction in a periodic box, energy/momentum diagnostics, deterministic seeded initial conditions) behind a stable C ABI, plus a Flutter/Android client for configuring, running, stepping, pausing, resetting, visualizing and inspecting experiments. See [ROADMAP.md](ROADMAP.md) for scope and completion evidence.

Lennard-Jones here is an **effective** pair potential in reduced units — a testbed for numerical correctness, not a model of any specific substance, chemistry, or weather. See [docs/MODEL.md](docs/MODEL.md) for exactly what is (and is not) represented.

## Architecture

- **C++ engine (`libnatura_core`):** standalone, platform-independent simulation library. Builds and tests on Linux with CMake alone.
- **C ABI (`libnatura_c`):** stable, versioned boundary (`include/libnatura/libnatura_c.h`) for language bindings. No C++ types or exceptions cross it.
- **Flutter application (`app/`):** experiment authoring, controls, visualization and analysis. It is a client of the engine, not the owner of simulation logic; it contains no physics fallback.
- **Research tooling:** native numerical tests (`tests/`), a 1,000-particle benchmark (`benchmarks/`, results in [docs/PERFORMANCE.md](docs/PERFORMANCE.md)), and versioned JSON experiment files (`examples/`).

The engine builds and runs independently of Flutter and Android.

## Build & test

```bash
# Native engine + tests + benchmark (no Flutter/Android needed)
cmake -S . -B build/native -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel
ctest --test-dir build/native --output-on-failure

# Flutter client
cd app
flutter pub get && flutter analyze && flutter test

# Android release APK (debug-signed; no keystore required)
flutter build apk --release
```

Full instructions, including the pinned NDK and signing notes:
[docs/BUILDING.md](docs/BUILDING.md). Architecture:
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Model:
[docs/MODEL.md](docs/MODEL.md). Example experiment:
[docs/EXAMPLE_EXPERIMENT.md](docs/EXAMPLE_EXPERIMENT.md).

## Development principles

See [AGENTS.md](AGENTS.md) for engineering constraints and [ROADMAP.md](ROADMAP.md) for the v1 definition. In short: observation must be passive, simulation time must be independent of rendering, conservation behaviour must be tested (not merely asserted), and nothing unfinished may be presented as working.
