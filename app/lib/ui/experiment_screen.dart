import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../model/experiment_config.dart';
import '../state/experiment_controller.dart';
import 'config_form.dart';
import 'diagnostics_panel.dart';
import 'particle_canvas.dart';

/// Main experiment screen: configuration, driving controls, passive
/// visualization, diagnostics and JSON import/export.
///
/// The screen asks the controller to step the engine; rendering reads the
/// published snapshot. Nothing here integrates anything.
class ExperimentScreen extends StatefulWidget {
  const ExperimentScreen({super.key, required this.controller});

  final ExperimentController controller;

  @override
  State<ExperimentScreen> createState() => _ExperimentScreenState();
}

class _ExperimentScreenState extends State<ExperimentScreen> {
  bool _configuring = false;
  bool _showVelocities = true;

  ExperimentController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _c.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Future<String?> _create(ExperimentConfig config) async {
    final error = _c.createExperiment(config);
    if (error == null && mounted) {
      setState(() => _configuring = false);
    }
    return error;
  }

  Future<void> _showExportDialog() async {
    final config = _c.config;
    if (config == null) return;
    final json = config.toExportJson(
      engineVersion: _c.engineVersion,
      abiVersionMajor: _c.abiVersionMajor,
      recorded: _c.recordedSnapshot(),
    );
    final text = const JsonEncoder.withIndent('  ').convert(json);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Experiment JSON'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(child: SelectableText(text)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Experiment JSON copied')),
                );
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('Copy JSON'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog() async {
    final textController = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Import experiment JSON'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('importJsonField'),
                  controller: textController,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Paste an exported LibNatura experiment JSON…',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('importJsonButton'),
              onPressed: () {
                try {
                  final decoded = jsonDecode(textController.text);
                  if (decoded is! Map<String, dynamic>) {
                    throw const FormatException(
                      'Expected a JSON object at the top level.',
                    );
                  }
                  final config = ExperimentConfig.fromExportJson(decoded);
                  final unsupported = _unsupportedForClient(config);
                  if (unsupported != null) {
                    setDialogState(() => error = unsupported);
                    return;
                  }
                  final createError = _c.createExperiment(config);
                  if (createError != null) {
                    setDialogState(() => error = createError);
                    return;
                  }
                  if (mounted) setState(() => _configuring = false);
                  Navigator.of(dialogContext).pop();
                } on FormatException catch (e) {
                  setDialogState(() => error = e.message);
                } catch (e) {
                  setDialogState(() => error = 'Could not parse JSON: $e');
                }
              },
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
    textController.dispose();
  }

  /// The v1 client edits one species; the engine ABI supports more.
  /// Refuse loudly rather than silently dropping species.
  String? _unsupportedForClient(ExperimentConfig config) {
    if (config.species.length != 1) {
      return 'This client configures a single species, but the file has '
          '${config.species.length}. Multi-species experiments are supported '
          'by the engine ABI but not yet by this form.';
    }
    final types = config.particleTypes;
    if (types != null && types.any((t) => t != 0)) {
      return 'This client configures a single species, but the file assigns '
          'particles to other species. Refusing to reinterpret it.';
    }
    return null;
  }

  Widget _banner(String message, Color background, Color foreground) {
    return Container(
      key: const Key('statusBanner'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      color: background,
      child: Text(message, style: TextStyle(color: foreground)),
    );
  }

  Widget _controls() {
    final has = _c.hasExperiment;
    final failed = _c.state == ExperimentState.failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('runPauseButton'),
              onPressed: has ? (_c.isRunning ? _c.pause : _c.run) : null,
              icon: Icon(_c.isRunning ? Icons.pause : Icons.play_arrow),
              label: Text(_c.isRunning ? 'Pause' : 'Run'),
            ),
            OutlinedButton.icon(
              key: const Key('stepButton'),
              onPressed: has && !failed ? _c.stepNow : null,
              icon: const Icon(Icons.skip_next),
              label: Text('Step ×${_c.stepsPerTick}'),
            ),
            OutlinedButton.icon(
              key: const Key('resetButton'),
              onPressed: has ? _c.reset : null,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset'),
            ),
            OutlinedButton.icon(
              key: const Key('newExperimentButton'),
              onPressed: has ? () => setState(() => _configuring = true) : null,
              icon: const Icon(Icons.add),
              label: const Text('New experiment'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('Timesteps per tick'),
            Expanded(
              child: Slider(
                key: const Key('stepsPerTickSlider'),
                min: ExperimentController.minStepsPerTick.toDouble(),
                max: ExperimentController.maxStepsPerTick.toDouble(),
                divisions:
                    ExperimentController.maxStepsPerTick -
                    ExperimentController.minStepsPerTick,
                value: _c.stepsPerTick.toDouble(),
                label: '${_c.stepsPerTick}',
                onChanged: (v) => _c.setStepsPerTick(v.round()),
              ),
            ),
            Text('${_c.stepsPerTick}'),
          ],
        ),
        CheckboxListTile(
          key: const Key('showVelocitiesToggle'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text(
            'Show velocity arrows (scaled to fastest particle)',
          ),
          value: _showVelocities,
          onChanged: (v) => setState(() => _showVelocities = v ?? true),
        ),
        if (failed)
          const Text(
            'The engine stopped on a numerical failure (e.g. particles driven '
            'to a singular separation). Nothing was silently averaged away. '
            'Use Reset to restore the initial state, or New experiment for a '
            'new configuration.',
            style: TextStyle(color: Colors.red),
          ),
      ],
    );
  }

  Widget _experimentColumn({required bool wide}) {
    final d = _c.diagnostics;
    final canvas = ParticleCanvas(
      particles: _c.particles,
      boxLength: _c.config?.boxLength ?? d?.boxLength ?? 1,
      selectedParticleId: _c.selectedParticleId,
      showVelocities: _showVelocities,
      onSelect: _c.selectParticle,
    );
    final statusLine = Text(
      d == null
          ? 'No diagnostics yet.'
          : 't = ${d.time.toStringAsPrecision(6)} · step ${d.stepCount} · '
                'dt ${d.dt} (simulation time, reduced units)',
      key: const Key('statusLine'),
    );
    if (wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          statusLine,
          const SizedBox(height: 4),
          const Text(
            'Marker colour = speed (blue slow → orange fast); size/opacity = depth (z). '
            'Tap a particle to inspect it.',
          ),
          const SizedBox(height: 8),
          Expanded(child: canvas),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        statusLine,
        const SizedBox(height: 8),
        SizedBox(height: 340, child: canvas),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final engineUnavailable =
        _c.state == ExperimentState.engineUnavailable || !_c.engineAvailable;
    final showForm = !_c.hasExperiment || _configuring;

    final Widget body;
    if (showForm) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (engineUnavailable)
            _banner(
              _c.engineLoadError ??
                  'The native simulation engine is unavailable on this platform/build. '
                      'This client does not simulate in Dart.',
              Theme.of(context).colorScheme.errorContainer,
              Theme.of(context).colorScheme.onErrorContainer,
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ConfigForm(
              initial: _c.config ?? ExperimentConfig.example(),
              onSubmit: _create,
              enabled: _c.engineAvailable,
              disabledReason: engineUnavailable
                  ? 'Creating an experiment needs the native engine, which is unavailable here.'
                  : null,
              onCancel: _c.hasExperiment
                  ? () => setState(() => _configuring = false)
                  : null,
              submitLabel: _c.hasExperiment
                  ? 'Replace experiment'
                  : 'Create experiment',
            ),
          ),
        ],
      );
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 900) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _experimentColumn(wide: true)),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 380,
                    child: ListView(
                      children: [
                        if (_c.errorMessage != null)
                          _banner(
                            _c.errorMessage!,
                            Theme.of(context).colorScheme.errorContainer,
                            Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        _controls(),
                        const Divider(height: 32),
                        DiagnosticsPanel(controller: _c),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_c.errorMessage != null)
                _banner(
                  _c.errorMessage!,
                  Theme.of(context).colorScheme.errorContainer,
                  Theme.of(context).colorScheme.onErrorContainer,
                ),
              _experimentColumn(wide: false),
              const SizedBox(height: 12),
              _controls(),
              const Divider(height: 32),
              DiagnosticsPanel(controller: _c),
            ],
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('LibNatura — Particle Laboratory'),
        actions: [
          IconButton(
            key: const Key('exportButton'),
            tooltip: 'Export experiment JSON',
            onPressed: _c.hasExperiment ? _showExportDialog : null,
            icon: const Icon(Icons.download),
          ),
          IconButton(
            key: const Key('importButton'),
            tooltip: 'Import experiment JSON',
            onPressed: _c.engineAvailable ? _showImportDialog : null,
            icon: const Icon(Icons.upload),
          ),
        ],
      ),
      body: body,
    );
  }
}
