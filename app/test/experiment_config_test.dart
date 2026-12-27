import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:libnatura/model/experiment_config.dart';

void main() {
  group('ExperimentConfig validation', () {
    test('documented example is valid with expected lattice geometry', () {
      final c = ExperimentConfig.example();
      expect(c.validate(), isEmpty);
      expect(c.latticeSide, 5);
      expect(c.latticeSpacing, closeTo(1.5, 1e-12));
    });

    test('rejects box not exceeding twice the cutoff', () {
      final c = ExperimentConfig.example().copyWith(boxLength: 5.0);
      expect(c.validate().join(' '), contains('exceed twice the cutoff'));
    });

    test('rejects non-positive dt, negative temperature, bad species', () {
      expect(
        ExperimentConfig.example().copyWith(dt: 0).validate().join(' '),
        contains('Timestep dt'),
      );
      expect(
        ExperimentConfig.example()
            .copyWith(temperature: -1)
            .validate()
            .join(' '),
        contains('Temperature'),
      );
      final badSigma = ExperimentConfig.example().copyWith(
        species: const [SpeciesConfig(sigma: 0, epsilon: 1, mass: 1)],
      );
      expect(badSigma.validate().join(' '), contains('Sigma'));
      final badEpsilon = ExperimentConfig.example().copyWith(
        species: const [SpeciesConfig(sigma: 1, epsilon: -0.5, mass: 1)],
      );
      expect(badEpsilon.validate().join(' '), contains('Epsilon'));
    });

    test('rejects particle counts outside the client range', () {
      expect(
        ExperimentConfig.example().copyWith(particleCount: 0).validate(),
        isNotEmpty,
      );
      expect(
        ExperimentConfig.example()
            .copyWith(particleCount: kMaxParticleCount + 1)
            .validate()
            .join(' '),
        contains('Particle count'),
      );
    });

    test('rejects lattices that would overlap repulsive cores', () {
      // 4096 particles in a barely-legal box: spacing << sigma/2.
      final c = ExperimentConfig.example().copyWith(
        particleCount: 4096,
        boxLength: 6.0,
        cutoff: 2.5,
      );
      expect(c.validate().join(' '), contains('repulsive cores'));
    });

    test('zero epsilon (non-interacting) is valid', () {
      final c = ExperimentConfig.example().copyWith(
        species: const [SpeciesConfig(sigma: 1, epsilon: 0, mass: 1)],
      );
      expect(c.validate(), isEmpty);
    });
  });

  group('versioned JSON export/import', () {
    test('round-trips the example exactly', () {
      final original = ExperimentConfig.example();
      final json = original.toExportJson(
        engineVersion: '1.0.0',
        abiVersionMajor: 1,
        recorded: const {'stepCount': 0},
      );
      final text = jsonEncode(json);
      final parsed = ExperimentConfig.fromExportJson(
        jsonDecode(text) as Map<String, dynamic>,
      );
      expect(parsed, original);
    });

    test('export carries reproducibility metadata', () {
      final json = ExperimentConfig.example().toExportJson(
        engineVersion: '1.0.0',
        abiVersionMajor: 1,
      );
      expect(json['format'], 'libnatura.experiment');
      expect(json['formatVersion'], 1);
      expect((json['engine'] as Map)['engineVersion'], '1.0.0');
      expect((json['model'] as Map)['name'], 'lennard-jones-shifted-force');
      final params = json['parameters'] as Map;
      expect(params['particleCount'], 125);
      expect(params['seed'], 42);
      expect(params['dt'], 0.005);
    });

    test('import rejects wrong format, version, and missing fields', () {
      expect(
        () => ExperimentConfig.fromExportJson({'format': 'other'}),
        throwsA(isA<FormatException>()),
      );
      final badVersion = ExperimentConfig.example().toExportJson();
      badVersion['formatVersion'] = 99;
      expect(
        () => ExperimentConfig.fromExportJson(badVersion),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('formatVersion'),
          ),
        ),
      );
      final missing = ExperimentConfig.example().toExportJson();
      (missing['parameters'] as Map).remove('dt');
      expect(
        () => ExperimentConfig.fromExportJson(missing),
        throwsA(isA<FormatException>()),
      );
    });

    test('shipped example file parses to the documented example', () {
      // package root is app/ under `flutter test`; the repo example lives
      // one level up. Try both so the test also works from the repo root.
      File? file;
      for (final path in [
        'examples/example-experiment.json',
        '../examples/example-experiment.json',
      ]) {
        final candidate = File(path);
        if (candidate.existsSync()) {
          file = candidate;
          break;
        }
      }
      expect(file, isNotNull,
          reason: 'examples/example-experiment.json must ship with the repo');
      final parsed = ExperimentConfig.fromExportJson(
          jsonDecode(file!.readAsStringSync()) as Map<String, dynamic>);
      expect(parsed, ExperimentConfig.example());
    });

    test('import rejects physically invalid values', () {
      final json = ExperimentConfig.example().toExportJson();
      (json['parameters'] as Map)['boxLength'] = 4.0; // <= 2*cutoff
      expect(
        () => ExperimentConfig.fromExportJson(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('cutoff'),
          ),
        ),
      );
    });
  });
}
