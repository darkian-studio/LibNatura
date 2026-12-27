#pragma once

#include <cstdint>
#include <memory>
#include <vector>

#include "libnatura/interaction.hpp"
#include "libnatura/particle.hpp"

namespace libnatura {

/// Observable diagnostics. Computing them never mutates particle state:
/// observation is passive by construction.
struct Diagnostics {
    double time = 0.0;
    std::uint64_t stepCount = 0;
    double kineticEnergy = 0.0;
    double potentialEnergy = 0.0;
    double totalEnergy = 0.0;
    Vec3 momentum{};
    /// Reduced temperature from kinetic energy (kB = 1), computed with
    /// 3N-3 degrees of freedom for N > 1 (centre-of-mass motion excluded,
    /// matching how initial velocities are prepared) and 3N for N == 1.
    /// This is a definition from KE, not a thermostat: nothing in the
    /// dynamics drives the system toward any temperature.
    double temperature = 0.0;
    double maxForceMagnitude = 0.0;
};

/// Fixed-timestep particle simulation in a cubic periodic box.
///
/// Integration: Velocity Verlet with a fixed dt, independent of any
/// rendering or wall-clock cadence. Interaction: an arbitrary
/// PairInteraction evaluated brute-force over all pairs with the
/// minimum-image convention (the box must be longer than twice the
/// interaction cutoff, which is validated). Brute force is the documented
/// v1 reference implementation; it is retained for correctness comparisons
/// even if acceleration is added later.
///
/// Lifecycle: construction computes forces for the initial state and stores
/// an initial snapshot. step() advances; if a numerical failure occurs the
/// simulation enters a failed state (step() then throws std::logic_error)
/// until reset() restores the initial snapshot. reset() is also the way to
/// restart a finished run deterministically.
class Simulation {
public:
    /// Throws std::invalid_argument for invalid dt/box/particles, and
    /// NumericalError if initial particles are at a singular separation.
    Simulation(std::vector<Particle> particles, double dt, double boxLength,
               std::unique_ptr<PairInteraction> interaction);

    Simulation(const Simulation &) = delete;
    Simulation &operator=(const Simulation &) = delete;
    Simulation(Simulation &&) = default;
    Simulation &operator=(Simulation &&) = default;

    /// Advance one fixed timestep. Throws NumericalError on breakdown.
    void step();
    /// Advance `count` fixed timesteps (may stop part-way on failure).
    void step(std::uint32_t count);

    /// Restore the exact initial state (time 0, step 0) and clear failure.
    void reset();

    const std::vector<Particle> &particles() const noexcept { return particles_; }
    double time() const noexcept { return time_; }
    std::uint64_t stepCount() const noexcept { return stepCount_; }
    double timestep() const noexcept { return dt_; }
    double boxLength() const noexcept { return boxLength_; }
    double cutoffLength() const noexcept { return interaction_->cutoffLength(); }
    bool failed() const noexcept { return failed_; }
    std::string_view interactionName() const noexcept { return interaction_->name(); }
    const PairInteraction &interaction() const noexcept { return *interaction_; }

    Diagnostics diagnostics() const;

private:
    void computeForces();
    void wrapPositions();

    std::vector<Particle> particles_;
    std::vector<Particle> initialParticles_;
    std::vector<Vec3> previousForces_; // reusable scratch, allocated once
    std::unique_ptr<PairInteraction> interaction_;
    double dt_ = 0.0;
    double boxLength_ = 0.0;
    double time_ = 0.0;
    std::uint64_t stepCount_ = 0;
    double potentialEnergy_ = 0.0;
    bool failed_ = false;
};

/// Configuration for a lattice initial condition: particles on a cubic
/// lattice in a periodic box (cell-centred), filling the grid in index
/// order. Grid side = ceil(cbrt(N)), spacing = boxLength / side.
struct LatticeExperimentConfig {
    std::uint32_t particleCount = 0;
    double boxLength = 0.0;
    double dt = 0.0;
    double cutoff = 0.0;
    std::vector<SpeciesParameters> species;
    /// Optional per-particle species indices; empty means all species 0.
    std::vector<std::int32_t> particleTypes;
    /// Target initial temperature (reduced units, kB = 1). Velocities are
    /// drawn from a Maxwell-Boltzmann distribution (seeded, deterministic),
    /// centre-of-mass momentum is removed, and the result is rescaled to
    /// exactly this temperature. Zero gives a stationary lattice. This is
    /// initial-condition preparation only; no thermostat acts afterwards.
    double temperature = 0.0;
    /// Deterministic seed for initial velocities. Same seed + same config
    /// reproduces the same experiment bit-for-bit on a given platform.
    std::uint64_t seed = 0;
};

/// Create a lattice simulation. Throws std::invalid_argument on invalid
/// configuration (including a box not exceeding twice the cutoff, or a
/// lattice spacing that would place particles inside each other's cores).
std::unique_ptr<Simulation> createLatticeSimulation(const LatticeExperimentConfig &config);

/// Smallest pair separation observed in a particle set (non-periodic).
/// Used by validation/tests; observation only.
double minimumPairSeparation(const std::vector<Particle> &particles);

} // namespace libnatura
