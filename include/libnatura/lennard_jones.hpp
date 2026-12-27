#pragma once

#include <cstdint>
#include <vector>

#include "libnatura/interaction.hpp"
#include "libnatura/particle.hpp"

namespace libnatura {

/// Lennard-Jones pair potential with a shifted-force cutoff.
///
/// Unshifted potential (reduced units, kB = 1):
///   U(r) = 4*epsilon*[ (sigma/r)^12 - (sigma/r)^6 ]
///
/// With a finite cutoff rc the model uses the shifted-force form
///   U_sf(r) = U(r) - U(rc) - (r - rc)*U'(rc)   for r < rc, else 0,
/// whose derivative U'(r) - U'(rc) vanishes at rc. Energy and force are
/// therefore both continuous at the cutoff, which keeps total energy well
/// behaved (to integrator accuracy) when pairs cross rc. This is an
/// *effective* potential: it is not a law of nature and represents no
/// specific chemistry. See docs/MODEL.md.
///
/// Species are combined with the Lorentz-Berthelot rules:
///   sigma_ij   = (sigma_i + sigma_j) / 2
///   epsilon_ij = sqrt(epsilon_i * epsilon_j)
class LennardJonesInteraction final : public PairInteraction {
public:
    /// Throws std::invalid_argument on non-positive sigma/cutoff, negative
    /// epsilon, empty species table, or non-finite parameters.
    LennardJonesInteraction(const std::vector<SpeciesParameters> &species, double cutoff);

    std::string_view name() const noexcept override { return "lennard-jones-shifted-force"; }
    std::uint32_t typeCount() const noexcept override {
        return static_cast<std::uint32_t>(species_.size());
    }
    PairParameters parametersFor(std::int32_t typeA, std::int32_t typeB) const override;
    double cutoffLength() const noexcept override { return cutoff_; }
    PairEvaluation evaluate(const Vec3 &displacementFirstMinusSecond,
                            const PairParameters &parameters) const override;

    /// Shifted-force potential energy at separation r (0 for r >= cutoff).
    /// Exposed for tests and documentation; the force loop uses evaluate().
    double potentialEnergy(double r, const PairParameters &parameters) const;

    /// dU_sf/dr at separation r (0 for r >= cutoff).
    double potentialDerivative(double r, const PairParameters &parameters) const;

private:
    std::vector<SpeciesParameters> species_;
    double cutoff_ = 0.0;
};

} // namespace libnatura
