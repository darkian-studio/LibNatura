# Example experiment

File: [`examples/example-experiment.json`](../examples/example-experiment.json)
(the same values are pre-filled in the client's configuration form).

| Parameter | Value | Meaning |
|-----------|-------|---------|
| Particle count | 125 | 5×5×5 lattice sites |
| Box length L | 7.5 | spacing = 1.5σ |
| Timestep dt | 0.005 | reduced time units |
| Cutoff rc | 2.5 | shifted-force cutoff (2.5σ) |
| Initial temperature | 0.5 | initial velocities only; no thermostat |
| Seed | 42 | deterministic initial velocities |
| Species | σ=1, ε=1, m=1 | single species |

## What to expect

A cold, well-separated lattice (spacing 1.5σ is outside the LJ minimum at
1.122σ, so neighbours attract). Particles drift toward one another,
oscillate, and exchange potential/kinetic energy; total energy and
momentum stay constant up to integrator accuracy (check the diagnostics
panel — drift at this `dt` is at the 10⁻³-relative level or better over
short runs; the native tests assert the long-run bounds). This is a
numerical laboratory exercise, not a claim about any real material's
behaviour at these parameters: whether such a configuration would melt,
freeze or cluster in "reality" depends on physics this effective model
does not contain (see `docs/MODEL.md`).

## Loading it

In the app: **Import** (upload icon) → paste the file's JSON → **Import**.
Importing validates the format version, every parameter and the
cross-field rules (e.g. `L > 2rc`) before touching the engine, and refuses
multi-species files in this single-species client with an explanation.

## Export format (`formatVersion: 1`)

```json
{
  "format": "libnatura.experiment",
  "formatVersion": 1,
  "engine":  { "name": "LibNatura", "abiVersionMajor": 1, "engineVersion": "1.0.0" },
  "model":   { "name": "lennard-jones-shifted-force", "...": "..." },
  "parameters": {
    "particleCount": 125, "boxLength": 7.5, "dt": 0.005, "cutoff": 2.5,
    "temperature": 0.5, "seed": 42,
    "species": [ { "sigma": 1.0, "epsilon": 1.0, "mass": 1.0 } ],
    "particleTypes": [0,0,...]        // optional; omit for all-species-0
  },
  "recorded": { ... }                  // optional export-time snapshot
}
```

All quantities are in reduced Lennard-Jones units. `recorded` (when
present) embeds the engine version and diagnostics at export time so a
saved result can be audited against its exact configuration. The
`engine`/`model` metadata blocks are informational on import beyond the
format check; the authoritative validation is `parameters` vs. the
engine's rules.
