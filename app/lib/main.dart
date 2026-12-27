import 'package:material_ui/material_ui.dart';

import 'engine/native_engine.dart';
import 'engine/simulation_engine.dart';
import 'state/experiment_controller.dart';
import 'ui/experiment_screen.dart';

void main() {
  runApp(const LibNaturaApp());
}

/// Root app. Owns the [ExperimentController] (created here so tests can
/// inject their own) and creates the native-engine-backed controller,
/// degrading to an explicit "engine unavailable" state — never to a Dart
/// physics fallback — when the library cannot be loaded.
class LibNaturaApp extends StatefulWidget {
  const LibNaturaApp({super.key, this.controller});

  /// Test seam: when supplied, used as-is (and not disposed by the app).
  final ExperimentController? controller;

  @override
  State<LibNaturaApp> createState() => _LibNaturaAppState();
}

class _LibNaturaAppState extends State<LibNaturaApp> {
  late final ExperimentController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _ownsController = true;
      try {
        _controller = ExperimentController(engine: createNativeEngine());
      } on EngineUnavailable catch (e) {
        _controller = ExperimentController(engineLoadError: e.message);
      }
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LibNatura',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: ExperimentScreen(controller: _controller),
    );
  }
}
