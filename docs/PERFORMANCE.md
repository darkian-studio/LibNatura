# Performance baseline (v1)

Measured with `libnatura_benchmark` (brute-force reference implementation,
single-threaded, `-O3`), on the machine used to develop v1:

- **Hardware/OS:** Linux 7.0.0-1024-azure (x86_64), 4 vCPUs visible,
  AMD EPYC 9V74 80-Core Processor, ~16 GiB RAM. Compiler: g++ 15.2.0.
- **Workload:** lattice initial condition, σ = ε = m = 1, spacing 1.5σ,
  `rc = 2.5`, `dt = 0.005`, initial temperature 1.0, seed 42;
  20 warm-up steps, then 200 timed steps, repeated 3 times.

## Results at 1,000 particles

| Run | Wall time (200 steps) | Timesteps/s | Particle-steps/s |
|-----|-----------------------|-------------|------------------|
| 1   | 0.940 s               | 212.9       | 212,900          |
| 2   | 0.947 s               | 211.2       | 211,200          |
| 3   | 0.940 s               | 212.8       | 212,800          |

Each step evaluates 499,500 pairs, i.e. ≈ 106M pair checks/s on one core.
For context, the shipped example experiment (125 particles) runs at
≈ 11,000 timesteps/s in the same setup — far above interactive rates.

Memory: particle storage is two contiguous arrays (current + initial
snapshot) plus one reusable force scratch array; no heap allocation occurs
inside the timestep loop. At 1,000 particles the engine working set is well
under 1 MB.

## Decision: no spatial acceleration in v1

ROADMAP item 6 allows a cell list only if measured performance requires
it. At the v1 client scale (≤ 4,096 particles, interactive stepping) the
brute-force reference is comfortably interactive (≥ 200 timesteps/s at
1,000 particles on one modest core), and it is the correctness reference
against which any future accelerator must be validated. Adding a cell
list now would add cutoff-semantics risk (minimum image, shifted force)
for no measured need. Revisit when a workload bigger than a few thousand
particles is actually required, and validate against this benchmark and
the test suite (`docs/MODEL.md` cutoff rules must be preserved exactly).

Do not compare these numbers across machines without the hardware context
above; rerun `./build/native/libnatura_benchmark 1000 200` on your target
device before making performance claims about it (e.g. phones will be
slower than this server CPU).
