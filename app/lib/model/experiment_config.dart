import 'dart:math' as math;

/// One particle species. The engine conceptually supports several species
/// combined with Lorentz-Berthelot rules; the v1 Flutter client edits a
/// single species (see docs/MODEL.md). The C ABI carries arrays regardless.
class SpeciesConfig {
  const SpeciesConfig({
    required this.sigma,
    required this.epsilon,
    required this.mass,
  });

  /// Lennard-Jones length scale (reduced units), must be > 0.
  final double sigma;

  /// Lennard-Jones well depth (reduced units), must be >= 0.
  /// Zero means non-interacting particles.
  final double epsilon;

  /// Particle mass (reduced units), must be > 0.
  final double mass;

  Map<String, Object?> toJson() => <String, Object?>{
    'sigma': sigma,
    'epsilon': epsilon,
    'mass': mass,
  };

  SpeciesConfig copyWith({double? sigma, double? epsilon, double? mass}) =>
      SpeciesConfig(
        sigma: sigma ?? this.sigma,
        epsilon: epsilon ?? this.epsilon,
        mass: mass ?? this.mass,
      );

  @override
  bool operator ==(Object other) =>
      other is SpeciesConfig &&
      other.sigma == sigma &&
      other.epsilon == epsilon &&
      other.mass == mass;

  @override
  int get hashCode => Object.hash(sigma, epsilon, mass);
}

/// UI-side limits. The engine is authoritative and re-validates everything;
/// these bounds keep the client responsive (state is copied out of the
/// engine on every tick) and keep seeds exactly representable.
const int kMinParticleCount = 1;
const int kMaxParticleCount = 4096;
const int kMaxSeed = 2147483647;

/// A complete, reproducible experiment configuration.
///
/// Units are Lennard-Jones reduced units (sigma/epsilon of the species set
/// the length/energy scales; kB = 1). Serialization uses a documented,
/// versioned JSON format (`formatVersion: 1`); see docs/ARCHITECTURE.md.
class ExperimentConfig {
  const ExperimentConfig({
    required this.particleCount,
    required this.boxLength,
    required this.dt,
    required this.cutoff,
    required this.temperature,
    required this.seed,
    required this.species,
    this.particleTypes,
  });

  /// The documented example experiment (docs/EXAMPLE_EXPERIMENT.md).
  factory ExperimentConfig.example() => const ExperimentConfig(
    particleCount: 125,
    boxLength: 7.5,
    dt: 0.005,
    cutoff: 2.5,
    temperature: 0.5,
    seed: 42,
    species: [SpeciesConfig(sigma: 1.0, epsilon: 1.0, mass: 1.0)],
  );

  final int particleCount;
  final double boxLength;
  final double dt;
  final double cutoff;

  /// Target temperature for initial velocities only (no thermostat).
  final double temperature;
  final int seed;
  final List<SpeciesConfig> species;

  /// Optional per-particle species indices; null means all species 0.
  final List<int>? particleTypes;

  SpeciesConfig get primarySpecies => species.first;

  /// Cubic lattice side used by the engine's initial placement.
  int get latticeSide {
    var side = 1;
    while (side * side * side < particleCount) {
      side++;
    }
    return side;
  }

  double get latticeSpacing => boxLength / latticeSide;

  ExperimentConfig copyWith({
    int? particleCount,
    double? boxLength,
    double? dt,
    double? cutoff,
    double? temperature,
    int? seed,
    List<SpeciesConfig>? species,
    List<int>? particleTypes,
    bool clearParticleTypes = false,
  }) => ExperimentConfig(
    particleCount: particleCount ?? this.particleCount,
    boxLength: boxLength ?? this.boxLength,
    dt: dt ?? this.dt,
    cutoff: cutoff ?? this.cutoff,
    temperature: temperature ?? this.temperature,
    seed: seed ?? this.seed,
    species: species ?? this.species,
    particleTypes: clearParticleTypes
        ? null
        : (particleTypes ?? this.particleTypes),
  );

  /// Validation shared by the form and the JSON importer. Returns every
  /// problem found (empty when valid). Mirrors the engine's rules so users
  /// get errors in the client; the engine still re-checks authoritatively.
  List<String> validate() {
    final errors = <String>[];
    bool finite(double v) => v.isFinite;

    if (particleCount < kMinParticleCount ||
        particleCount > kMaxParticleCount) {
      errors.add(
        'Particle count must be between $kMinParticleCount and $kMaxParticleCount '
        '(client limit; the engine itself accepts more).',
      );
    }
    if (!finite(boxLength) || boxLength <= 0) {
      errors.add('Box length must be a positive finite number.');
    }
    if (!finite(dt) || dt <= 0) {
      errors.add('Timestep dt must be a positive finite number.');
    } else if (dt > 0.1) {
      errors.add(
        'Timestep dt above 0.1 reduced units is almost certainly unstable '
        'for this stiff potential; the client refuses it.',
      );
    }
    if (!finite(cutoff) || cutoff <= 0) {
      errors.add('Cutoff must be a positive finite number.');
    }
    if (finite(boxLength) && finite(cutoff) && cutoff > 0 && boxLength > 0) {
      if (!(boxLength > 2 * cutoff)) {
        errors.add(
          'Box length must exceed twice the cutoff (${(2 * cutoff).toStringAsFixed(4)}) '
          'so the minimum-image convention is unambiguous.',
        );
      }
    }
    if (!finite(temperature) || temperature < 0) {
      errors.add('Temperature must be finite and >= 0.');
    } else if (temperature > 10) {
      errors.add(
        'Temperature above 10 reduced units is outside the client range.',
      );
    }
    if (seed < 0 || seed > kMaxSeed) {
      errors.add('Seed must be an integer between 0 and $kMaxSeed.');
    }
    if (species.isEmpty) {
      errors.add('At least one species is required.');
    }
    var maxSigma = 0.0;
    for (final s in species) {
      if (!finite(s.sigma) || s.sigma <= 0) {
        errors.add('Sigma must be a positive finite number.');
      } else {
        maxSigma = math.max(maxSigma, s.sigma);
      }
      if (!finite(s.epsilon) || s.epsilon < 0) {
        errors.add('Epsilon must be finite and >= 0 (0 = non-interacting).');
      }
      if (!finite(s.mass) || s.mass <= 0) {
        errors.add('Mass must be a positive finite number.');
      }
    }
    if (particleTypes != null) {
      if (particleTypes!.length != particleCount) {
        errors.add('particleTypes must have one entry per particle.');
      } else if (particleTypes!.any((t) => t < 0 || t >= species.length)) {
        errors.add('particleTypes entries must be valid species indices.');
      }
    }
    if (errors.isEmpty && particleCount > 0 && finite(boxLength)) {
      if (latticeSpacing < 0.5 * maxSigma) {
        errors.add(
          'Lattice spacing (${latticeSpacing.toStringAsFixed(4)}) is less than half the '
          'largest sigma (${maxSigma.toStringAsFixed(4)}): particles would start inside '
          'each other\'s repulsive cores. Increase the box or reduce the particle count.',
        );
      }
    }
    return errors;
  }

  /// Versioned export format. [recorded] optionally embeds a results
  /// snapshot (engine version, step, diagnostics) taken at export time.
  Map<String, Object?> toExportJson({
    String? engineVersion,
    int? abiVersionMajor,
    Map<String, Object?>? recorded,
  }) => <String, Object?>{
    'format': 'libnatura.experiment',
    'formatVersion': 1,
    'engine': <String, Object?>{
      'name': 'LibNatura',
      'abiVersionMajor': abiVersionMajor,
      'engineVersion': engineVersion,
    },
    'model': <String, Object?>{
      'name': 'lennard-jones-shifted-force',
      'cutoffTreatment': 'shifted-force',
      'integrator': 'velocity-verlet (fixed timestep)',
      'boundaryConditions': 'cubic periodic, minimum image',
    },
    'parameters': <String, Object?>{
      'particleCount': particleCount,
      'boxLength': boxLength,
      'dt': dt,
      'cutoff': cutoff,
      'temperature': temperature,
      'seed': seed,
      'species': species.map((s) => s.toJson()).toList(),
      'particleTypes': ?particleTypes,
    },
    'recorded': ?recorded,
  };

  /// Parses [json] (as produced by [toExportJson]). Throws [FormatException]
  /// with a human-readable reason for anything malformed or unsupported —
  /// importing never guesses at missing values.
  factory ExperimentConfig.fromExportJson(Map<String, dynamic> json) {
    if (json['format'] != 'libnatura.experiment') {
      throw const FormatException(
        'Not a LibNatura experiment file (missing "libnatura.experiment" format tag).',
      );
    }
    final version = json['formatVersion'];
    if (version != 1) {
      throw FormatException(
        'Unsupported experiment formatVersion: $version (this client understands version 1).',
      );
    }
    final params = json['parameters'];
    if (params is! Map) {
      throw const FormatException('Missing "parameters" object.');
    }
    double reqDouble(String key) {
      final v = params[key];
      if (v is! num) {
        throw FormatException('Parameter "$key" must be a number.');
      }
      return v.toDouble();
    }

    int reqInt(String key) {
      final v = params[key];
      if (v is! int) {
        throw FormatException('Parameter "$key" must be an integer.');
      }
      return v;
    }

    final rawSpecies = params['species'];
    if (rawSpecies is! List || rawSpecies.isEmpty) {
      throw const FormatException('"species" must be a non-empty list.');
    }
    final species = <SpeciesConfig>[];
    for (final entry in rawSpecies) {
      if (entry is! Map) {
        throw const FormatException('Each species must be an object.');
      }
      double field(String key) {
        final v = entry[key];
        if (v is! num) {
          throw FormatException('Species field "$key" must be a number.');
        }
        return v.toDouble();
      }

      species.add(
        SpeciesConfig(
          sigma: field('sigma'),
          epsilon: field('epsilon'),
          mass: field('mass'),
        ),
      );
    }
    List<int>? types;
    final rawTypes = params['particleTypes'];
    if (rawTypes != null) {
      if (rawTypes is! List || rawTypes.any((t) => t is! int)) {
        throw const FormatException(
          '"particleTypes" must be a list of integers.',
        );
      }
      types = rawTypes.cast<int>().toList();
    }
    final config = ExperimentConfig(
      particleCount: reqInt('particleCount'),
      boxLength: reqDouble('boxLength'),
      dt: reqDouble('dt'),
      cutoff: reqDouble('cutoff'),
      temperature: reqDouble('temperature'),
      seed: reqInt('seed'),
      species: species,
      particleTypes: types,
    );
    final errors = config.validate();
    if (errors.isNotEmpty) {
      throw FormatException('Invalid configuration: ${errors.join(' ')}');
    }
    return config;
  }

  @override
  bool operator ==(Object other) =>
      other is ExperimentConfig &&
      other.particleCount == particleCount &&
      other.boxLength == boxLength &&
      other.dt == dt &&
      other.cutoff == cutoff &&
      other.temperature == temperature &&
      other.seed == seed &&
      _listEquals(other.species, species) &&
      _listEquals(other.particleTypes ?? const [], particleTypes ?? const []);

  @override
  int get hashCode => Object.hash(
    particleCount,
    boxLength,
    dt,
    cutoff,
    temperature,
    seed,
    Object.hashAll(species),
  );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
