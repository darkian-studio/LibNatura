# The v1 model: what is simulated, precisely

LibNatura v1 is a classical particle laboratory in **reduced
Lennard-Jones units** (each species' σ sets the length scale, ε the energy
scale, kB = 1). It is a deliberately small, testable effective model — not
a chemistry engine and not a model of any specific real substance.

## State

Each particle has mass, position, velocity, force (internal), and a species
(type) index. Species carry σ, ε and mass. The simulation lives in a cubic
periodic box of edge `L` with the minimum-image convention, so `L` must
exceed twice the interaction cutoff (validated; otherwise pair distances
through the boundary would be ambiguous).

## Interaction: Lennard-Jones with shifted-force cutoff

Unshifted pair potential:

```
U(r) = 4ε [ (σ/r)^12 − (σ/r)^6 ]
```

For a finite cutoff `rc`, v1 uses the **shifted-force** form
(`U` and `U′` below are the unshifted potential and its derivative):

```
U_sf(r) = U(r) − U(rc) − (r − rc)·U′(rc)    for r < rc
        = 0                                  for r ≥ rc
F(r)    = −(U′(r) − U′(rc)) · r̂            (force on the first particle)
```

Both energy and force are continuous (and zero) at `rc`, so pairs crossing
the cutoff do not inject energy jumps. The price is that the effective
potential differs slightly from the textbook truncated LJ at all ranges —
the formulas above are the exact model being integrated, and the native
tests verify energy/force consistency (finite differences), the analytic
minimum, and vanishing energy/force at and beyond `rc`.

Key numbers (σ = ε = 1): potential minimum at `r = 2^(1/6)σ ≈ 1.122σ`;
force is repulsive inside the minimum, attractive outside it (up to `rc`).

**Combining rules** for unlike species (engine/ABI level):
`σ_ij = (σ_i + σ_j)/2`, `ε_ij = √(ε_i ε_j)` (Lorentz–Berthelot). No
species-pair branching exists anywhere in the core.

**Singular core:** pairs closer than `1e-6·σ` make the force effectively
singular. Rather than emitting inf/NaN or silently capping forces, the
engine raises a numerical failure: the step fails, the simulation enters a
failed state, and the client requires a reset/new experiment. Lattice
creation additionally refuses spacings below `0.5·σ_max` so experiments
cannot start inside each other's cores.

## Integration: fixed-step Velocity Verlet

```
x(t+dt) = x(t) + v(t)·dt + ½·a(t)·dt²
a(t+dt) from forces at x(t+dt)
v(t+dt) = v(t) + ½·(a(t) + a(t+dt))·dt
```

`dt` is fixed by the configuration and is completely independent of frame
rate, timer ticks and rendering. Velocity Verlet is symplectic and
second-order; the test suite checks second-order convergence of the energy
error directly (halving `dt` quarters the drift), exact free-particle
motion at ε = 0, and bounded total-energy drift over long NVE runs.

## Initial conditions (deterministic)

- **Lattice:** particles occupy the first `N` sites of a cubic grid with
  side `ceil(N^(1/3))`, cell-centred, spacing `L/side`.
- **Velocities:** for target temperature `T > 0`, each velocity component
  is drawn from a Gaussian with variance `T/m` using a seeded SplitMix64
  RNG + Box–Muller (platform-independent, unlike `std::normal_distribution`).
  Centre-of-mass momentum is then removed exactly and velocities rescaled
  so the kinetic temperature equals `T` exactly (3N−3 degrees of freedom).
  `T = 0` gives a stationary lattice.
- Same config + seed ⇒ bit-identical experiment (tested). The seed is part
  of every exported experiment file.

There is **no thermostat**. After initialisation the system evolves at
constant total energy (NVE); "temperature" in diagnostics is always the
kinetic definition below, and it changes as potential↔kinetic energy
exchange — that is physics, not a control failure.

## Diagnostics

- Kinetic energy `Σ ½mv²`; potential energy from the shifted-force pair
  sum; total = their sum.
- Momentum `Σ mv` (conserved by construction: equal-and-opposite pair
  forces). Initial momentum is exactly zero after COM removal.
- Temperature (reduced, kB = 1): `2·KE/(3N−3)` for N > 1, `2·KE/(3N)` for
  N = 1. It is a definition from KE, not a measured thermometer.
- Largest force magnitude (blow-up early warning).

## What this model does and does not represent

Does represent: classical point particles with a repulsive core and short
attraction — the standard minimal testbed for checking integrators,
interaction implementations and conservation behaviour.

Does **not** represent: any real atom/molecule, chemical bonding or
reactions, quantum effects, charge, polarizability, solvents, or
temperature control. Lennard-Jones ε/σ are effective parameters; fitting
them to a substance would be a modelling project of its own and is out of
v1 scope. A closed LJ system relaxing toward equilibrium says nothing
about weather or other driven, far-from-equilibrium, multi-scale systems.
Nothing macroscopic is hardcoded: any structure that appears in a run is a
consequence of the pair potential, initial conditions and integrator
above — and should be reported with those caveats attached.
