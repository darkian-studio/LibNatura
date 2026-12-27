#pragma once

// Minimal dependency-free test harness: suites must run on a bare Linux
// host without Flutter, Android, or network access.

#include <cmath>
#include <functional>
#include <iostream>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace testfw {

struct Failure : std::runtime_error {
    using std::runtime_error::runtime_error;
};

inline std::vector<std::pair<std::string, std::function<void()>>> &registry() {
    static std::vector<std::pair<std::string, std::function<void()>>> cases;
    return cases;
}

struct Registrar {
    Registrar(std::string name, std::function<void()> fn) {
        registry().emplace_back(std::move(name), std::move(fn));
    }
};

[[noreturn]] inline void fail(const char *file, int line, const std::string &message) {
    throw Failure(std::string(file) + ":" + std::to_string(line) + ": " + message);
}

inline int runAll() {
    int failures = 0;
    for (const auto &[name, fn] : registry()) {
        try {
            fn();
            std::cout << "PASS " << name << "\n";
        } catch (const std::exception &e) {
            std::cout << "FAIL " << name << ": " << e.what() << "\n";
            ++failures;
        } catch (...) {
            std::cout << "FAIL " << name << ": unknown exception\n";
            ++failures;
        }
    }
    std::cout << registry().size() << " tests, " << failures << " failures\n";
    return failures == 0 ? 0 : 1;
}

} // namespace testfw

#define LN_TEST(name)                                                                              \
    static void name();                                                                            \
    static testfw::Registrar registrar_##name(#name, name);                                        \
    static void name()

#define EXPECT_TRUE(cond)                                                                          \
    do {                                                                                           \
        if (!(cond))                                                                               \
            testfw::fail(__FILE__, __LINE__, "expected: " #cond);                                  \
    } while (0)

#define EXPECT_NEAR(actual, expected, tol)                                                         \
    do {                                                                                           \
        const double a_ = (actual), e_ = (expected), t_ = (tol);                                   \
        if (!(std::fabs(a_ - e_) <= t_)) {                                                         \
            testfw::fail(__FILE__, __LINE__,                                                       \
                         "expected |" + std::to_string(a_) + " - " + std::to_string(e_) +          \
                             "| <= " + std::to_string(t_));                                        \
        }                                                                                          \
    } while (0)

#define EXPECT_REL_NEAR(actual, expected, relTol)                                                  \
    do {                                                                                           \
        const double a_ = (actual), e_ = (expected), t_ = (relTol);                                \
        const double scale_ = std::max(std::fabs(e_), 1e-300);                                     \
        if (!(std::fabs(a_ - e_) <= t_ * scale_)) {                                                \
            testfw::fail(__FILE__, __LINE__,                                                       \
                         "relative mismatch: " + std::to_string(a_) + " vs " +                     \
                             std::to_string(e_));                                                  \
        }                                                                                          \
    } while (0)

#define EXPECT_THROWS(statement, ExceptionType)                                                    \
    do {                                                                                           \
        bool threw_ = false;                                                                       \
        try {                                                                                      \
            statement;                                                                             \
        } catch (const ExceptionType &) {                                                          \
            threw_ = true;                                                                         \
        }                                                                                          \
        if (!threw_) {                                                                             \
            testfw::fail(__FILE__, __LINE__, "expected " #ExceptionType " from: " #statement);     \
        }                                                                                          \
    } while (0)
