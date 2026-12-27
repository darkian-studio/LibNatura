#include "libnatura/lennard_jones.hpp"

#include <cmath>
#include <stdexcept>
#include <string>

namespace libnatura {
namespace {

void requireFinitePositive(double value, const char *what) {
    if (!std::isfinite(value) || value <= 0.0) {
        throw std::invalid_argument(std::string(what) + " must be finite and positive");
    }
}

/// Unshifted LJ potential derivative dU/dr at r (r > 0).
double unshiftedDerivative(double r, const PairParameters &p) {
    const double sr2 = (p.sigma * p.sigma) / (r * r);
    const double sr6 = sr2 * sr2 * sr2;
    const double sr12 = sr6 * sr6;
    return (24.0 * p.epsilon / r) * (-2.0 * sr12 + sr6);
}

double unshiftedEnergy(double r, const PairParameters &p) {
    const double sr2 = (p.sigma * p.sigma) / (r * r);
    const double sr6 = sr2 * sr2 * sr2;
    const double sr12 = sr6 * sr6;
    return 4.0 * p.epsilon * (sr12 - sr6);
}

} // namespace

LennardJonesInteraction::LennardJonesInteraction(const std::vector<SpeciesParameters> &species,
                                                 double cutoff)
    : species_(species), cutoff_(cutoff) {
    if (species_.empty()) {
        throw std::invalid_argument("at least one species is required");
    }
    requireFinitePositive(cutoff_, "cutoff");
    for (const SpeciesParameters &s : species_) {
        requireFinitePositive(s.sigma, "sigma");
        if (!std::isfinite(s.epsilon) || s.epsilon < 0.0) {
            throw std::invalid_argument("epsilon must be finite and >= 0");
        }
        requireFinitePositive(s.mass, "mass");
    }
}

PairParameters LennardJonesInteraction::parametersFor(std::int32_t typeA,
                                                      std::int32_t typeB) const {
    const auto check = [this](std::int32_t t) {
        if (t < 0 || static_cast<std::uint32_t>(t) >= species_.size()) {
            throw std::invalid_argument("particle type index out of range");
        }
    };
    check(typeA);
    check(typeB);
    const SpeciesParameters &a = species_[static_cast<std::size_t>(typeA)];
    const SpeciesParameters &b = species_[static_cast<std::size_t>(typeB)];
    // Lorentz-Berthelot combining rules.
    return {std::sqrt(a.epsilon * b.epsilon), 0.5 * (a.sigma + b.sigma)};
}

double LennardJonesInteraction::potentialEnergy(double r, const PairParameters &p) const {
    if (!(r < cutoff_))
        return 0.0;
    if (p.epsilon == 0.0)
        return 0.0;
    return unshiftedEnergy(r, p) - unshiftedEnergy(cutoff_, p) -
           (r - cutoff_) * unshiftedDerivative(cutoff_, p);
}

double LennardJonesInteraction::potentialDerivative(double r, const PairParameters &p) const {
    if (!(r < cutoff_))
        return 0.0;
    if (p.epsilon == 0.0)
        return 0.0;
    return unshiftedDerivative(r, p) - unshiftedDerivative(cutoff_, p);
}

PairEvaluation LennardJonesInteraction::evaluate(const Vec3 &displacementFirstMinusSecond,
                                                 const PairParameters &p) const {
    const double r2 = displacementFirstMinusSecond.norm2();
    // Singular core: refuse rather than emit inf/NaN forces. The threshold
    // is relative to sigma so the check is scale invariant.
    const double minSeparation = 1e-6 * p.sigma;
    if (!(r2 > minSeparation * minSeparation)) {
        throw NumericalError("particles at (near-)zero separation: Lennard-Jones force is "
                             "singular there; initial conditions must not overlap particles");
    }
    if (p.epsilon == 0.0) {
        return {0.0, Vec3{}};
    }
    const double r = std::sqrt(r2);
    const double dUdr = potentialDerivative(r, p);
    // Force on first = -(dU/dr) * displacement / r.
    const double factor = -dUdr / r;
    PairEvaluation result;
    result.energy = potentialEnergy(r, p);
    result.forceOnFirst = displacementFirstMinusSecond * factor;
    if (!result.forceOnFirst.isFinite() || !std::isfinite(result.energy)) {
        throw NumericalError("non-finite Lennard-Jones energy/force (particles too close?)");
    }
    return result;
}

} // namespace libnatura
