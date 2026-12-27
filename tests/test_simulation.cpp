#include <cmath>
#include <memory>

#include "libnatura/lennard_jones.hpp"
#include "libnatura/simulation.hpp"
#include "test_harness.hpp"

using namespace libnatura;

namespace {

LatticeExperimentConfig baseConfig() {
    LatticeExperimentConfig c;
    c.particleCount = 8;
    c.boxLength = 6.0;
    c.dt = 0.005;
    c.cutoff = 2.5;
    c.species = {SpeciesParameters{1.0, 1.0, 1.0}};
    c.temperature = 0.0;
    c.seed = 42;
    return c;
}

std::unique_ptr<Simulation> twoParticles(double separation, double dt, double epsilon = 1.0,
                                         Vec3 v0 = {}, Vec3 v1 = {}) {
    std::vector<Particle> particles(2);
    particles[0].position = {5.0, 5.0, 5.0};
    particles[0].velocity = v0;
    particles[1].position = {5.0 + separation, 5.0, 5.0};
    particles[1].velocity = v1;
    auto interaction = std::make_unique<LennardJonesInteraction>(
        std::vector<SpeciesParameters>{SpeciesParameters{1.0, epsilon, 1.0}}, 2.5);
    return std::make_unique<Simulation>(std::move(particles), dt, 10.0, std::move(interaction));
}

} // namespace

LN_TEST(free_particles_move_exactly_linearly) {
    // epsilon = 0: no forces. Velocity Verlet is exact for free motion and
    // energy/momentum are trivially conserved. This is the analytically
    // tractable case for the integrator.
    auto sim = twoParticles(1.5, 0.01, /*epsilon=*/0.0, {0.3, -0.2, 0.1});
    const Vec3 p0Start = sim->particles()[0].position;
    sim->step(100);
    const Vec3 expected = p0Start + Vec3{0.3, -0.2, 0.1} * (100 * 0.01);
    const Vec3 actual = sim->particles()[0].position;
    EXPECT_NEAR(actual.x, expected.x, 1e-9);
    EXPECT_NEAR(actual.y, expected.y, 1e-9);
    EXPECT_NEAR(actual.z, expected.z, 1e-9);
    const Diagnostics d = sim->diagnostics();
    EXPECT_NEAR(d.time, 1.0, 1e-12);
    EXPECT_TRUE(d.stepCount == 100);
    EXPECT_NEAR(d.potentialEnergy, 0.0, 1e-15);
    EXPECT_NEAR(d.momentum.x, 0.3, 1e-12);
}

LN_TEST(newtons_third_law_pair_forces_are_equal_and_opposite) {
    auto sim = twoParticles(1.3, 0.005);
    const Particle &a = sim->particles()[0];
    const Particle &b = sim->particles()[1];
    EXPECT_NEAR(a.force.x + b.force.x, 0.0, 1e-14);
    EXPECT_NEAR(a.force.y + b.force.y, 0.0, 1e-14);
    EXPECT_NEAR(a.force.z + b.force.z, 0.0, 1e-14);
    EXPECT_TRUE(a.force.norm() > 0.0);
}

LN_TEST(energy_conserved_isolated_pair) {
    // Bound pair released at rest inside the well: total energy must stay
    // put up to Velocity Verlet's O(dt^2) error.
    auto sim = twoParticles(1.5, 0.002);
    const double e0 = sim->diagnostics().totalEnergy;
    EXPECT_TRUE(e0 < 0.0);
    double maxDrift = 0.0;
    for (int i = 0; i < 2000; ++i) {
        sim->step();
        maxDrift = std::max(maxDrift, std::fabs(sim->diagnostics().totalEnergy - e0));
    }
    EXPECT_TRUE(maxDrift < 1e-3);
}

LN_TEST(velocity_verlet_convergence_is_second_order) {
    // Halving dt must quarter the energy error (global O(dt^2)) for the
    // same physical end time. This tests the integrator, not just that it
    // runs.
    auto energyError = [](double dt) {
        auto sim = twoParticles(1.4, dt);
        const double e0 = sim->diagnostics().totalEnergy;
        const std::uint32_t steps = static_cast<std::uint32_t>(2.0 / dt);
        sim->step(steps);
        return std::fabs(sim->diagnostics().totalEnergy - e0);
    };
    const double errCoarse = energyError(0.01);
    const double errFine = energyError(0.005);
    EXPECT_TRUE(errCoarse > 0.0);
    const double ratio = errCoarse / errFine;
    EXPECT_TRUE(ratio > 3.0 && ratio < 6.0);
}

LN_TEST(momentum_conserved_with_thermal_initial_velocities) {
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 27;
    c.boxLength = 6.0;
    c.temperature = 1.0;
    c.seed = 7;
    auto sim = createLatticeSimulation(c);
    const Diagnostics d0 = sim->diagnostics();
    // Centre-of-mass momentum removed at initialisation.
    EXPECT_NEAR(d0.momentum.norm(), 0.0, 1e-12);
    EXPECT_NEAR(d0.temperature, 1.0, 1e-9);
    sim->step(500);
    const Diagnostics d1 = sim->diagnostics();
    EXPECT_NEAR(d1.momentum.norm(), 0.0, 1e-9);
}

LN_TEST(energy_conserved_isolated_cluster_nve) {
    // NVE cluster: no thermostat anywhere in v1, so total energy drift is
    // pure integrator error. Tolerance is fixed here, not fitted later.
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 27;
    c.boxLength = 9.0;
    c.temperature = 0.3;
    c.seed = 123;
    c.dt = 0.002;
    auto sim = createLatticeSimulation(c);
    const double e0 = sim->diagnostics().totalEnergy;
    EXPECT_TRUE(std::fabs(e0) > 0.1);
    double maxRelDrift = 0.0;
    for (int i = 0; i < 1000; ++i) {
        sim->step();
        const double drift = std::fabs(sim->diagnostics().totalEnergy - e0) / std::fabs(e0);
        maxRelDrift = std::max(maxRelDrift, drift);
    }
    EXPECT_TRUE(maxRelDrift < 2e-3);
}

LN_TEST(same_seed_reproduces_identical_experiment) {
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 27;
    c.boxLength = 6.0;
    c.temperature = 0.8;
    c.seed = 2024;
    auto a = createLatticeSimulation(c);
    auto b = createLatticeSimulation(c);
    a->step(100);
    b->step(100);
    for (std::size_t i = 0; i < a->particles().size(); ++i) {
        EXPECT_TRUE(a->particles()[i].position.x == b->particles()[i].position.x);
        EXPECT_TRUE(a->particles()[i].position.y == b->particles()[i].position.y);
        EXPECT_TRUE(a->particles()[i].position.z == b->particles()[i].position.z);
        EXPECT_TRUE(a->particles()[i].velocity.x == b->particles()[i].velocity.x);
    }
    // A different seed gives a different (but valid) start. Compare two
    // unstepped simulations so like is compared with like.
    c.seed = 2025;
    auto other = createLatticeSimulation(c);
    c.seed = 2024;
    auto fresh = createLatticeSimulation(c);
    bool differs = false;
    differs = false;
    for (std::size_t i = 0; i < fresh->particles().size(); ++i) {
        if (fresh->particles()[i].velocity.x != other->particles()[i].velocity.x) {
            differs = true;
        }
    }
    EXPECT_TRUE(differs);
}

LN_TEST(reset_restores_initial_state_exactly) {
    LatticeExperimentConfig c = baseConfig();
    c.temperature = 0.5;
    auto sim = createLatticeSimulation(c);
    const std::vector<Particle> initial = sim->particles();
    sim->step(123);
    sim->reset();
    EXPECT_NEAR(sim->time(), 0.0, 0.0);
    EXPECT_TRUE(sim->stepCount() == 0);
    for (std::size_t i = 0; i < initial.size(); ++i) {
        EXPECT_TRUE(sim->particles()[i].position.x == initial[i].position.x);
        EXPECT_TRUE(sim->particles()[i].velocity.y == initial[i].velocity.y);
    }
}

LN_TEST(observation_does_not_change_state) {
    LatticeExperimentConfig c = baseConfig();
    c.temperature = 0.5;
    auto sim = createLatticeSimulation(c);
    sim->step(50);
    const std::vector<Particle> before = sim->particles();
    for (int i = 0; i < 100; ++i) {
        (void)sim->diagnostics();
        (void)sim->particles();
        (void)minimumPairSeparation(sim->particles());
    }
    for (std::size_t i = 0; i < before.size(); ++i) {
        EXPECT_TRUE(sim->particles()[i].position.x == before[i].position.x);
        EXPECT_TRUE(sim->particles()[i].force.x == before[i].force.x);
    }
}

LN_TEST(periodic_minimum_image_pair_across_boundary) {
    // Two particles near opposite faces of the box are close through the
    // boundary: their energy must match the same pair placed adjacently.
    // Placed 1.2 apart through the periodic boundary: 0.6 and 9.4 in a
    // box of length 10 have minimum-image separation 1.2.
    std::vector<Particle> wrapped(2);
    wrapped[0].position = {0.6, 5.0, 5.0};
    wrapped[1].position = {9.4, 5.0, 5.0};
    auto makeSim = [](const std::vector<Particle> &ps) {
        auto interaction = std::make_unique<LennardJonesInteraction>(
            std::vector<SpeciesParameters>{SpeciesParameters{1.0, 1.0, 1.0}}, 2.5);
        return std::make_unique<Simulation>(ps, 0.005, 10.0, std::move(interaction));
    };
    auto viaBoundary = makeSim(wrapped);
    std::vector<Particle> adjacent(2);
    adjacent[0].position = {5.0, 5.0, 5.0};
    adjacent[1].position = {6.2, 5.0, 5.0};
    auto direct = makeSim(adjacent);
    EXPECT_NEAR(viaBoundary->diagnostics().potentialEnergy, direct->diagnostics().potentialEnergy,
                1e-12);
}

LN_TEST(invalid_configurations_rejected) {
    LatticeExperimentConfig c = baseConfig();
    c.dt = 0.0;
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.dt = -0.1;
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.particleCount = 0;
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.species = {SpeciesParameters{-1.0, 1.0, 1.0}};
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.species = {SpeciesParameters{1.0, -0.5, 1.0}};
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.species = {SpeciesParameters{1.0, 1.0, 0.0}};
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.temperature = -1.0;
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.particleTypes = {0, 1}; // wrong length / out of range for 1 species
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c = baseConfig();
    c.particleTypes.assign(8, 5);
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
}

LN_TEST(box_must_exceed_twice_cutoff) {
    LatticeExperimentConfig c = baseConfig();
    c.boxLength = 5.0; // exactly 2*cutoff: MIC ambiguous
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
    c.boxLength = 4.0;
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
}

LN_TEST(overlapping_particles_rejected) {
    // Coincident explicit particles: singular LJ core.
    std::vector<Particle> particles(2);
    particles[0].position = {5.0, 5.0, 5.0};
    particles[1].position = {5.0, 5.0, 5.0};
    auto interaction = std::make_unique<LennardJonesInteraction>(
        std::vector<SpeciesParameters>{SpeciesParameters{1.0, 1.0, 1.0}}, 2.5);
    EXPECT_THROWS(Simulation(particles, 0.005, 10.0, std::move(interaction)), NumericalError);
    // A lattice spacing below half the largest sigma is likewise rejected
    // at creation: 8000 particles in a 5.2 box gives side 20, spacing 0.26.
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 8000;
    c.boxLength = 5.2; // > 2*cutoff (5.0), so spacing is the failing rule
    EXPECT_THROWS(createLatticeSimulation(c), std::invalid_argument);
}

LN_TEST(lattice_positions_are_distinct_with_expected_spacing) {
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 27;
    c.boxLength = 6.0;
    auto sim = createLatticeSimulation(c);
    EXPECT_TRUE(sim->particles().size() == 27);
    EXPECT_NEAR(minimumPairSeparation(sim->particles()), 2.0, 1e-12);
    for (const Particle &p : sim->particles()) {
        EXPECT_TRUE(p.position.x >= 0.0 && p.position.x < 6.0);
        EXPECT_TRUE(p.position.y >= 0.0 && p.position.y < 6.0);
        EXPECT_TRUE(p.position.z >= 0.0 && p.position.z < 6.0);
    }
}

LN_TEST(multi_type_pair_energy_uses_combining_rules) {
    LatticeExperimentConfig c = baseConfig();
    c.particleCount = 2;
    c.boxLength = 10.0;
    c.species = {SpeciesParameters{1.0, 1.0, 1.0}, SpeciesParameters{2.0, 4.0, 1.0}};
    c.particleTypes = {0, 1};
    // side = 2 for N=2 -> spacing 5.0, too far apart to interact; instead
    // verify via a directly constructed pair.
    std::vector<Particle> particles(2);
    particles[0].position = {5.0, 5.0, 5.0};
    particles[1].position = {6.5, 5.0, 5.0}; // r = 1.5 = sigma_ij (1,2)
    particles[1].typeIndex = 1;
    LennardJonesInteraction lj(c.species, 2.5);
    auto sim = Simulation(particles, 0.005, 10.0,
                          std::make_unique<LennardJonesInteraction>(c.species, 2.5));
    const PairParameters ab = lj.parametersFor(0, 1);
    EXPECT_NEAR(sim.diagnostics().potentialEnergy, lj.potentialEnergy(1.5, ab), 1e-12);
    (void)c;
}

LN_TEST(numerical_failure_enters_failed_state_until_reset) {
    // Drive a pair into the singular core with a large timestep and a
    // head-on approach: eventually a step must fail cleanly (never NaN
    // silently propagated as a "successful" state).
    auto sim = twoParticles(1.2, 0.05, 1.0, {2.0, 0, 0}, {-2.0, 0, 0});
    bool failed = false;
    for (int i = 0; i < 10000 && !failed; ++i) {
        try {
            sim->step();
        } catch (const NumericalError &) {
            failed = true;
        }
    }
    if (failed) {
        EXPECT_TRUE(sim->failed());
        EXPECT_THROWS(sim->step(), std::logic_error);
        sim->reset();
        EXPECT_TRUE(!sim->failed());
        // After reset the initial snapshot (with its velocities) is
        // restored, and stepping works again.
        sim->step(10);
    }
    // If the pair never got singular within the budget, the test still
    // requires that every observed state stayed finite.
    for (const Particle &p : sim->particles()) {
        EXPECT_TRUE(p.position.isFinite());
        EXPECT_TRUE(p.velocity.isFinite());
    }
}
