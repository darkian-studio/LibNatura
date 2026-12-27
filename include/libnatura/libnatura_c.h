#ifndef LIBNATURA_LIBNATURA_C_H
#define LIBNATURA_LIBNATURA_C_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Stable C ABI between clients (Flutter/Dart via dart:ffi, Python later)
/// and the C++ engine. No C++ types, exceptions, STL containers or owning
/// pointers cross this boundary.
///
/// Ownership rules:
///  - The caller owns every input buffer and may free it as soon as a call
///    returns; the engine copies all configuration data at creation.
///  - A simulation handle returned by ln_create() is owned by the caller
///    and must be released exactly once with ln_destroy(). NULL is safe.
///  - Output buffers (positions etc.) are caller-allocated with capacity
///    >= 3*particleCount; the engine writes into them and never retains them.
///  - ln_last_error_message() returns thread-local storage valid until the
///    next ABI call on the same thread; copy it promptly if needed.
///
/// All functions are safe to call with NULL handles (returning
/// LN_ERROR_INVALID_ARGUMENT, except ln_destroy/ln_particle_count).
/// A single handle must not be mutated concurrently from several threads;
/// independent handles on independent threads are fine.

/// Packed ABI version: (major << 16) | minor. Current: 1.0.
uint32_t ln_abi_version(void);

/// Engine semantic version string, e.g. "1.0.0" (static storage).
const char *ln_engine_version(void);

/// Message for the most recent failure on this thread ("" if none).
const char *ln_last_error_message(void);

typedef int32_t LnStatus;
#define LN_OK 0
#define LN_ERROR_INVALID_ARGUMENT 1
#define LN_ERROR_INVALID_STATE 2
#define LN_ERROR_NUMERICAL_FAILURE 3
#define LN_ERROR_OUT_OF_MEMORY 4
#define LN_ERROR_INTERNAL 5

/// Opaque simulation handle.
typedef struct LnSimulation LnSimulation;

/// Creation configuration. Set `structSize` to sizeof(LnConfig) and
/// `configVersion` to LN_CONFIG_VERSION; the engine validates both so the
/// layout can evolve without silently misreading old callers.
#define LN_CONFIG_VERSION 1u

typedef struct LnConfig {
    uint32_t structSize;
    uint32_t configVersion;
    double dt;        ///< Fixed Velocity Verlet timestep (> 0).
    double cutoff;    ///< Interaction cutoff length (> 0, < boxLength/2).
    double boxLength; ///< Cubic periodic box edge (> 2*cutoff).
    uint32_t particleCount;
    uint32_t typeCount; ///< Number of entries in each per-type array (>= 1).
    /// Per-type arrays, each of length typeCount; copied by ln_create.
    const double *sigma;
    const double *epsilon;
    const double *mass;
    /// Optional per-particle type indices (particleCount entries);
    /// NULL means every particle is type 0.
    const uint32_t *particleTypes;
    double temperature; ///< Initial temperature (reduced units, >= 0).
    uint64_t seed;      ///< Deterministic seed for initial velocities.
} LnConfig;

/// Create a lattice simulation (see the C++ LatticeExperimentConfig for the
/// exact placement/velocity rules). On success *outSimulation owns the
/// handle; on failure it is set to NULL and a message is available via
/// ln_last_error_message().
LnStatus ln_create(const LnConfig *config, LnSimulation **outSimulation);

/// Release a handle. NULL is a no-op.
void ln_destroy(LnSimulation *simulation);

/// Advance `stepCount` fixed timesteps. If a numerical failure occurs
/// part-way, steps already taken stand, the simulation enters its failed
/// state, and LN_ERROR_NUMERICAL_FAILURE is returned.
LnStatus ln_step(LnSimulation *simulation, uint32_t stepCount);

/// Restore the exact initial state.
LnStatus ln_reset(LnSimulation *simulation);

/// Particle count, or 0 for a NULL handle.
uint32_t ln_particle_count(const LnSimulation *simulation);

/// Copy 3*particleCount doubles (x,y,z per particle) into caller storage.
/// Observation only: these never modify simulation state.
LnStatus ln_copy_positions(const LnSimulation *simulation, double *out, uint32_t capacity);
LnStatus ln_copy_velocities(const LnSimulation *simulation, double *out, uint32_t capacity);
LnStatus ln_copy_forces(const LnSimulation *simulation, double *out, uint32_t capacity);
/// Copy per-particle masses / type indices (particleCount entries each).
LnStatus ln_copy_masses(const LnSimulation *simulation, double *out, uint32_t capacity);
LnStatus ln_copy_particle_types(const LnSimulation *simulation, uint32_t *out, uint32_t capacity);

typedef struct LnDiagnostics {
    uint32_t structSize; ///< Set to sizeof(LnDiagnostics) by the caller.
    uint32_t state;      ///< 0 = ready, 1 = failed (see ln_reset to recover).
    double time;         ///< Simulation time (stepCount * dt), not wall clock.
    uint64_t stepCount;
    double dt;
    double boxLength;
    double kineticEnergy;
    double potentialEnergy;
    double totalEnergy;
    double momentumX;
    double momentumY;
    double momentumZ;
    double temperature; ///< Reduced temperature from KE (kB = 1), 3N-3 dof for N>1.
    double maxForceMagnitude;
} LnDiagnostics;

LnStatus ln_get_diagnostics(const LnSimulation *simulation, LnDiagnostics *outDiagnostics);

#ifdef __cplusplus
} // extern "C"
#endif

#endif // LIBNATURA_LIBNATURA_C_H
