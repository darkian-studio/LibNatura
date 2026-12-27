#pragma once

namespace libnatura {

/// Semantic version of the engine (independent of the C ABI version).
inline constexpr const char *kEngineVersion = "1.0.0";

/// Packaged C ABI version: major in the high 16 bits, minor in the low 16.
inline constexpr unsigned int kAbiVersion = (1u << 16) | 0u;
inline constexpr unsigned int kAbiVersionMajor = 1;
inline constexpr unsigned int kAbiVersionMinor = 0;

} // namespace libnatura
