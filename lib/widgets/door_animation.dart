import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/colors.dart';

/// La puerta de dos hojas que se abre en 3D cuando el grupo llega a
/// unanimidad, con el resplandor violeta-magenta detrás (spec §6).
class DoorAnimation extends StatelessWidget {
  const DoorAnimation({super.key, required this.ready});

  final bool ready;

  static const _duration = Duration(milliseconds: 1000);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      height: 208,
      child: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: ready
                  ? RadialGradient(
                      colors: [
                        AppColors.magenta.withValues(alpha: 0.4),
                        AppColors.violet.withValues(alpha: 0.15),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.6, 0.75],
                    )
                  : null,
            ),
          ),
          Row(
            children: [
              Expanded(child: _DoorHalf(ready: ready, isLeft: true)),
              Expanded(child: _DoorHalf(ready: ready, isLeft: false)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DoorHalf extends StatelessWidget {
  const _DoorHalf({required this.ready, required this.isLeft});

  final bool ready;
  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    final openDegrees = isLeft ? -108.0 : 108.0;
    final targetAngle = ready ? openDegrees * math.pi / 180 : 0.0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: targetAngle),
      duration: DoorAnimation._duration,
      curve: Curves.easeInOutCubic,
      builder: (context, angle, child) {
        final transform = Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(angle);
        return Transform(
          alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
          transform: transform,
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: isLeft ? Alignment.topLeft : Alignment.topRight,
            end: isLeft ? Alignment.bottomRight : Alignment.bottomLeft,
            colors: const [AppColors.doorPanelStart, AppColors.doorPanelEnd],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          borderRadius: BorderRadius.horizontal(
            left: isLeft ? const Radius.circular(6) : Radius.zero,
            right: isLeft ? Radius.zero : const Radius.circular(6),
          ),
        ),
      ),
    );
  }
}
