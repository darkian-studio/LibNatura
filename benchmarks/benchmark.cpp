// Performance baseline for the v1 reference (brute-force) implementation.
//
// Usage: libnatura_benchmark [particleCount] [steps]
// Default: 1000 particles, 200 timed steps after a short warm-up.
// Prints throughput with enough context to interpret it; see
// docs/PERFORMANCE.md for the recorded run on a documented machine.

#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <iostream>

#include "libnatura/simulation.hpp"
#include "libnatura/version.hpp"

int main(int argc, char **argv) {
    const std::uint32_t particleCount =
        argc > 1 ? static_cast<std::uint32_t>(std::strtoul(argv[1], nullptr, 10)) : 1000;
    const std::uint32_t timedSteps =
        argc > 2 ? static_cast<std::uint32_t>(std::strtoul(argv[2], nullptr, 10)) : 200;

    libnatura::LatticeExperimentConfig config;
    config.particleCount = particleCount;
    // Box sized for a lattice spacing of 1.5 sigma (sigma = 1).
    std::uint32_t side = 1;
    while (side * side * side < particleCount)
        ++side;
    config.boxLength = 1.5 * static_cast<double>(side);
    config.dt = 0.005;
    config.cutoff = 2.5;
    config.species = {{1.0, 1.0, 1.0}};
    config.temperature = 1.0;
    config.seed = 42;

    auto sim = libnatura::createLatticeSimulation(config);
    sim->step(20); // warm-up (not timed)

    const auto start = std::chrono::steady_clock::now();
    sim->step(timedSteps);
    const auto end = std::chrono::steady_clock::now();
    const double seconds = std::chrono::duration<double>(end - start).count();

    const libnatura::Diagnostics d = sim->diagnostics();
    std::cout << "libnatura benchmark (brute-force reference)\n"
              << "engine version: " << libnatura::kEngineVersion << "\n"
              << "particles: " << particleCount << "\n"
              << "timed timesteps: " << timedSteps << "\n"
              << "wall seconds: " << seconds << "\n"
              << "timesteps/second: " << (seconds > 0 ? timedSteps / seconds : 0.0) << "\n"
              << "particle-steps/second: "
              << (seconds > 0 ? particleCount * timedSteps / seconds : 0.0) << "\n"
              << "pair evaluations/step: "
              << static_cast<std::uint64_t>(particleCount) * (particleCount - 1) / 2 << "\n"
              << "final total energy: " << d.totalEnergy << "\n"
              << "final temperature (KE): " << d.temperature << "\n";
    return 0;
}
