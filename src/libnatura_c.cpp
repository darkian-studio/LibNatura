#include "libnatura/libnatura_c.h"

#include <new>
#include <string>
#include <vector>

#include "libnatura/simulation.hpp"
#include "libnatura/version.hpp"

// Defines the opaque C struct tag; clients only ever see the pointer.
struct LnSimulation {
    libnatura::Simulation simulation;
};

namespace {

thread_local std::string g_lastError;

LnStatus fail(const std::string &message, LnStatus status) {
    g_lastError = message;
    return status;
}

template <typename Fn> LnStatus guarded(Fn &&fn) {
    try {
        fn();
        g_lastError.clear();
        return LN_OK;
    } catch (const libnatura::NumericalError &e) {
        return fail(e.what(), LN_ERROR_NUMERICAL_FAILURE);
    } catch (const std::invalid_argument &e) {
        return fail(e.what(), LN_ERROR_INVALID_ARGUMENT);
    } catch (const std::logic_error &e) {
        return fail(e.what(), LN_ERROR_INVALID_STATE);
    } catch (const std::bad_alloc &) {
        return fail("out of memory", LN_ERROR_OUT_OF_MEMORY);
    } catch (const std::exception &e) {
        return fail(e.what(), LN_ERROR_INTERNAL);
    } catch (...) {
        return fail("unknown error", LN_ERROR_INTERNAL);
    }
}

using libnatura::Simulation;

void copyVec3s(const LnSimulation *sim, double *out, uint32_t capacity, const char *what,
               libnatura::Vec3 (*select)(const libnatura::Particle &)) {
    const std::uint32_t n = sim ? sim->simulation.particles().size() : 0;
    if (!sim || !out) {
        throw std::invalid_argument(std::string(what) + ": null argument");
    }
    if (capacity < 3u * n) {
        throw std::invalid_argument(std::string(what) + ": output capacity too small");
    }
    for (std::uint32_t i = 0; i < n; ++i) {
        const libnatura::Vec3 v = select(sim->simulation.particles()[i]);
        out[3u * i] = v.x;
        out[3u * i + 1] = v.y;
        out[3u * i + 2] = v.z;
    }
}

} // namespace

extern "C" {

uint32_t ln_abi_version(void) { return libnatura::kAbiVersion; }

const char *ln_engine_version(void) { return libnatura::kEngineVersion; }

const char *ln_last_error_message(void) { return g_lastError.c_str(); }

LnStatus ln_create(const LnConfig *config, LnSimulation **outSimulation) {
    if (outSimulation)
        *outSimulation = nullptr;
    if (!config || !outSimulation) {
        return fail("ln_create: null argument", LN_ERROR_INVALID_ARGUMENT);
    }
    if (config->structSize != sizeof(LnConfig) || config->configVersion != LN_CONFIG_VERSION) {
        return fail("ln_create: unsupported LnConfig layout/version", LN_ERROR_INVALID_ARGUMENT);
    }
    return guarded([&] {
        if (config->typeCount == 0) {
            throw std::invalid_argument("ln_create: typeCount must be >= 1");
        }
        if (!config->sigma || !config->epsilon || !config->mass) {
            throw std::invalid_argument("ln_create: sigma/epsilon/mass arrays must not be null");
        }
        libnatura::LatticeExperimentConfig cfg;
        cfg.particleCount = config->particleCount;
        cfg.boxLength = config->boxLength;
        cfg.dt = config->dt;
        cfg.cutoff = config->cutoff;
        cfg.temperature = config->temperature;
        cfg.seed = config->seed;
        cfg.species.reserve(config->typeCount);
        for (uint32_t t = 0; t < config->typeCount; ++t) {
            cfg.species.push_back(libnatura::SpeciesParameters{config->sigma[t], config->epsilon[t],
                                                               config->mass[t]});
        }
        if (config->particleTypes) {
            cfg.particleTypes.assign(config->particleTypes,
                                     config->particleTypes + config->particleCount);
        }
        std::unique_ptr<Simulation> sim = libnatura::createLatticeSimulation(cfg);
        LnSimulation *handle = new LnSimulation{std::move(*sim)};
        *outSimulation = handle;
    });
}

void ln_destroy(LnSimulation *simulation) { delete simulation; }

LnStatus ln_step(LnSimulation *simulation, uint32_t stepCount) {
    if (!simulation) {
        return fail("ln_step: null simulation", LN_ERROR_INVALID_ARGUMENT);
    }
    return guarded([&] { simulation->simulation.step(stepCount); });
}

LnStatus ln_reset(LnSimulation *simulation) {
    if (!simulation) {
        return fail("ln_reset: null simulation", LN_ERROR_INVALID_ARGUMENT);
    }
    return guarded([&] { simulation->simulation.reset(); });
}

uint32_t ln_particle_count(const LnSimulation *simulation) {
    return simulation ? static_cast<uint32_t>(simulation->simulation.particles().size()) : 0;
}

LnStatus ln_copy_positions(const LnSimulation *simulation, double *out, uint32_t capacity) {
    return guarded([&] {
        copyVec3s(simulation, out, capacity, "ln_copy_positions",
                  [](const libnatura::Particle &p) { return p.position; });
    });
}

LnStatus ln_copy_velocities(const LnSimulation *simulation, double *out, uint32_t capacity) {
    return guarded([&] {
        copyVec3s(simulation, out, capacity, "ln_copy_velocities",
                  [](const libnatura::Particle &p) { return p.velocity; });
    });
}

LnStatus ln_copy_forces(const LnSimulation *simulation, double *out, uint32_t capacity) {
    return guarded([&] {
        copyVec3s(simulation, out, capacity, "ln_copy_forces",
                  [](const libnatura::Particle &p) { return p.force; });
    });
}

LnStatus ln_copy_masses(const LnSimulation *simulation, double *out, uint32_t capacity) {
    return guarded([&] {
        if (!simulation || !out) {
            throw std::invalid_argument("ln_copy_masses: null argument");
        }
        const auto &particles = simulation->simulation.particles();
        if (capacity < particles.size()) {
            throw std::invalid_argument("ln_copy_masses: capacity too small");
        }
        for (std::size_t i = 0; i < particles.size(); ++i) {
            out[i] = particles[i].mass;
        }
    });
}

LnStatus ln_copy_particle_types(const LnSimulation *simulation, uint32_t *out, uint32_t capacity) {
    return guarded([&] {
        if (!simulation || !out) {
            throw std::invalid_argument("ln_copy_particle_types: null argument");
        }
        const auto &particles = simulation->simulation.particles();
        if (capacity < particles.size()) {
            throw std::invalid_argument("ln_copy_particle_types: capacity too small");
        }
        for (std::size_t i = 0; i < particles.size(); ++i) {
            out[i] = static_cast<uint32_t>(particles[i].typeIndex);
        }
    });
}

LnStatus ln_get_diagnostics(const LnSimulation *simulation, LnDiagnostics *outDiagnostics) {
    if (!simulation || !outDiagnostics) {
        return fail("ln_get_diagnostics: null argument", LN_ERROR_INVALID_ARGUMENT);
    }
    if (outDiagnostics->structSize != sizeof(LnDiagnostics)) {
        return fail("ln_get_diagnostics: unsupported LnDiagnostics layout",
                    LN_ERROR_INVALID_ARGUMENT);
    }
    return guarded([&] {
        const Simulation &sim = simulation->simulation;
        const libnatura::Diagnostics d = sim.diagnostics();
        outDiagnostics->state = sim.failed() ? 1u : 0u;
        outDiagnostics->time = d.time;
        outDiagnostics->stepCount = d.stepCount;
        outDiagnostics->dt = sim.timestep();
        outDiagnostics->boxLength = sim.boxLength();
        outDiagnostics->kineticEnergy = d.kineticEnergy;
        outDiagnostics->potentialEnergy = d.potentialEnergy;
        outDiagnostics->totalEnergy = d.totalEnergy;
        outDiagnostics->momentumX = d.momentum.x;
        outDiagnostics->momentumY = d.momentum.y;
        outDiagnostics->momentumZ = d.momentum.z;
        outDiagnostics->temperature = d.temperature;
        outDiagnostics->maxForceMagnitude = d.maxForceMagnitude;
    });
}

} // extern "C"
