import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/simulation_engine.dart';

/// Passive visualization of the engine snapshot.
///
/// The painter only reads [particles]; painting/repainting can never step
/// or otherwise mutate the simulation. Projection: x → horizontal,
/// y → vertical (inverted), z → marker size/opacity (depth cue only).
/// Colour encodes speed relative to the fastest particle in the snapshot;
/// velocity arrows are scaled to the fastest particle and say so.
class ParticleCanvas extends StatelessWidget {
  const ParticleCanvas({
    super.key,
    required this.particles,
    required this.boxLength,
    required this.selectedParticleId,
    required this.showVelocities,
    required this.onSelect,
  });

  final List<ParticleSnapshot> particles;
  final double boxLength;
  final int? selectedParticleId;
  final bool showVelocities;
  final ValueChanged<int?> onSelect;

  Offset _toCanvas(double x, double y, Size size) {
    const pad = 14.0;
    final w = math.max(size.width - 2 * pad, 1.0);
    final h = math.max(size.height - 2 * pad, 1.0);
    final scale = math.min(w, h) / boxLength;
    final ox = pad + (w - scale * boxLength) / 2;
    final oy = pad + (h - scale * boxLength) / 2;
    return Offset(ox + x * scale, oy + (boxLength - y) * scale);
  }

  void _handleTap(TapDownDetails details, Size size) {
    // Nearest particle within a generous pixel threshold wins.
    Offset? best;
    int? bestId;
    double bestDist = 28.0;
    for (final p in particles) {
      final c = _toCanvas(p.x, p.y, size);
      final d = (c - details.localPosition).distance;
      if (d < bestDist) {
        bestDist = d;
        best = c;
        bestId = p.id;
      }
    }
    onSelect(best == null ? null : bestId);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          key: const Key('particleCanvas'),
          onTapDown: (d) => _handleTap(d, size),
          child: CustomPaint(
            size: Size.infinite,
            painter: _ParticlePainter(
              particles: particles,
              boxLength: boxLength,
              selectedParticleId: selectedParticleId,
              showVelocities: showVelocities,
            ),
          ),
        );
      },
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter({
    required this.particles,
    required this.boxLength,
    required this.selectedParticleId,
    required this.showVelocities,
  });

  final List<ParticleSnapshot> particles;
  final double boxLength;
  final int? selectedParticleId;
  final bool showVelocities;

  @override
  void paint(Canvas canvas, Size size) {
    // Box outline (the periodic domain, projected).
    final topLeft = _project(0, boxLength, size);
    final bottomRight = _project(boxLength, 0, size);
    final boxRect = Rect.fromPoints(topLeft, bottomRight);
    canvas.drawRect(
      boxRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF94A3B8),
    );
    canvas.drawRect(boxRect, Paint()..color = const Color(0xFF0B1220));

    var maxSpeed = 0.0;
    for (final p in particles) {
      maxSpeed = math.max(maxSpeed, p.speed);
    }

    for (final p in particles) {
      final centre = _project(p.x, p.y, size);
      // Depth cue only: z near the viewer => larger, more opaque marker.
      final depth = boxLength <= 0 ? 0.0 : (p.z / boxLength).clamp(0.0, 1.0);
      final radius = 3.0 + 4.0 * depth;
      final t = maxSpeed <= 0 ? 0.0 : (p.speed / maxSpeed).clamp(0.0, 1.0);
      final slow = const Color(0xFF60A5FA);
      final fast = const Color(0xFFF97316);
      final colour = Color.lerp(
        slow,
        fast,
        t,
      )!.withValues(alpha: 0.55 + 0.45 * depth);
      canvas.drawCircle(centre, radius, Paint()..color = colour);

      if (showVelocities && maxSpeed > 0 && p.speed > 0) {
        // Arrow length: velocity scaled so the fastest particle's arrow is
        // 12% of the box edge.
        final arrowLenData = 0.12 * boxLength;
        final endDataX = p.x + (p.vx / maxSpeed) * arrowLenData;
        final endDataY = p.y + (p.vy / maxSpeed) * arrowLenData;
        final end = _project(endDataX, endDataY, size);
        canvas.drawLine(
          centre,
          end,
          Paint()
            ..color = colour
            ..strokeWidth = 1.4,
        );
      }

      if (p.id == selectedParticleId) {
        canvas.drawCircle(
          centre,
          radius + 4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = const Color(0xFFFACC15),
        );
        final label = TextPainter(
          text: TextSpan(
            text: '${p.id}',
            style: const TextStyle(
              color: Color(0xFFFACC15),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, centre + Offset(8, -radius - 16));
      }
    }
  }

  Offset _project(double x, double y, Size size) {
    const pad = 14.0;
    final w = math.max(size.width - 2 * pad, 1.0);
    final h = math.max(size.height - 2 * pad, 1.0);
    final scale = math.min(w, h) / boxLength;
    final ox = pad + (w - scale * boxLength) / 2;
    final oy = pad + (h - scale * boxLength) / 2;
    return Offset(ox + x * scale, oy + (boxLength - y) * scale);
  }

  @override
  bool shouldRepaint(_ParticlePainter old) =>
      old.particles != particles ||
      old.boxLength != boxLength ||
      old.selectedParticleId != selectedParticleId ||
      old.showVelocities != showVelocities;
}
