#include "libnatura/simulation.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <stdexcept>
#include <string>

#include "libnatura/lennard_jones.hpp"

namespace libnatura {
namespace {

bool finitePositive(double v) { return std::isfinite(v) && v > 0.0; }

/// Deterministic RNG (SplitMix64): identical output on every platform,
/// unlike std::normal_distribution whose algorithm is not standardised.
/// Normals come from Box-Muller on uniforms derived from SplitMix64.
class SplitMix64 {
public:
    explicit SplitMix64(std::uint64_t seed) : state_(seed) {}

    std::uint64_t nextUint64() {
        std::uint64_t z = (state_ += 0x9e3779b97f4a7c15ULL);
        z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
        z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
        return z ^ (z >> 31);
    }

    /// Uniform in [0, 1).
    double nextUniform() {
        return static_cast<double>(nextUint64() >> 11) * (1.0 / 9007199254740992.0); // 2^-53
    }

    double nextNormal() {
        if (hasSpare_) {
            hasSpare_ = false;
            return spare_;
        }
        double u1 = 0.0;
        while (u1 <= 0.0)
            u1 = nextUniform(); // avoid log(0)
        const double u2 = nextUniform();
        const double radius = std::sqrt(-2.0 * std::log(u1));
        const double theta = 2.0 * 3.14159265358979311600 * u2;
        spare_ = radius * std::sin(theta);
        hasSpare_ = true;
        return radius * std::cos(theta);
    }

private:
    std::uint64_t state_;
    double spare_ = 0.0;
    bool hasSpare_ = false;
};

} // namespace

Simulation::Simulation(std::vector<Particle> particles, double dt, double boxLength,
                       std::unique_ptr<PairInteraction> interaction)
    : interaction_(std::move(interaction)) {
    if (!interaction_) {
        throw std::invalid_argument("an interaction model is required");
    }
    if (!finitePositive(dt)) {
        throw std::invalid_argument("timestep dt must be finite and positive");
    }
    if (!finitePositive(boxLength)) {
        throw std::invalid_argument("box length must be finite and positive");
    }
    if (!(boxLength > 2.0 * interaction_->cutoffLength())) {
        throw std::invalid_argument("box length must exceed twice the interaction cutoff for the "
                                    "minimum-image convention to be unambiguous");
    }
    if (particles.empty()) {
        throw std::invalid_argument("at least one particle is required");
    }
    const std::uint32_t typeCount = interaction_->typeCount();
    for (const Particle &p : particles) {
        if (!p.position.isFinite() || !p.velocity.isFinite()) {
            throw std::invalid_argument("particle positions/velocities must be finite");
        }
        if (!finitePositive(p.mass)) {
            throw std::invalid_argument("particle mass must be finite and positive");
        }
        if (p.typeIndex < 0 || static_cast<std::uint32_t>(p.typeIndex) >= typeCount) {
            throw std::invalid_argument("particle type index out of range");
        }
    }
    dt_ = dt;
    boxLength_ = boxLength;
    particles_ = std::move(particles);
    wrapPositions();
    initialParticles_ = particles_;
    previousForces_.assign(particles_.size(), Vec3{});
    computeForces(); // throws NumericalError on singular initial pairs
}

void Simulation::wrapPositions() {
    for (Particle &p : particles_) {
        Vec3 &pos = p.position;
        pos.x -= boxLength_ * std::floor(pos.x / boxLength_);
        pos.y -= boxLength_ * std::floor(pos.y / boxLength_);
        pos.z -= boxLength_ * std::floor(pos.z / boxLength_);
    }
}

void Simulation::computeForces() {
    for (Particle &p : particles_)
        p.force = Vec3{};
    potentialEnergy_ = 0.0;
    const double cutoff = interaction_->cutoffLength();
    const double cutoff2 = cutoff * cutoff;
    const std::size_t n = particles_.size();
    for (std::size_t i = 0; i < n; ++i) {
        for (std::size_t j = i + 1; j < n; ++j) {
            Particle &pi = particles_[i];
            Particle &pj = particles_[j];
            Vec3 disp = pi.position - pj.position;
            // Minimum-image convention for the periodic cubic box.
            disp.x -= boxLength_ * std::round(disp.x / boxLength_);
            disp.y -= boxLength_ * std::round(disp.y / boxLength_);
            disp.z -= boxLength_ * std::round(disp.z / boxLength_);
            if (disp.norm2() >= cutoff2)
                continue;
            const PairParameters params = interaction_->parametersFor(pi.typeIndex, pj.typeIndex);
            const PairEvaluation eval = interaction_->evaluate(disp, params);
            pi.force += eval.forceOnFirst;
            pj.force -= eval.forceOnFirst; // Newton's third law, exactly
            potentialEnergy_ += eval.energy;
        }
    }
}

void Simulation::step() {
    if (failed_) {
        throw std::logic_error("simulation is in a failed state; call reset() before stepping");
    }
    const double halfDt2 = 0.5 * dt_ * dt_;
    // Reuse the scratch buffer: no allocation or copy of the particle array.
    for (std::size_t i = 0; i < particles_.size(); ++i) {
        previousForces_[i] = particles_[i].force;
    }
    try {
        for (std::size_t i = 0; i < particles_.size(); ++i) {
            Particle &p = particles_[i];
            const double invMass = 1.0 / p.mass;
            p.position += p.velocity * dt_ + p.force * (halfDt2 * invMass);
            if (!p.position.isFinite()) {
                throw NumericalError("non-finite position during integration");
            }
        }
        wrapPositions();
        computeForces();
    } catch (...) {
        failed_ = true;
        throw;
    }
    for (std::size_t i = 0; i < particles_.size(); ++i) {
        Particle &p = particles_[i];
        const double invMass = 1.0 / p.mass;
        p.velocity += (previousForces_[i] + p.force) * (0.5 * dt_ * invMass);
        if (!p.velocity.isFinite()) {
            failed_ = true;
            throw NumericalError("non-finite velocity during integration");
        }
    }
    time_ += dt_;
    ++stepCount_;
}

void Simulation::step(std::uint32_t count) {
    for (std::uint32_t s = 0; s < count; ++s)
        step();
}

void Simulation::reset() {
    particles_ = initialParticles_;
    time_ = 0.0;
    stepCount_ = 0;
    failed_ = false;
    try {
        computeForces();
    } catch (...) {
        failed_ = true;
        throw;
    }
}

Diagnostics Simulation::diagnostics() const {
    Diagnostics d;
    d.time = time_;
    d.stepCount = stepCount_;
    double kinetic = 0.0;
    Vec3 momentum{};
    double maxForce = 0.0;
    for (const Particle &p : particles_) {
        kinetic += 0.5 * p.mass * p.velocity.norm2();
        momentum += p.velocity * p.mass;
        maxForce = std::max(maxForce, p.force.norm());
    }
    d.kineticEnergy = kinetic;
    d.potentialEnergy = potentialEnergy_;
    d.totalEnergy = kinetic + potentialEnergy_;
    d.momentum = momentum;
    const double n = static_cast<double>(particles_.size());
    const double dof = particles_.size() > 1 ? 3.0 * n - 3.0 : 3.0 * n;
    d.temperature = particles_.empty() ? 0.0 : 2.0 * kinetic / dof;
    d.maxForceMagnitude = maxForce;
    return d;
}

double minimumPairSeparation(const std::vector<Particle> &particles) {
    double best = std::numeric_limits<double>::infinity();
    for (std::size_t i = 0; i < particles.size(); ++i) {
        for (std::size_t j = i + 1; j < particles.size(); ++j) {
            best = std::min(best, (particles[i].position - particles[j].position).norm());
        }
    }
    return best;
}

std::unique_ptr<Simulation> createLatticeSimulation(const LatticeExperimentConfig &config) {
    if (config.particleCount == 0) {
        throw std::invalid_argument("particle count must be at least 1");
    }
    if (config.species.empty()) {
        throw std::invalid_argument("at least one species is required");
    }
    if (!finitePositive(config.boxLength)) {
        throw std::invalid_argument("box length must be finite and positive");
    }
    if (!finitePositive(config.dt)) {
        throw std::invalid_argument("timestep dt must be finite and positive");
    }
    if (!finitePositive(config.cutoff)) {
        throw std::invalid_argument("cutoff must be finite and positive");
    }
    if (!(config.boxLength > 2.0 * config.cutoff)) {
        throw std::invalid_argument("box length must exceed twice the cutoff for the minimum-image "
                                    "convention to be unambiguous");
    }
    if (!std::isfinite(config.temperature) || config.temperature < 0.0) {
        throw std::invalid_argument("temperature must be finite and >= 0");
    }
    for (const SpeciesParameters &s : config.species) {
        if (!finitePositive(s.sigma)) {
            throw std::invalid_argument("sigma must be finite and positive");
        }
        if (!std::isfinite(s.epsilon) || s.epsilon < 0.0) {
            throw std::invalid_argument("epsilon must be finite and >= 0");
        }
        if (!finitePositive(s.mass)) {
            throw std::invalid_argument("mass must be finite and positive");
        }
    }
    if (!config.particleTypes.empty() && config.particleTypes.size() != config.particleCount) {
        throw std::invalid_argument("particleTypes, when given, must have one entry per particle");
    }

    // Cubic lattice geometry.
    std::uint32_t side = 1;
    while (static_cast<double>(side) * side * side < config.particleCount) {
        ++side;
    }
    const double spacing = config.boxLength / static_cast<double>(side);
    double maxSigma = 0.0;
    for (const SpeciesParameters &s : config.species) {
        maxSigma = std::max(maxSigma, s.sigma);
    }
    if (spacing < 0.5 * maxSigma) {
        throw std::invalid_argument(
            "lattice spacing is less than half the largest sigma: particles "
            "would start inside each other's repulsive cores. Increase the "
            "box length or reduce the particle count");
    }

    std::vector<Particle> particles;
    particles.reserve(config.particleCount);
    for (std::uint32_t k = 0; k < config.particleCount; ++k) {
        const std::uint32_t ix = k % side;
        const std::uint32_t iy = (k / side) % side;
        const std::uint32_t iz = k / (side * side);
        std::int32_t type = 0;
        if (!config.particleTypes.empty())
            type = config.particleTypes[k];
        if (type < 0 || static_cast<std::uint32_t>(type) >= config.species.size()) {
            throw std::invalid_argument("particle type index out of range");
        }
        Particle p;
        p.position = {(static_cast<double>(ix) + 0.5) * spacing,
                      (static_cast<double>(iy) + 0.5) * spacing,
                      (static_cast<double>(iz) + 0.5) * spacing};
        p.mass = config.species[static_cast<std::size_t>(type)].mass;
        p.typeIndex = type;
        particles.push_back(p);
    }

    // Seeded Maxwell-Boltzmann initial velocities (initialisation only).
    if (config.temperature > 0.0 && particles.size() > 1) {
        SplitMix64 rng(config.seed);
        for (Particle &p : particles) {
            const double scale = std::sqrt(config.temperature / p.mass);
            p.velocity = {rng.nextNormal() * scale, rng.nextNormal() * scale,
                          rng.nextNormal() * scale};
        }
        // Remove centre-of-mass momentum so the initial total momentum is 0.
        double totalMass = 0.0;
        Vec3 momentum{};
        for (const Particle &p : particles) {
            totalMass += p.mass;
            momentum += p.velocity * p.mass;
        }
        const Vec3 comVelocity = momentum / totalMass;
        double kinetic = 0.0;
        for (Particle &p : particles) {
            p.velocity -= comVelocity;
            kinetic += 0.5 * p.mass * p.velocity.norm2();
        }
        // Rescale to exactly the target temperature (3N-3 degrees of freedom
        // remain after removing the centre-of-mass motion).
        const double dof = 3.0 * static_cast<double>(particles.size()) - 3.0;
        const double currentTemperature = 2.0 * kinetic / dof;
        if (currentTemperature > 0.0) {
            const double rescale = std::sqrt(config.temperature / currentTemperature);
            for (Particle &p : particles)
                p.velocity *= rescale;
        }
    }

    auto interaction = std::make_unique<LennardJonesInteraction>(config.species, config.cutoff);
    return std::make_unique<Simulation>(std::move(particles), config.dt, config.boxLength,
                                        std::move(interaction));
}

} // namespace libnatura
