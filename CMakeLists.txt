cmake_minimum_required(VERSION 3.22)
project(LibNatura VERSION 1.0.0 LANGUAGES CXX)

# Logical modules as separable targets:
#   libnatura_core  - platform-independent C++20 simulation engine
#   libnatura       - shared library exposing the stable C ABI (libnatura_c)
# Android (via the Flutter/AGP CMake integration) builds only `libnatura`;
# tests and the benchmark are host-only.

option(LIBNATURA_BUILD_TESTS "Build the native test suite" ON)
option(LIBNATURA_BUILD_BENCHMARK "Build the performance benchmark" ON)

if(CMAKE_SYSTEM_NAME STREQUAL "Android")
  set(LIBNATURA_BUILD_TESTS OFF)
  set(LIBNATURA_BUILD_BENCHMARK OFF)
endif()

add_library(libnatura_core STATIC
  src/lennard_jones.cpp
  src/simulation.cpp)
add_library(libnatura::core ALIAS libnatura_core)
target_include_directories(libnatura_core PUBLIC
  $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
  $<INSTALL_INTERFACE:include>)
target_compile_features(libnatura_core PUBLIC cxx_std_20)
set_target_properties(libnatura_core PROPERTIES POSITION_INDEPENDENT_CODE ON)
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(libnatura_core PRIVATE -Wall -Wextra -Wpedantic)
endif()

add_library(libnatura SHARED src/libnatura_c.cpp)
add_library(libnatura::cabi ALIAS libnatura)
target_link_libraries(libnatura PUBLIC libnatura_core)
target_include_directories(libnatura PUBLIC
  $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
  $<INSTALL_INTERFACE:include>)
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(libnatura PRIVATE -Wall -Wextra -Wpedantic)
endif()

include(GNUInstallDirs)
install(TARGETS libnatura_core libnatura
  ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
  LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
  RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(DIRECTORY include/libnatura DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})

if(LIBNATURA_BUILD_TESTS)
  enable_testing()
  add_executable(libnatura_tests
    tests/test_main.cpp
    tests/test_lennard_jones.cpp
    tests/test_simulation.cpp
    tests/test_capi.cpp)
  target_link_libraries(libnatura_tests PRIVATE libnatura)
  target_include_directories(libnatura_tests PRIVATE tests)
  target_compile_features(libnatura_tests PRIVATE cxx_std_20)
  if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
    target_compile_options(libnatura_tests PRIVATE -Wall -Wextra -Wpedantic)
  endif()
  add_test(NAME libnatura_tests COMMAND libnatura_tests)
endif()

if(LIBNATURA_BUILD_BENCHMARK)
  add_executable(libnatura_benchmark benchmarks/benchmark.cpp)
  target_link_libraries(libnatura_benchmark PRIVATE libnatura_core)
  target_compile_features(libnatura_benchmark PRIVATE cxx_std_20)
endif()
