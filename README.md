# LibNatura

**A computational model of reality.**

LibNatura is a general-purpose, bottom-up simulation platform. Its purpose is to investigate how complex macroscopic behaviour can arise from constituent entities and general interaction rules.

The long-term research ambition spans physical, chemical, environmental and eventually biological systems. The project must distinguish genuine emergence from behaviour explicitly encoded by the model.

## Architecture

- **C++ engine:** standalone, platform-independent simulation library.
- **C ABI:** stable boundary for language bindings and external consumers.
- **Flutter application:** experiment authoring, controls, visualization and analysis. It is a client of the engine, not the owner of simulation logic.
- **Research tooling:** reproducible experiments, numerical diagnostics, benchmarks and reference comparisons.

The engine must build and run independently of Flutter and Android.

## First research milestone

The first milestone is a scientifically testable particle-interaction laboratory, not a weather simulator.

The initial model should provide:
- A general interaction interface rather than species-pair-specific hardcoding.
- An effective Lennard-Jones interaction as a deliberately limited first model.
- Deterministic fixed-timestep integration, initially Velocity Verlet.
- Reproducible initial conditions and random seeds where stochastic processes are justified.
- Diagnostics for total energy, momentum, forces and numerical stability.
- A way to inspect and visualize simulation state without allowing observation to alter the physics.

A small, validated model is more useful than a visually impressive but physically unverified simulation.

## Development

See [AGENTS.md](AGENTS.md) for engineering constraints and [ROADMAP.md](ROADMAP.md) for the v1 definition and implementation sequence.

The project is under active development. Interfaces and model choices may change before v1.

## Build

Build instructions will be added alongside the first working engine and Flutter application. The intended Android deliverable is a release APK built with the default debug signing configuration; no production signing credentials are required for development artifacts.
