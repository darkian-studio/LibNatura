# Building and testing LibNatura v1

## Prerequisites

- CMake ≥ 3.22, Ninja (or Make), a C++20 compiler (g++/clang++).
- Flutter stable (for the client) with the Android SDK + an NDK
  (this repo pins NDK `27.3.13750724` in `app/android/app/build.gradle.kts`;
  adjust if your machine has a different installed NDK).
- JDK 17 for the Android Gradle build.

## Native engine (Linux/host) — no Flutter or Android needed

```bash
cmake -S . -B build/native -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel
ctest --test-dir build/native --output-on-failure
./build/native/libnatura_benchmark 1000 200
```

This builds `libnatura_core` (static C++ engine), `libnatura`
(shared library with the C ABI), the test suite and the benchmark.
The native tests cover interaction analytics, force/energy consistency,
Newton's third law, integrator convergence, energy/momentum conservation,
reproducibility, periodic boundaries, invalid-input handling, the failed
state, and the C ABI lifecycle.

## Flutter client

```bash
cd app
flutter pub get
flutter analyze
flutter test
```

`flutter test` runs model/validation, controller and widget tests against
an engine test double (test-only; production always uses the real native
engine through FFI).

To exercise the real Dart↔C++ path on the host, point the loader at the
host-built shared library:

```bash
LD_LIBRARY_PATH=$PWD/build/native dart --packages=app/.dart_tool/package_config.json <script>
```

## Android release APK

```bash
cd app
flutter build apk --release
# -> app/build/app/outputs/flutter-apk/app-release.apk
```

The APK contains `liblibnatura.so` for `arm64-v8a`, `armeabi-v7a` and
`x86_64`, built by the NDK/CMake integration from the repo-root
`CMakeLists.txt`. **The release variant is signed with the default debug
signing configuration** (`signingConfigs.getByName("debug")` in
`app/android/app/build.gradle.kts`): no keystore, password or secret is
created, required or committed. These are development artifacts, not
Play-ready signed releases.

## CI

`.github/workflows/v1.yml` runs, in order: native configure/build/`ctest`,
`flutter pub get`, `flutter analyze`, `flutter test`, and
`flutter build apk --release`, then uploads the APK and logs.
