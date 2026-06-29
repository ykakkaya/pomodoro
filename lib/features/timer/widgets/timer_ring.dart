import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The circular countdown ring from the Stitch timer screen: a faint track with
/// an accent-coloured progress arc that sweeps clockwise from the top, with the
/// time + phase label stacked in the centre.
class TimerRing extends StatelessWidget {
  const TimerRing({
    super.key,
    required this.progress,
    required this.time,
    required this.label,
    this.alarmRinging = false,
    this.dismissHint,
  });

  /// 0.0 → 1.0 elapsed fraction.
  final double progress;
  final String time;
  final String label;

  /// When true, the ring highlights and shows [dismissHint] in place of the
  /// phase label to signal that tapping it silences the alarm.
  final bool alarmRinging;
  final String? dismissHint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = alarmRinging && dismissHint != null ? dismissHint! : label;
    return AspectRatio(
      aspectRatio: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 320),
        child: CustomPaint(
          painter: _RingPainter(
            progress: alarmRinging ? 1.0 : progress.clamp(0.0, 1.0),
            track: scheme.surfaceContainerHighest,
            arc: alarmRinging ? scheme.error : scheme.primary,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: Theme.of(context).textTheme.displayLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  caption.toUpperCase(),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: alarmRinging ? scheme.error : scheme.onSurfaceVariant,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.arc,
  });

  final double progress;
  final Color track;
  final Color arc;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = arc
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.arc != arc || old.track != track;
}
