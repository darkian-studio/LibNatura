#pragma once

#include <cstdint>

#include "libnatura/vec3.hpp"

namespace libnatura {

/// Parameters identifying one particle species ("type") to an interaction.
/// The interaction combines species parameters for each pair; it never
/// branches on concrete species identities.
struct SpeciesParameters {
    /// Lennard-Jones length scale sigma (reduced units).
    double sigma = 1.0;
    /// Lennard-Jones well depth epsilon (reduced units). Zero is allowed and
    /// gives non-interacting (ideal) particles.
    double epsilon = 1.0;
    /// Particle mass (reduced units). Must be positive for dynamics.
    double mass = 1.0;
};

/// Explicit dynamical state of one particle. `force` is scratch/state kept
/// with the particle so force evaluation needs no per-step allocation;
/// observation code must treat it as read-only.
struct Particle {
    Vec3 position;
    Vec3 velocity;
    Vec3 force;
    double mass = 1.0;
    /// Index into the species parameter table used by the interaction.
    std::int32_t typeIndex = 0;
};

} // namespace libnatura
