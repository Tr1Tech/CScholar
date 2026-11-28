import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';

/// Desktop/web hover for cards (design plan, item 8).
///
/// The hover state is a soft accent ring plus a zero-offset glow. It never
/// translates or rescales the surface: a control that moves under the cursor
/// causes enter/exit flicker (UI rules MOT-5), and the old -3px lift plus a
/// second drop shadow read as a detached, muddy halo on the light palette —
/// the card already owns its elevation, so adding another shadow beneath it
/// doubled the edge. Dark mode tolerated the blur; light mode did not.
///
/// Inert on touch devices (only a MouseRegion drives it) and under reduced
/// motion (the AnimatedContainer snaps to zero duration and the ring is not
/// painted at all, so a reduced-motion hover has no visual cost).
class HoverLift extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  /// Kept for call-site compatibility. The surface no longer translates, so
  /// this is ignored; hover is expressed as colour and shadow only.
  final double lift;

  /// Corner radius the ring follows. It must match the child's own radius or
  /// the ring will not hug the surface.
  final double radius;

  const HoverLift({
    super.key,
    required this.child,
    this.onTap,
    this.lift = 0,
    this.radius = CScholarRadius.softCard,
  });

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final animate = motionEnabled(context);
    final radius = BorderRadius.circular(widget.radius);
    final content = AnimatedContainer(
      duration: animate ? CScholarDurations.fast : Duration.zero,
      curve: CScholarCurves.standard,
      decoration: BoxDecoration(
        borderRadius: radius,
        // A tight accent ring (spread, no blur) keeps the hover edge attached
        // to the card; the wider zero-offset glow is what the eye reads as the
        // surface waking up. Both are green-tinted, so they sit inside the
        // palette instead of becoming a grey smudge on light clay.
        boxShadow: _hovering && animate
            ? [
                BoxShadow(
                  color: CScholarColors.primaryGreen.withValues(alpha: 0.16),
                  blurRadius: 10,
                ),
                BoxShadow(
                  color: CScholarColors.primaryGreen.withValues(alpha: 0.20),
                  blurRadius: 0,
                  spreadRadius: 1.2,
                ),
              ]
            : null,
      ),
      child: widget.child,
    );
    final tappable = widget.onTap == null
        ? content
        : InkWell(onTap: widget.onTap, borderRadius: radius, child: content);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: RepaintBoundary(child: tappable),
    );
  }
}
