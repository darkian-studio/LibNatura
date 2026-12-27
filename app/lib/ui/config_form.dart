import 'package:material_ui/material_ui.dart';

import '../model/experiment_config.dart';

/// Experiment configuration form.
///
/// Every field is parsed and range-checked here, the assembled
/// [ExperimentConfig] is validated as a whole, and only then is [onSubmit]
/// called. [onSubmit] returns an error string to display (engine errors
/// surface here rather than failing silently), or null on success.
class ConfigForm extends StatefulWidget {
  const ConfigForm({
    super.key,
    required this.initial,
    required this.onSubmit,
    this.onCancel,
    this.enabled = true,
    this.disabledReason,
    this.submitLabel = 'Create experiment',
  });

  final ExperimentConfig initial;

  /// Returns null on success, or a message to show the user.
  final Future<String?> Function(ExperimentConfig) onSubmit;
  final VoidCallback? onCancel;
  final bool enabled;
  final String? disabledReason;
  final String submitLabel;

  @override
  State<ConfigForm> createState() => _ConfigFormState();
}

class _ConfigFormState extends State<ConfigForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _count;
  late final TextEditingController _box;
  late final TextEditingController _dt;
  late final TextEditingController _cutoff;
  late final TextEditingController _temperature;
  late final TextEditingController _seed;
  late final TextEditingController _sigma;
  late final TextEditingController _epsilon;
  late final TextEditingController _mass;
  String? _submitError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _count = TextEditingController(text: '${c.particleCount}');
    _box = TextEditingController(text: '${c.boxLength}');
    _dt = TextEditingController(text: '${c.dt}');
    _cutoff = TextEditingController(text: '${c.cutoff}');
    _temperature = TextEditingController(text: '${c.temperature}');
    _seed = TextEditingController(text: '${c.seed}');
    _sigma = TextEditingController(text: '${c.primarySpecies.sigma}');
    _epsilon = TextEditingController(text: '${c.primarySpecies.epsilon}');
    _mass = TextEditingController(text: '${c.primarySpecies.mass}');
  }

  @override
  void dispose() {
    for (final c in [
      _count,
      _box,
      _dt,
      _cutoff,
      _temperature,
      _seed,
      _sigma,
      _epsilon,
      _mass,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _intValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    if (int.tryParse(v.trim()) == null) return 'Must be an integer';
    return null;
  }

  String? _doubleValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    final parsed = double.tryParse(v.trim());
    if (parsed == null || !parsed.isFinite) return 'Must be a finite number';
    return null;
  }

  String? _derivedLatticeText() {
    final n = int.tryParse(_count.text.trim());
    final box = double.tryParse(_box.text.trim());
    if (n == null || box == null || n <= 0 || box <= 0) return null;
    var side = 1;
    while (side * side * side < n) {
      side++;
    }
    return 'Initial lattice: $side × $side × $side grid (first $n sites), '
        'spacing ${(box / side).toStringAsFixed(4)} reduced length units.';
  }

  Future<void> _submit() async {
    setState(() => _submitError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final config = ExperimentConfig(
      particleCount: int.parse(_count.text.trim()),
      boxLength: double.parse(_box.text.trim()),
      dt: double.parse(_dt.text.trim()),
      cutoff: double.parse(_cutoff.text.trim()),
      temperature: double.parse(_temperature.text.trim()),
      seed: int.parse(_seed.text.trim()),
      species: [
        SpeciesConfig(
          sigma: double.parse(_sigma.text.trim()),
          epsilon: double.parse(_epsilon.text.trim()),
          mass: double.parse(_mass.text.trim()),
        ),
      ],
    );
    final errors = config.validate();
    if (errors.isNotEmpty) {
      setState(() => _submitError = errors.join('\n'));
      return;
    }
    setState(() => _submitting = true);
    final error = await widget.onSubmit(config);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submitError = error;
    });
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    Key? fieldKey,
    String? helper,
    String? Function(String?)? extraValidator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: fieldKey,
        controller: controller,
        enabled: widget.enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        validator: (v) => (_doubleValidator(v) ?? extraValidator?.call(v)),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // This form edits a single species; multi-species experiments are
    // created through the engine API (documented in docs/MODEL.md).
    final derived = _derivedLatticeText();
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Experiment configuration',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Reduced Lennard-Jones units. The engine re-validates '
            'everything; invalid values are refused, never clamped silently.',
          ),
          const SizedBox(height: 16),
          _field(
            'Particle count',
            _count,
            fieldKey: const Key('particleCountField'),
            helper: 'Client range $kMinParticleCount–$kMaxParticleCount',
            extraValidator: _intValidator,
          ),
          _field(
            'Box length L (periodic cube)',
            _box,
            fieldKey: const Key('boxLengthField'),
          ),
          _field(
            'Timestep dt (fixed)',
            _dt,
            fieldKey: const Key('dtField'),
            helper: 'Reduced time units; 0.005 is a typical stable value',
          ),
          _field(
            'Cutoff rc',
            _cutoff,
            fieldKey: const Key('cutoffField'),
            helper: 'Must satisfy L > 2·rc (shifted-force cutoff)',
          ),
          _field(
            'Initial temperature',
            _temperature,
            fieldKey: const Key('temperatureField'),
            helper: 'Initial velocities only — no thermostat during the run',
          ),
          _field(
            'Seed',
            _seed,
            fieldKey: const Key('seedField'),
            helper: 'Deterministic: same seed + config = same experiment',
            extraValidator: _intValidator,
          ),
          const Divider(),
          const Text(
            'Species (single type in this client)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _field('Sigma σ', _sigma, fieldKey: const Key('sigmaField')),
          _field(
            'Epsilon ε (0 = non-interacting)',
            _epsilon,
            fieldKey: const Key('epsilonField'),
          ),
          _field('Mass m', _mass, fieldKey: const Key('massField')),
          if (derived != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                derived,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (widget.disabledReason != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                widget.disabledReason!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          if (_submitError != null)
            Container(
              key: const Key('configError'),
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Text(
                _submitError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('createExperimentButton'),
                  onPressed: (widget.enabled && !_submitting) ? _submit : null,
                  child: Text(_submitting ? 'Creating…' : widget.submitLabel),
                ),
              ),
              if (widget.onCancel != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _submitting ? null : widget.onCancel,
                  child: const Text('Cancel'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Lattice spacing guard: spacing must be at least half the largest σ, '
            'otherwise particles start inside each other\'s repulsive cores. '
            'The engine enforces the same rule.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Tip: with σ = ε = 1, L = 7.5 and 125 particles the spacing is '
            '1.5σ — the documented example experiment.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
