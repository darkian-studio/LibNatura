#include <cmath>
#include <cstring>
#include <vector>

#include "libnatura/libnatura_c.h"
#include "test_harness.hpp"

namespace {

struct Fixture {
    double sigma[1] = {1.0};
    double epsilon[1] = {1.0};
    double mass[1] = {1.0};
    LnConfig config{};
    LnSimulation *sim = nullptr;

    Fixture() {
        config.structSize = sizeof(LnConfig);
        config.configVersion = LN_CONFIG_VERSION;
        config.dt = 0.005;
        config.cutoff = 2.5;
        config.boxLength = 6.0;
        config.particleCount = 27;
        config.typeCount = 1;
        config.sigma = sigma;
        config.epsilon = epsilon;
        config.mass = mass;
        config.particleTypes = nullptr;
        config.temperature = 0.5;
        config.seed = 42;
    }
    ~Fixture() { ln_destroy(sim); }
    Fixture(const Fixture &) = delete;
};

} // namespace

LN_TEST(capi_version_and_lifecycle) {
    EXPECT_TRUE((ln_abi_version() >> 16) == 1u);
    EXPECT_TRUE(std::strlen(ln_engine_version()) > 0);
    Fixture f;
    EXPECT_TRUE(ln_create(&f.config, &f.sim) == LN_OK);
    EXPECT_TRUE(f.sim != nullptr);
    EXPECT_TRUE(ln_particle_count(f.sim) == 27);
    EXPECT_TRUE(ln_step(f.sim, 10) == LN_OK);
    LnDiagnostics d{};
    d.structSize = sizeof(LnDiagnostics);
    EXPECT_TRUE(ln_get_diagnostics(f.sim, &d) == LN_OK);
    EXPECT_TRUE(d.stepCount == 10);
    EXPECT_NEAR(d.time, 0.05, 1e-12);
    EXPECT_NEAR(d.dt, 0.005, 1e-15);
    EXPECT_TRUE(d.state == 0);
    EXPECT_TRUE(ln_reset(f.sim) == LN_OK);
    EXPECT_TRUE(ln_get_diagnostics(f.sim, &d) == LN_OK);
    EXPECT_TRUE(d.stepCount == 0);
    ln_destroy(f.sim);
    f.sim = nullptr;
    ln_destroy(nullptr); // must be safe
    EXPECT_TRUE(ln_particle_count(nullptr) == 0);
}

LN_TEST(capi_copy_buffers_match_diagnostics_and_are_passive) {
    Fixture f;
    EXPECT_TRUE(ln_create(&f.config, &f.sim) == LN_OK);
    EXPECT_TRUE(ln_step(f.sim, 20) == LN_OK);
    std::vector<double> pos(3 * 27), vel(3 * 27), force(3 * 27);
    std::vector<double> posAgain(3 * 27);
    EXPECT_TRUE(ln_copy_positions(f.sim, pos.data(), pos.size()) == LN_OK);
    EXPECT_TRUE(ln_copy_velocities(f.sim, vel.data(), vel.size()) == LN_OK);
    EXPECT_TRUE(ln_copy_forces(f.sim, force.data(), force.size()) == LN_OK);
    EXPECT_TRUE(ln_copy_positions(f.sim, posAgain.data(), posAgain.size()) == LN_OK);
    EXPECT_TRUE(pos == posAgain); // repeated observation changes nothing
    for (double v : pos)
        EXPECT_TRUE(std::isfinite(v));
    // Kinetic energy recomputed independently from copied velocities.
    double ke = 0.0;
    for (std::size_t i = 0; i < vel.size(); ++i)
        ke += 0.5 * vel[i] * vel[i];
    LnDiagnostics d{};
    d.structSize = sizeof(LnDiagnostics);
    EXPECT_TRUE(ln_get_diagnostics(f.sim, &d) == LN_OK);
    EXPECT_NEAR(d.kineticEnergy, ke, 1e-9);
}

LN_TEST(capi_invalid_arguments_are_reported_not_crashes) {
    Fixture f;
    LnSimulation *sim = nullptr;
    EXPECT_TRUE(ln_create(nullptr, &sim) == LN_ERROR_INVALID_ARGUMENT);
    EXPECT_TRUE(sim == nullptr);
    EXPECT_TRUE(ln_create(&f.config, nullptr) == LN_ERROR_INVALID_ARGUMENT);
    LnConfig bad = f.config;
    bad.structSize = 4;
    EXPECT_TRUE(ln_create(&bad, &sim) == LN_ERROR_INVALID_ARGUMENT);
    EXPECT_TRUE(std::strlen(ln_last_error_message()) > 0);
    bad = f.config;
    bad.dt = -1.0;
    EXPECT_TRUE(ln_create(&bad, &sim) == LN_ERROR_INVALID_ARGUMENT);
    bad = f.config;
    bad.boxLength = 5.0; // <= 2*cutoff
    EXPECT_TRUE(ln_create(&bad, &sim) == LN_ERROR_INVALID_ARGUMENT);
    bad = f.config;
    bad.sigma = nullptr;
    EXPECT_TRUE(ln_create(&bad, &sim) == LN_ERROR_INVALID_ARGUMENT);

    EXPECT_TRUE(ln_create(&f.config, &f.sim) == LN_OK);
    EXPECT_TRUE(ln_step(nullptr, 1) == LN_ERROR_INVALID_ARGUMENT);
    EXPECT_TRUE(ln_reset(nullptr) == LN_ERROR_INVALID_ARGUMENT);
    double small[3] = {};
    EXPECT_TRUE(ln_copy_positions(f.sim, small, 3) == LN_ERROR_INVALID_ARGUMENT);
    EXPECT_TRUE(ln_copy_positions(nullptr, small, 3) == LN_ERROR_INVALID_ARGUMENT);
    LnDiagnostics d{};
    d.structSize = 4;
    EXPECT_TRUE(ln_get_diagnostics(f.sim, &d) == LN_ERROR_INVALID_ARGUMENT);
    EXPECT_TRUE(ln_get_diagnostics(nullptr, &d) == LN_ERROR_INVALID_ARGUMENT);
}

LN_TEST(capi_types_and_masses_copy) {
    double sigma[2] = {1.0, 2.0};
    double epsilon[2] = {1.0, 4.0};
    double mass[2] = {1.0, 3.0};
    uint32_t types[2] = {0, 1};
    LnConfig config{};
    config.structSize = sizeof(LnConfig);
    config.configVersion = LN_CONFIG_VERSION;
    config.dt = 0.005;
    config.cutoff = 2.5;
    config.boxLength = 10.0;
    config.particleCount = 2;
    config.typeCount = 2;
    config.sigma = sigma;
    config.epsilon = epsilon;
    config.mass = mass;
    config.particleTypes = types;
    config.temperature = 0.0;
    config.seed = 1;
    LnSimulation *sim = nullptr;
    EXPECT_TRUE(ln_create(&config, &sim) == LN_OK);
    double masses[2] = {};
    uint32_t copiedTypes[2] = {};
    EXPECT_TRUE(ln_copy_masses(sim, masses, 2) == LN_OK);
    EXPECT_TRUE(ln_copy_particle_types(sim, copiedTypes, 2) == LN_OK);
    EXPECT_NEAR(masses[0], 1.0, 1e-15);
    EXPECT_NEAR(masses[1], 3.0, 1e-15);
    EXPECT_TRUE(copiedTypes[0] == 0 && copiedTypes[1] == 1);
    // Caller may free/reuse its arrays immediately: mutating them after
    // creation must not affect the engine (it copied the values).
    sigma[0] = 99.0;
    EXPECT_TRUE(ln_step(sim, 5) == LN_OK);
    ln_destroy(sim);
}
