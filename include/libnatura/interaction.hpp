#pragma once

#include <cstdint>
#include <stdexcept>
#include <string_view>

#include "libnatura/vec3.hpp"

namespace libnatura {

/// Numerical failure during evaluation/integration (e.g. particles driven
/// to a singular separation). Distinct from argument validation so callers
/// can tell "bad configuration" apart from "the dynamics broke down".
class NumericalError : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

/// Parameters of a pair interaction between two particles, as produced by
/// an interaction model from the two species. Models stay generic: the
/// simulation core never branches on species identity.
struct PairParameters {
    double epsilon = 0.0;
    double sigma = 0.0;
};

struct PairEvaluation {
    /// Pair potential energy contribution (with the model's cutoff treatment).
    double energy = 0.0;
    /// Force exerted on the first particle by the second.
    Vec3 forceOnFirst{};
};

/// General pair-interaction abstraction.
///
/// Implementations receive the minimum-image displacement
/// (positionFirst - positionSecond) and the pair parameters, and must
/// return an energy and a force that are mutually consistent
/// (force = -gradient of energy) for the model's stated cutoff treatment.
/// Forces must obey Newton's third law by construction: the core applies
/// +F to the first particle and -F to the second.
class PairInteraction {
public:
    virtual ~PairInteraction() = default;

    /// Human-readable model identifier recorded with experiments.
    virtual std::string_view name() const noexcept = 0;

    /// Number of species this model was parameterised for.
    virtual std::uint32_t typeCount() const noexcept = 0;

    /// Pair parameters for a species combination (combining rules live here).
    virtual PairParameters parametersFor(std::int32_t typeA, std::int32_t typeB) const = 0;

    /// Interaction range: pairs at or beyond this separation do not interact.
    virtual double cutoffLength() const noexcept = 0;

    /// Evaluate one pair. Precondition (enforced by the core):
    /// 0 < |displacement| < cutoffLength().
    virtual PairEvaluation evaluate(const Vec3 &displacementFirstMinusSecond,
                                    const PairParameters &parameters) const = 0;
};

} // namespace libnatura
