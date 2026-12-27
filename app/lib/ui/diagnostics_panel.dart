import 'package:material_ui/material_ui.dart';

import '../state/experiment_controller.dart';

String fmt(double v) {
  if (!v.isFinite) return '—';
  if (v == 0) return '0';
  return v.toStringAsPrecision(6);
}

/// Diagnostics and selected-particle inspector.
///
/// All values come straight from the engine snapshot/diagnostics; this
/// panel never calls back into the simulation except through selection.
class DiagnosticsPanel extends StatelessWidget {
  const DiagnosticsPanel({super.key, required this.controller});

  final ExperimentController controller;

  Widget _row(String label, String value, {Key? key}) {
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: Colors.black54))),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> rows) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = controller.diagnostics;
    final selected = controller.selectedParticle;
    final cfg = controller.config;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section('Simulation', [
          _row('State', _stateLabel(controller.state)),
          _row(
            'Simulation time t (reduced units)',
            d == null ? '—' : fmt(d.time),
            key: const Key('simTimeValue'),
          ),
          _row(
            'Step count',
            d == null ? '—' : '${d.stepCount}',
            key: const Key('stepCountValue'),
          ),
          _row('Fixed timestep dt', d == null ? '—' : fmt(d.dt)),
          _row('Engine version', controller.engineVersion),
          if (controller.abiVersionMajor != null)
            _row('Engine ABI major', '${controller.abiVersionMajor}'),
        ]),
        if (d != null)
          _section('Energy & momentum (NVE: nothing drives these)', [
            _row('Kinetic energy', fmt(d.kineticEnergy)),
            _row('Potential energy', fmt(d.potentialEnergy)),
            _row('Total energy', fmt(d.totalEnergy)),
            _row('Momentum |p|', fmt(d.momentumMagnitude)),
            _row(
              'Momentum (px, py, pz)',
              '${fmt(d.momentumX)}, ${fmt(d.momentumY)}, ${fmt(d.momentumZ)}',
            ),
            _row('Temperature from KE (kB = 1)', fmt(d.temperature)),
            _row('Largest force magnitude', fmt(d.maxForceMagnitude)),
          ]),
        _section('Selected particle', [
          if (selected == null)
            const Text(
              'Tap a particle in the view to inspect its mass, position, velocity and force.',
            ),
          if (selected != null) ...[
            _row(
              'ID / species',
              '#${selected.id} / type ${selected.typeIndex}',
            ),
            _row('Mass', fmt(selected.mass)),
            _row(
              'Position (x, y, z)',
              '${fmt(selected.x)}, ${fmt(selected.y)}, ${fmt(selected.z)}',
            ),
            _row(
              'Velocity (vx, vy, vz)',
              '${fmt(selected.vx)}, ${fmt(selected.vy)}, ${fmt(selected.vz)}',
            ),
            _row('Speed', fmt(selected.speed)),
            _row(
              'Force (fx, fy, fz)',
              '${fmt(selected.fx)}, ${fmt(selected.fy)}, ${fmt(selected.fz)}',
            ),
            _row('|Force|', fmt(selected.forceMagnitude)),
          ],
        ]),
        if (cfg != null)
          _section('Configuration (reproducibility record)', [
            _row('Particles', '${cfg.particleCount}'),
            _row('Box length', fmt(cfg.boxLength)),
            _row('Cutoff', fmt(cfg.cutoff)),
            _row('Initial temperature', fmt(cfg.temperature)),
            _row('Seed', '${cfg.seed}'),
            _row(
              'σ / ε / m',
              '${fmt(cfg.primarySpecies.sigma)} / ${fmt(cfg.primarySpecies.epsilon)} / ${fmt(cfg.primarySpecies.mass)}',
            ),
          ]),
        const ExpansionTile(
          title: Text('What this model is — and is not'),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'This is an effective Lennard-Jones model in reduced units, '
                'integrated with fixed-step Velocity Verlet in a periodic box (NVE: '
                'no thermostat, no driving). The shifted-force cutoff makes energy and '
                'force continuous at rc.\n\n'
                'It does represent: classical point particles interacting through a '
                'pair potential with a repulsive core and a shallow attraction — a '
                'standard, deliberately limited testbed for integrator and interaction '
                'correctness.\n\n'
                'It does not represent: any specific atom or molecule, chemistry or '
                'bonds, quantum effects, electrons, a thermometer reading (the '
                '"temperature" shown is defined from kinetic energy with kB = 1), '
                'weather, or reality in general. A closed system relaxing toward '
                'equilibrium here is not evidence about far-from-equilibrium phenomena.\n\n'
                'Observation is passive: drawing, selecting and reading diagnostics '
                'never change the simulation state. Simulation time advances only in '
                'fixed dt steps chosen by the engine; how often the screen repaints '
                'has no effect on it.',
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _stateLabel(ExperimentState s) => switch (s) {
    ExperimentState.noExperiment => 'No experiment',
    ExperimentState.ready => 'Ready',
    ExperimentState.running => 'Running',
    ExperimentState.paused => 'Paused',
    ExperimentState.failed => 'Failed (numerical) — reset required',
    ExperimentState.engineUnavailable => 'Engine unavailable',
  };
}
