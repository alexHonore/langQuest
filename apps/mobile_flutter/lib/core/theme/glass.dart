import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../layout/motion.dart';
import 'accents.dart';
import 'app_theme.dart';
import 'colors.dart';

enum GlassLevel { level1, level2, level3 }

LangQuestColors _colorsOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? LangQuestColors.dark : LangQuestColors.light;

/// A card of the design system: a solid surface with a hairline border and a soft shadow (no blur: frosted glass was
/// costly on the web and muddied text). [level] lifts it a little more; [customGlow] tints its border and shadow to
/// draw the eye (a review that is due). The name is kept from the Night Market era so existing screens keep working.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final GlassLevel level;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Border? border;
  final Color? customGlow;
  final VoidCallback? onTap;

  const GlassContainer({
    super.key,
    required this.child,
    this.level = GlassLevel.level1,
    this.radius = Radii.card,
    this.padding,
    this.margin,
    this.border,
    this.customGlow,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => SurfaceCard(
    radius: radius,
    padding: padding ?? const EdgeInsets.all(16),
    margin: margin,
    border: border,
    tint: customGlow,
    lift: switch (level) {
      GlassLevel.level1 => 1,
      GlassLevel.level2 => 2,
      GlassLevel.level3 => 3,
    },
    onTap: onTap,
    child: child,
  );
}

/// The design system's card: white (light) or ink (dark), rounded, a hairline border and a soft shadow. Tappable
/// when [onTap] is set (it then dips slightly under the finger).
class SurfaceCard extends StatefulWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.radius = Radii.card,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.border,
    this.tint,
    this.lift = 1,
    this.onTap,
    this.clip = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Border? border;

  /// Tints the border and shadow (an item that wants attention).
  final Color? tint;

  /// 0 flat, 1 resting, 2 raised, 3 floating.
  final int lift;
  final VoidCallback? onTap;

  /// Clip the child to the rounded corners (a picture at the top of the card).
  final bool clip;

  @override
  State<SurfaceCard> createState() => _SurfaceCardState();
}

class _SurfaceCardState extends State<SurfaceCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = widget.tint;
    final shadows = <BoxShadow>[
      if (widget.lift > 0)
        BoxShadow(
          color: tint != null ? tint.withValues(alpha: isDark ? 0.28 : 0.20) : colors.shadow,
          blurRadius: 6.0 + widget.lift * 8,
          offset: Offset(0, 1.0 + widget.lift * 2),
        ),
    ];
    final radius = BorderRadius.circular(widget.radius);
    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.clip) content = ClipRRect(borderRadius: radius, child: content);
    Widget card = AnimatedScale(
      scale: _down ? 0.985 : 1,
      duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.color ?? colors.surface,
          borderRadius: radius,
          border:
              widget.border ??
              Border.all(color: tint != null ? Color.alphaBlend(tint.withValues(alpha: 0.55), colors.surface) : colors.border, width: tint != null ? 1.5 : 1),
          boxShadow: shadows,
        ),
        child: content,
      ),
    );
    if (widget.onTap != null) {
      card = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: MouseRegion(cursor: SystemMouseCursors.click, child: card),
      );
    }
    if (widget.margin != null) card = Padding(padding: widget.margin!, child: card);
    return card;
  }
}

/// The tactile button: a solid face on a darker edge (its depth) that sinks 3 px under the finger, 100–150 ms, with a
/// light haptic. [primary] is brand purple; otherwise a white face with a hairline border. [color] gives another fill
/// (green to continue after a right answer, coral after a wrong one).
class TactileButton extends StatefulWidget {
  const TactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leadingIcon,
    this.primary = true,
    this.color,
    this.foreground,
    this.height = 54,
    this.expand = true,
    this.uppercase = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// After the label (a chevron, play).
  final IconData? icon;

  /// Before the label.
  final IconData? leadingIcon;
  final bool primary;
  final Color? color;
  final Color? foreground;
  final double height;
  final bool expand;
  final bool uppercase;

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton> {
  bool _down = false;
  static const _depth = 4.0;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final enabled = widget.onPressed != null;
    final scheme = Theme.of(context).colorScheme;
    final Color face;
    final Color ink;
    final Color edge;
    if (!enabled) {
      face = colors.surfaceMuted;
      ink = colors.textMuted;
      edge = Color.alphaBlend(colors.textMuted.withValues(alpha: 0.18), colors.surfaceMuted);
    } else if (widget.color != null || widget.primary) {
      face = widget.color ?? scheme.primary;
      ink = widget.foreground ?? CourseAccent.readableOn(face);
      edge = CourseAccent.edgeOf(face);
    } else {
      face = colors.surface;
      ink = widget.foreground ?? colors.textPrimary;
      edge = colors.border;
    }
    final down = _down && enabled;
    final duration = context.reduceMotion ? Duration.zero : const Duration(milliseconds: 110);
    final label = widget.uppercase ? widget.label.toUpperCase() : widget.label;
    final body = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOut,
      height: widget.height - _depth,
      margin: EdgeInsets.only(top: down ? _depth - 1 : 0, bottom: down ? 1 : _depth),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(Radii.control),
        border: !widget.primary && widget.color == null && enabled ? Border.all(color: colors.border, width: 1.5) : null,
        boxShadow: [BoxShadow(color: edge, offset: Offset(0, down ? 1 : _depth))],
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leadingIcon != null) ...[Icon(widget.leadingIcon, size: 19, color: ink), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: widget.uppercase ? 0.6 : 0.1, color: ink),
            ),
          ),
          if (widget.icon != null) ...[const SizedBox(width: 8), Icon(widget.icon, size: 19, color: ink)],
        ],
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _set(true) : null,
          onTapCancel: () => _set(false),
          onTapUp: (_) => _set(false),
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!();
                }
              : null,
          child: SizedBox(height: widget.height, width: widget.expand ? double.infinity : null, child: body),
        ),
      ),
    );
  }
}

/// A rounded progress bar: brand purple (or [color]) on a muted track, animating to [value] (0–1).
class ProgressPill extends StatelessWidget {
  const ProgressPill({super.key, required this.value, this.color, this.height = 10, this.track});

  final double value;
  final Color? color;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final fill = color ?? Theme.of(context).colorScheme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: track ?? colors.surfaceMuted),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0.0, 1.0)),
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(height),
                    // A highlight along the top: the bar looks filled, not painted.
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.alphaBlend(Colors.white.withValues(alpha: 0.22), fill), fill],
                      stops: const [0.0, 0.55],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round icon badge in a soft tint (list rows: review, play, pathway).
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, this.size = 44, this.background});

  final IconData icon;
  final Color color;
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: isDark ? 0.20 : 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.48, color: color),
    );
  }
}

/// A lantern's glow behind a screen's content. Kept for the immersive dark screens (calls, audio); the everyday
/// screens are flat and clean. Decorative: it takes no taps.
class LanternBloom extends StatelessWidget {
  const LanternBloom({super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.45),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ),
      ),
    ),
  );
}

/// A tappable row card: an icon badge, a title and a line under it, and a chevron when it leads somewhere (Home's
/// pathway, review and games rows; the games hub; settings links).
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.icon, required this.tint, required this.title, this.subtitle, this.onTap, this.trailing, this.highlight = false});

  final IconData icon;
  final Color tint;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Draws the eye (a review that is due): the card's border and shadow take [tint].
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    return Semantics(
      container: true,
      button: onTap != null,
      label: subtitle == null ? title : '$title. $subtitle',
      excludeSemantics: true,
      child: SurfaceCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        radius: 20,
        tint: highlight ? tint : null,
        onTap: onTap,
        child: Row(
          children: [
            IconBadge(icon: icon, color: tint),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.textPrimary, height: 1.25),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: TextStyle(fontSize: 13.5, color: colors.textSecondary, height: 1.3)),
                  ],
                ],
              ),
            ),
            ?trailing,
            if (onTap != null && trailing == null) Icon(Icons.chevron_right_rounded, size: 26, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// A course's emblem: its first letter in its own script, white on the course's artwork colours (the one place course
/// hues meet the interface). The fills darken until the glyph (large, bold) reaches 3:1.
class CourseGlyph extends StatelessWidget {
  const CourseGlyph({super.key, required this.accent, required this.glyph, this.size = 40, this.fontFallback});

  final CourseAccent accent;
  final String glyph;
  final double size;
  final List<String>? fontFallback;

  static Color _forWhite(Color fill) {
    var hsl = HSLColor.fromColor(fill);
    while (CourseAccent.contrast(Colors.white, hsl.toColor()) < 3.0 && hsl.lightness > 0.05) {
      hsl = hsl.withLightness(hsl.lightness - 0.03);
    }
    return hsl.toColor();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_forWhite(accent.lantern[0]), _forWhite(accent.lantern[1])]),
      ),
      child: ExcludeSemantics(
        child: Text(
          glyph,
          style: TextStyle(fontSize: size * 0.48, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1, fontFamilyFallback: fontFallback),
        ),
      ),
    );
  }
}
