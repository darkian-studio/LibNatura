#include <cmath>

#include "libnatura/lennard_jones.hpp"
#include "test_harness.hpp"

using namespace libnatura;

namespace {

std::vector<SpeciesParameters> oneSpecies(double sigma = 1.0, double epsilon = 1.0) {
    return {SpeciesParameters{sigma, epsilon, 1.0}};
}

} // namespace

LN_TEST(lj_energy_matches_analytic_unshifted_plus_shift) {
    LennardJonesInteraction lj(oneSpecies(), 2.5);
    const PairParameters p{1.0, 1.0};
    // At the unshifted minimum r = 2^(1/6) sigma, U = -epsilon; the
    // shifted-force value must equal U(r) - U(rc) - (r-rc)U'(rc).
    const double rmin = std::pow(2.0, 1.0 / 6.0);
    const double sr6 = 0.5;
    const double sr12 = 0.25;
    const double uUnshifted = 4.0 * (sr12 - sr6); // -1
    const double src2 = 1.0 / (2.5 * 2.5);
    const double src6 = src2 * src2 * src2;
    const double src12 = src6 * src6;
    const double uCut = 4.0 * (src12 - src6);
    const double duCut = (24.0 / 2.5) * (-2.0 * src12 + src6);
    const double expected = uUnshifted - uCut - (rmin - 2.5) * duCut;
    EXPECT_NEAR(lj.potentialEnergy(rmin, p), expected, 1e-12);
}

LN_TEST(lj_energy_and_force_vanish_at_and_beyond_cutoff) {
    LennardJonesInteraction lj(oneSpecies(), 2.5);
    const PairParameters p{1.0, 1.0};
    EXPECT_NEAR(lj.potentialEnergy(2.5, p), 0.0, 1e-14);
    EXPECT_NEAR(lj.potentialEnergy(3.0, p), 0.0, 1e-14);
    // Shifted force is continuous: derivative tends to 0 at rc.
    EXPECT_NEAR(lj.potentialDerivative(2.5 - 1e-9, p), 0.0, 1e-6);
    EXPECT_NEAR(lj.potentialDerivative(3.0, p), 0.0, 1e-14);
    // Just inside the cutoff the (tiny) values are still consistent.
    EXPECT_TRUE(std::fabs(lj.potentialEnergy(2.49, p)) < 1e-3);
}

LN_TEST(lj_force_equals_negative_gradient_of_energy) {
    // Finite-difference check that evaluate()'s force is exactly the
    // gradient of potentialEnergy() (the shifted-force pair).
    LennardJonesInteraction lj(oneSpecies(), 2.5);
    const PairParameters p{1.0, 1.0};
    for (double r : {0.9, 1.0, 1.122462048309373, 1.5, 2.0, 2.4}) {
        const double h = 1e-6 * r;
        const double numericDerivative =
            (lj.potentialEnergy(r + h, p) - lj.potentialEnergy(r - h, p)) / (2 * h);
        EXPECT_NEAR(lj.potentialDerivative(r, p), numericDerivative,
                    1e-6 * std::max(1.0, std::fabs(numericDerivative)));
        // Force on particle at +x from particle at origin is -U'(r) * xhat.
        const PairEvaluation eval = lj.evaluate(Vec3{r, 0.0, 0.0}, p);
        EXPECT_NEAR(eval.forceOnFirst.x, -lj.potentialDerivative(r, p), 1e-12);
        EXPECT_NEAR(eval.energy, lj.potentialEnergy(r, p), 1e-12);
    }
}

LN_TEST(lj_force_signs_repulsive_inside_minimum_attractive_outside) {
    LennardJonesInteraction lj(oneSpecies(), 2.5);
    const PairParameters p{1.0, 1.0};
    // r < r_min: repulsion pushes the +x particle further +x.
    EXPECT_TRUE(lj.evaluate(Vec3{1.0, 0, 0}, p).forceOnFirst.x > 0.0);
    // r > r_min: attraction pulls it back toward the origin.
    EXPECT_TRUE(lj.evaluate(Vec3{1.5, 0, 0}, p).forceOnFirst.x < 0.0);
    // At r_min the unshifted force is zero; shifted force subtracts the
    // small cutoff force, so it is slightly repulsive. Check magnitude is
    // small compared with forces at r=1.
    const double rmin = std::pow(2.0, 1.0 / 6.0);
    EXPECT_TRUE(std::fabs(lj.evaluate(Vec3{rmin, 0, 0}, p).forceOnFirst.x) < 0.05);
}

LN_TEST(lj_zero_epsilon_is_free_particles) {
    LennardJonesInteraction lj(oneSpecies(1.0, 0.0), 2.5);
    const PairParameters p{0.0, 1.0};
    const PairEvaluation eval = lj.evaluate(Vec3{1.3, 0, 0}, p);
    EXPECT_NEAR(eval.energy, 0.0, 1e-15);
    EXPECT_NEAR(eval.forceOnFirst.norm(), 0.0, 1e-15);
}

LN_TEST(lj_combining_rules_lorentz_berthelot) {
    const std::vector<SpeciesParameters> species = {SpeciesParameters{1.0, 1.0, 1.0},
                                                    SpeciesParameters{2.0, 4.0, 2.0}};
    LennardJonesInteraction lj(species, 3.0);
    const PairParameters ab = lj.parametersFor(0, 1);
    EXPECT_NEAR(ab.sigma, 1.5, 1e-15);
    EXPECT_NEAR(ab.epsilon, 2.0, 1e-15); // sqrt(1*4)
    const PairParameters ba = lj.parametersFor(1, 0);
    EXPECT_NEAR(ba.sigma, ab.sigma, 1e-15);
    EXPECT_NEAR(ba.epsilon, ab.epsilon, 1e-15);
    EXPECT_THROWS(lj.parametersFor(0, 2), std::invalid_argument);
    EXPECT_THROWS(lj.parametersFor(-1, 0), std::invalid_argument);
}

LN_TEST(lj_zero_separation_is_numerical_error_not_nan) {
    LennardJonesInteraction lj(oneSpecies(), 2.5);
    const PairParameters p{1.0, 1.0};
    EXPECT_THROWS(lj.evaluate(Vec3{0, 0, 0}, p), NumericalError);
    EXPECT_THROWS(lj.evaluate(Vec3{1e-9, 0, 0}, p), NumericalError);
}

LN_TEST(lj_invalid_parameters_rejected) {
    EXPECT_THROWS(LennardJonesInteraction(oneSpecies(0.0), 2.5), std::invalid_argument);
    EXPECT_THROWS(LennardJonesInteraction(oneSpecies(1.0, -1.0), 2.5), std::invalid_argument);
    EXPECT_THROWS(LennardJonesInteraction(oneSpecies(), 0.0), std::invalid_argument);
    EXPECT_THROWS(LennardJonesInteraction({}, 2.5), std::invalid_argument);
    EXPECT_THROWS(
        LennardJonesInteraction(std::vector<SpeciesParameters>{SpeciesParameters{1, 1, 0.0}}, 2.5),
        std::invalid_argument);
}
