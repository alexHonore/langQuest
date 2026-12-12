import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'clay_look.dart';

/// Clay portraits, drawn in code: the art roster's "soft dimensional" recipe (`packages/ui/src/art/characters`,
/// `docs/design/character-casting.md` §4) as a painter, so a face can blink, talk and answer a touch.
///
/// The recipe: every material is a soft radial ramp lit from the upper left, with a cool rim light along its
/// lower-right edge; no outlines, materials separate by value; gradients and clips only, no blurs. The space is
/// 120 × 120 with the disc of radius 56 at (60, 60), like the roster's portraits, so both read as one family.

const _x0 = 60.0;
const _y0 = 52.0;
const _pivotY = _y0 + 20;
const _eyeDx = 9.4;
const _eyeY = _y0 + 1;
const _mouthY = _y0 + 16.5;

const _zoom = 1.2;

/// The shoulders sit this much higher than on the roster's rig: a shorter neck reads better small.
const _neckRise = 5.0;

const _teeth = Color(0xFFFBF7F2);
const _tongue = Color(0xFFD9646E);
const _frame = Color(0xFF3B3230);
const _charcoal = Color(0xFF3C3F45);
const _rimLight = Color(0xFFEEF5FF);
const _shadowInk = Color(0xFF3A2418);
const _pupil = Color(0xFF1D1310);
const _white = Color(0xFFFFFFFF);

/// [color] towards black (negative [amount]) or white (positive), 0–1.
Color shade(Color color, double amount) => Color.lerp(color, amount < 0 ? const Color(0xFF000000) : _white, amount.abs().clamp(0.0, 1.0))!;

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/* ------------------------------------------------------------------------------------------------ paths --- */

final _token = RegExp(r'[MmLlHhVvCcQqTtZz]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?');

/// A path from SVG path data (`M L H V C Q T Z`, absolute or relative): the roster's shapes are written that way.
Path svgPath(String data) {
  final path = Path();
  final tokens = [for (final m in _token.allMatches(data)) m[0]!];
  var i = 0;
  var command = '';
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0, controlX = 0.0, controlY = 0.0;
  double next() => double.parse(tokens[i++]);
  bool atCommand() => tokens[i].codeUnitAt(0) >= 65;
  while (i < tokens.length) {
    if (atCommand()) command = tokens[i++];
    final relative = command == command.toLowerCase();
    final ox = relative ? x : 0.0;
    final oy = relative ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = ox + next();
        y = oy + next();
        path.moveTo(x, y);
        startX = controlX = x;
        startY = controlY = y;
        command = relative ? 'l' : 'L';
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
        controlX = x;
        controlY = y;
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
        controlX = x;
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
        controlY = y;
      case 'C':
        final x1 = ox + next(), y1 = oy + next(), x2 = ox + next(), y2 = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
        controlX = x;
        controlY = y;
      case 'Q':
        controlX = ox + next();
        controlY = oy + next();
        x = ox + next();
        y = oy + next();
        path.quadraticBezierTo(controlX, controlY, x, y);
      case 'T':
        controlX = 2 * x - controlX;
        controlY = 2 * y - controlY;
        x = ox + next();
        y = oy + next();
        path.quadraticBezierTo(controlX, controlY, x, y);
      case 'Z':
        path.close();
        x = controlX = startX;
        y = controlY = startY;
        if (i < tokens.length && !atCommand()) i++;
      default:
        i++;
    }
  }
  return path;
}

Path _oval(double cx, double cy, double rx, double ry) => Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

Path _round(double x, double y, double w, double h, double r) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

/* ------------------------------------------------------------------------------------------------- pose --- */

/// What a face is doing at one instant. Everything is continuous, so one pose glides into another.
class ClayPose {
  const ClayPose({
    this.tilt = 0,
    this.eyeOpen = 1,
    this.wink = 0,
    this.happy = 0,
    this.gaze = Offset.zero,
    this.browLeft = 0,
    this.browRight = 0,
    this.smile = 0.5,
    this.open = 0,
    this.blush = 0,
    this.wave = 0,
    this.waveSwing = 0,
    this.lift = 0,
    this.squash = 0,
  });

  /// Head tilt, in degrees (positive leans to the viewer's right).
  final double tilt;

  /// 0 shut – 1 open – 1.25 wide.
  final double eyeOpen;

  /// 0–1: the viewer's right eye shuts.
  final double wink;

  /// 0–1: the eyes close into smiling arcs.
  final double happy;

  /// Where the eyes look, in portrait units (about ±1.6).
  final Offset gaze;

  /// How far each brow is raised (negative: lowered).
  final double browLeft;
  final double browRight;

  /// −0.4 (a little down) – 1 (a wide smile).
  final double smile;

  /// 0 closed – 1 wide open.
  final double open;
  final double blush;

  /// 0–1: the hand comes up to wave; [waveSwing] is its angle, in degrees.
  final double wave;
  final double waveSwing;

  /// The whole bust rises by this much (breath, a hop).
  final double lift;

  /// 0–1: pressed down under a finger.
  final double squash;

  static const neutral = ClayPose();
  static const grin = ClayPose(tilt: 4, happy: 1, browLeft: 2, browRight: 2, smile: 1, open: 0.5, blush: 0.9, wave: 1);
  static const winking = ClayPose(tilt: -4, wink: 1, browLeft: 1.5, browRight: -0.5, smile: 0.95, blush: 0.6);
  static const surprised = ClayPose(eyeOpen: 1.25, browLeft: 3, browRight: 3, smile: 0, open: 0.55);

  /// Understood: a nod and a warm smile (no wave: the conversation goes on).
  static const pleased = ClayPose(tilt: 3, happy: 1, browLeft: 1.6, browRight: 1.6, smile: 1, open: 0.3, blush: 0.6);

  /// Did not catch it: the head on one side, one brow up, the mouth small.
  static const puzzled = ClayPose(tilt: -7, eyeOpen: 1.1, browLeft: 2.6, browRight: -0.8, smile: 0.22, open: 0.12);

  static ClayPose lerp(ClayPose a, ClayPose b, double t) => ClayPose(
    tilt: ui.lerpDouble(a.tilt, b.tilt, t)!,
    eyeOpen: ui.lerpDouble(a.eyeOpen, b.eyeOpen, t)!,
    wink: ui.lerpDouble(a.wink, b.wink, t)!,
    happy: ui.lerpDouble(a.happy, b.happy, t)!,
    gaze: Offset.lerp(a.gaze, b.gaze, t)!,
    browLeft: ui.lerpDouble(a.browLeft, b.browLeft, t)!,
    browRight: ui.lerpDouble(a.browRight, b.browRight, t)!,
    smile: ui.lerpDouble(a.smile, b.smile, t)!,
    open: ui.lerpDouble(a.open, b.open, t)!,
    blush: ui.lerpDouble(a.blush, b.blush, t)!,
    wave: ui.lerpDouble(a.wave, b.wave, t)!,
    waveSwing: ui.lerpDouble(a.waveSwing, b.waveSwing, t)!,
    lift: ui.lerpDouble(a.lift, b.lift, t)!,
    squash: ui.lerpDouble(a.squash, b.squash, t)!,
  );

  ClayPose copyWith({
    double? tilt,
    double? eyeOpen,
    double? wink,
    double? happy,
    Offset? gaze,
    double? browLeft,
    double? browRight,
    double? smile,
    double? open,
    double? blush,
    double? wave,
    double? waveSwing,
    double? lift,
    double? squash,
  }) => ClayPose(
    tilt: tilt ?? this.tilt,
    eyeOpen: eyeOpen ?? this.eyeOpen,
    wink: wink ?? this.wink,
    happy: happy ?? this.happy,
    gaze: gaze ?? this.gaze,
    browLeft: browLeft ?? this.browLeft,
    browRight: browRight ?? this.browRight,
    smile: smile ?? this.smile,
    open: open ?? this.open,
    blush: blush ?? this.blush,
    wave: wave ?? this.wave,
    waveSwing: waveSwing ?? this.waveSwing,
    lift: lift ?? this.lift,
    squash: squash ?? this.squash,
  );

  @override
  bool operator ==(Object other) =>
      other is ClayPose &&
      other.tilt == tilt &&
      other.eyeOpen == eyeOpen &&
      other.wink == wink &&
      other.happy == happy &&
      other.gaze == gaze &&
      other.browLeft == browLeft &&
      other.browRight == browRight &&
      other.smile == smile &&
      other.open == open &&
      other.blush == blush &&
      other.wave == wave &&
      other.waveSwing == waveSwing &&
      other.lift == lift &&
      other.squash == squash;

  @override
  int get hashCode => Object.hash(tilt, eyeOpen, wink, happy, gaze, browLeft, browRight, smile, open, blush, wave, waveSwing, lift, squash);
}

/* -------------------------------------------------------------------------------------------------- rig --- */

/// A material: its value, its lit side and its shaded side.
class _Clay {
  _Clay(this.base, [double hi = 0.2, double lo = -0.32]) : hi = shade(base, hi), lo = shade(base, lo);
  final Color base;
  final Color hi;
  final Color lo;
}

/// One thing to draw: a path, its paint and, for a lit shape, the rim light stroked inside it.
class _Op {
  _Op(this.path, this.paint, [this.rim]);
  final Path path;
  final Paint paint;
  final Paint? rim;
}

class _Head {
  _Head(this.rx, this.ry, this.top, this.bottom, this.path);
  final double rx;
  final double ry;
  final double top;
  final double bottom;
  final Path path;
}

_Head _headOf(HeadShape shape) {
  const x = _x0, y = _y0;
  switch (shape) {
    case HeadShape.round:
      return _Head(21, 22, y - 22, y + 22, _oval(x, y, 21, 22));
    case HeadShape.oval:
      return _Head(19.5, 24, y - 24, y + 24, _oval(x, y, 19.5, 24));
    case HeadShape.long:
      return _Head(18, 26, y - 25, y + 27, _oval(x, y + 1, 18, 26));
    case HeadShape.square:
      const top = Radius.circular(16), bottom = Radius.circular(13);
      return _Head(
        20.5,
        23,
        y - 23,
        y + 23,
        Path()..addRRect(
          RRect.fromRectAndCorners(const Rect.fromLTWH(x - 20.5, y - 23, 41, 46), topLeft: top, topRight: top, bottomLeft: bottom, bottomRight: bottom),
        ),
      );
    case HeadShape.heart:
      return _Head(
        21,
        23,
        y - 25,
        y + 23,
        svgPath(
          'M${x - 21},${y - 8} C${x - 21},${y - 24} ${x - 10},${y - 25} $x,${y - 25} C${x + 10},${y - 25} ${x + 21},${y - 24} ${x + 21},${y - 8} '
          'C${x + 21},${y + 8} ${x + 10},${y + 23} $x,${y + 23} C${x - 10},${y + 23} ${x - 21},${y + 8} ${x - 21},${y - 8}Z',
        ),
      );
  }
}

/// Everything of a portrait that does not move, built once per look: the bust, the head under the features, and
/// what lies over them (fringe, hat, glasses). The features themselves are drawn per frame, from a [ClayPose].
class ClayRig {
  ClayRig._(this.look, this.dark, this.flat) {
    _build();
  }

  /// The rig of [look]. [flat]: the small level of detail (flat values, dot eyes), for a face in a list.
  factory ClayRig.of(ClayLook look, {bool dark = false, bool flat = false}) {
    if (_rigs.length > 96) _rigs.clear();
    return _rigs[(look, dark, flat)] ??= ClayRig._(look, dark, flat);
  }

  static final _rigs = <(ClayLook, bool, bool), ClayRig>{};

  final ClayLook look;
  final bool dark;
  final bool flat;

  final _torso = <_Op>[];
  final _under = <_Op>[];
  final _over = <_Op>[];

  late final _Head _h = _headOf(look.head);
  late final Color _skin = look.skinColor;
  late final _Clay _skinClay = _Clay(_skin, 0.16, -0.3);
  late final _Clay _hairClay = _Clay(look.hairColor, 0.22, -0.38);
  late final _Clay _clothClay = _Clay(look.cloth, 0.18, -0.32);
  late final _Clay _accentClay = _Clay(look.accent, 0.16, -0.3);

  /// The dark of a feature (lashes): a deep value of the skin, never black.
  late final Color _ink = shade(_skin, -0.66);

  /// The soft shadow of the skin (lids, nose, smile lines).
  late final Color _soft = shade(_skin, -0.32);
  late final Color _lip = _mix(shade(_skin, -0.28), const Color(0xFFB5524B), 0.55);
  late final Color _mouthDark = _mix(_lip, const Color(0xFF1A0C10), 0.62);
  late final Color _brow = HairColors.isLight(look.hairColor) ? _mix(look.hairColor, const Color(0xFF4A3A2A), 0.45) : shade(look.hairColor, -0.1);
  late final Color _lid = _mix(_skinClay.hi, _skin, 0.75);
  late final Paint _disc;

  double get _headScale => switch (look.age) {
    AgeBand.child => 1.1,
    AgeBand.teen => 1.03,
    _ => 1.0,
  };
  double get _shoulders => switch (look.age) {
    AgeBand.child => 0.8,
    AgeBand.teen => 0.92,
    _ => 1.0,
  };
  double get _eyeScale => switch (look.age) {
    AgeBand.child => 1.12,
    AgeBand.teen => 1.04,
    _ => 1.0,
  };

  /* ---- paint helpers ---- */

  static Float64List _boxMatrix(Rect b) => Float64List.fromList([b.width, 0, 0, 0, 0, b.height, 0, 0, 0, 0, 1, 0, b.left, b.top, 0, 1]);

  Paint _clay(Rect bounds, _Clay clay) {
    final paint = Paint();
    if (flat || bounds.width < 0.01 || bounds.height < 0.01) return paint..color = clay.base;
    return paint
      ..shader = ui.Gradient.radial(const Offset(0.36, 0.3), 0.8, [clay.hi, clay.base, clay.lo], const [0, 0.52, 1], TileMode.clamp, _boxMatrix(bounds));
  }

  void _fill(List<_Op> to, Path path, _Clay clay, [double rim = 0]) {
    final bounds = path.getBounds();
    Paint? rimPaint;
    if (!flat && rim > 0 && bounds.width > 0.01 && bounds.height > 0.01) {
      rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rim
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          [_rimLight.withValues(alpha: 0), _rimLight.withValues(alpha: dark ? 0.62 : 0.46)],
          const [0.5, 1],
        );
    }
    to.add(_Op(path, _clay(bounds, clay), rimPaint));
  }

  void _plain(List<_Op> to, Path path, Color color, [double opacity = 1]) => to.add(_Op(path, Paint()..color = color.withValues(alpha: opacity)));

  void _line(List<_Op> to, Path path, Color color, double width, [double opacity = 1]) => to.add(_Op(path, _strokeOf(color, width, opacity)));

  static Paint _strokeOf(Color color, double width, [double opacity = 1]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color.withValues(alpha: opacity);

  /// A vertical fade of [color] (hairline shadow, the chin's shadow on the neck).
  void _fade(List<_Op> to, Path path, Color color, double opacity) {
    if (flat) {
      _plain(to, path, color, opacity * 0.6);
      return;
    }
    final b = path.getBounds();
    to.add(_Op(path, Paint()..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [color.withValues(alpha: opacity), color.withValues(alpha: 0)])));
  }

  void _specular(List<_Op> to, double cx, double cy, double rx, double ry, double opacity) {
    if (flat) return;
    final turn = Matrix4.rotationZ(-28 * math.pi / 180).storage;
    final path = _oval(0, 0, rx, ry).transform(turn).shift(Offset(cx, cy));
    _plain(to, path, _white, opacity);
  }

  /* ---- build ---- */

  void _build() {
    final discBase = dark ? shade(look.backdrop, -0.62) : look.backdrop;
    _disc = _clay(const Rect.fromLTWH(4, 4, 112, 112), _Clay(discBase, dark ? 0.12 : 0.08, dark ? -0.3 : -0.14));
    _buildTorso();
    _hairBack();
    _ears();
    _fill(_under, _h.path, _skinClay, 3.8);
    _specular(_under, _x0 - 9, _y0 - 12, 6.5, 3.2, 0.2);
    final shadowed = _hairFront(_over);
    if (shadowed) {
      final t = _h.top, r = _h.rx;
      _fade(_under, svgPath('M${_x0 - r},${t + 14} Q$_x0,${t + 2} ${_x0 + r},${t + 14} Q$_x0,${t + 24} ${_x0 - r},${t + 14}Z'), _soft, 0.45);
    }
    _faceDetails();
    _nose();
    _facialHair();
    _hats(_over);
    _glasses(_over);
  }

  void _buildTorso() {
    final to = _torso;
    final clothDark = _Clay(shade(look.cloth, -0.16), 0.14, -0.28);
    final accentDark = _Clay(shade(look.accent, -0.12), 0.14, -0.28);
    final neckline = svgPath('M46,91 Q60,101 74,91 Q60,97 46,91Z');
    void soft(String d, double w, [double opacity = 0.4]) => _line(to, svgPath(d), _clothClay.lo, w, opacity);
    void button(double cx, double cy) {
      if (!flat) _plain(to, _oval(cx, cy, 1.3, 1.3), _teeth, 0.9);
    }

    // The neck, shadowed from the chin, then the shoulders.
    _fill(to, _round(52, 66, 16, 28, 5), _skinClay);
    _fade(to, _round(52, 66, 16, 22, 5), _soft, 0.55);
    _fill(to, svgPath('M14,124 C14,98 36,90 60,90 C84,90 106,98 106,124Z'), _clothClay, 4.2);
    if (!flat) {
      to.add(
        _Op(
          _oval(60, 93, 20, 5.5),
          Paint()
            ..shader = ui.Gradient.radial(
              const Offset(0.5, 0.5),
              0.5,
              [_shadowInk.withValues(alpha: 0.38), _shadowInk.withValues(alpha: 0.17), _shadowInk.withValues(alpha: 0)],
              const [0, 0.6, 1],
              TileMode.clamp,
              _boxMatrix(const Rect.fromLTWH(40, 87.5, 40, 11)),
            ),
        ),
      );
    }

    switch (look.clothing) {
      case Clothing.crew:
        _fill(to, neckline, clothDark);
      case Clothing.vneck:
        _fill(to, svgPath('M50,91 L60,106 L70,91Z'), _skinClay);
        soft('M50,91 L60,106 L70,91', 1.6, 0.6);
      case Clothing.collar:
        _fill(to, svgPath('M50,90 L60,102 L70,90 L74,96 L64,110 L60,104 L56,110 L46,96Z'), _accentClay, 2);
        soft('M60,104 V124', 1.1);
        button(60, 112);
        button(60, 119);
      case Clothing.apron:
        _fill(to, neckline, clothDark);
        _fill(to, svgPath('M40,124 V104 Q40,98 46,98 H74 Q80,98 80,104 V124Z'), _accentClay, 3);
        _line(to, svgPath('M46,98 C46,92 50,90 54,90'), look.accent, 2.2);
        _line(to, svgPath('M74,98 C74,92 70,90 66,90'), look.accent, 2.2);
      case Clothing.coat:
        _fill(to, svgPath('M46,91 L60,112 L74,91 L82,96 L82,124 H38 V96Z'), clothDark, 3);
        _fill(to, svgPath('M46,91 L60,112 L74,91Z'), _accentClay, 1.8);
        soft('M60,112 V124', 1.1);
      case Clothing.hoodie:
        _fill(to, svgPath('M38,100 C40,90 50,86 60,86 C70,86 80,90 82,100 Q70,96 60,104 Q50,96 38,100Z'), clothDark, 2.6);
        _line(to, svgPath('M54,104 V116 M66,104 V116'), look.accent, 2.2);
      case Clothing.blazer:
        _fill(to, svgPath('M44,94 L60,124 L76,94 L76,124 H44Z'), _accentClay);
        if (look.extras.contains(Extra.tie)) _fill(to, svgPath('M57,97 L63,97 L61.5,116 L60,120 L58.5,116Z'), clothDark);
        _fill(to, svgPath('M44,94 L52,96 L60,118 L68,96 L76,94 L82,100 L82,124 H38 V100Z'), _clothClay, 3);
        soft('M52,96 L46,104 M68,96 L74,104', 1.1, 0.35);
      case Clothing.scarf:
        _fill(to, svgPath('M40,97 Q60,110 80,97 L83,106 Q60,120 37,106Z'), _accentClay, 2.6);
        _fill(to, svgPath('M70,108 L80,124 H90 L78,104Z'), accentDark);
        _line(to, svgPath('M46,104 Q50,110 56,112'), _accentClay.lo, 1.2, 0.6);
      case Clothing.cardigan:
        _fill(to, svgPath('M48,91 L60,108 L72,91 L72,124 H48Z'), _accentClay);
        soft('M46,92 L55,96 L55,124 M74,92 L65,96 L65,124', 1.2, 0.5);
        button(60, 114);
        button(60, 120);
      case Clothing.scrubs:
        _fill(to, svgPath('M49,91 L60,104 L71,91 Q60,97 49,91Z'), clothDark);
        _fill(to, _round(66, 110, 10, 9, 1.5), clothDark);
      case Clothing.polo:
        _fill(to, svgPath('M50,90 L60,100 L70,90 L73,95 L63,104 L60,100 L57,104 L47,95Z'), clothDark, 1.6);
        soft('M60,100 V110', 1.1);
        button(60, 104);
        button(60, 108.5);
      case Clothing.turtleneck:
        _fill(to, _round(49, 78, 22, 14, 6), _clothClay, 2);
        soft('M51,85 H69', 1, 0.35);
      case Clothing.kurta:
        _fill(to, svgPath('M50,90 Q60,98 70,90 Q60,101 50,90Z'), _accentClay);
        _fill(to, _round(57, 92, 6, 18, 2), _accentClay);
        button(60, 97);
        button(60, 103);
      case Clothing.jersey:
        _fill(to, svgPath('M50,90 L60,101 L70,90 L68,88 L60,97 L52,88Z'), _accentClay);
        _fill(to, svgPath('M38,110 L60,118 L82,110 L82,116 L60,124 L38,116Z'), _accentClay);
      case Clothing.overalls:
        _fill(to, neckline, clothDark);
        _fill(to, svgPath('M48,90 L50,124 H56 L54,90Z'), _accentClay, 1.4);
        _fill(to, svgPath('M66,90 L64,124 H70 L72,90Z'), _accentClay, 1.4);
        _fill(to, _round(46, 106, 28, 18, 3), _accentClay, 2);
    }
    if (look.extras.contains(Extra.tie) && look.clothing != Clothing.blazer) _fill(to, svgPath('M57,100 L63,100 L61.5,118 L60,121 L58.5,118Z'), _accentClay);
    if (look.extras.contains(Extra.lanyard)) {
      _line(to, svgPath('M52,94 L58,118 M68,94 L62,118'), ClothColors.coral, 1.8);
      _plain(to, _round(56, 116, 8, 6, 1.5), _white);
    }
    if (look.extras.contains(Extra.stethoscope)) {
      _line(to, svgPath('M48,92 C48,104 54,110 60,112 C66,110 72,104 72,92'), _charcoal, 1.8);
      _plain(to, _oval(60, 113, 2.6, 2.6), const Color(0xFFC9CDD2));
      _plain(to, _oval(60, 113, 1.2, 1.2), const Color(0xFF8A9099));
    }
  }

  void _hairBack() {
    final to = _under;
    const x = _x0, y = _y0;
    final r = _h.rx, t = _h.top;
    void curl(double cx, double cy, double radius, [double rim = 0]) => _fill(to, _oval(cx, cy, radius, radius), _hairClay, rim);
    switch (look.hair) {
      case HairStyle.longStraight:
        _fill(
          to,
          svgPath(
            // Two lengths over the shoulders: between them the neck and the collar stay in view.
            'M${x - r - 3},${t + 14} C${x - r - 6},${y + 30} ${x - r - 2},${y + 46} ${x - r + 2},${y + 48} H${x - 10} Q${x - 8},${y + 34} ${x - 8.5},${y + 16} '
            'H${x + 8.5} Q${x + 8},${y + 34} ${x + 10},${y + 48} H${x + r - 2} '
            'C${x + r + 2},${y + 46} ${x + r + 6},${y + 30} ${x + r + 3},${t + 14} Q$x,${t - 6} ${x - r - 3},${t + 14}Z',
          ),
          _hairClay,
          3,
        );
      case HairStyle.wavyMedium:
        _fill(
          to,
          svgPath(
            'M${x - r - 4},${t + 12} C${x - r - 9},${y + 16} ${x - r - 3},${y + 28} ${x - r - 6},${y + 36} C${x - r + 4},${y + 38} ${x - r + 8},${y + 30} ${x - r + 10},${y + 24} '
            'L${x + r - 10},${y + 24} C${x + r - 8},${y + 30} ${x + r - 4},${y + 38} ${x + r + 6},${y + 36} C${x + r + 3},${y + 28} ${x + r + 9},${y + 16} ${x + r + 4},${t + 12} '
            'Q$x,${t - 6} ${x - r - 4},${t + 12}Z',
          ),
          _hairClay,
          3,
        );
      case HairStyle.bob:
        _fill(
          to,
          svgPath(
            'M${x - r - 4},${t + 10} C${x - r - 7},${y + 10} ${x - r - 5},${y + 20} ${x - r - 1},${y + 22} H${x + r + 1} '
            'C${x + r + 5},${y + 20} ${x + r + 7},${y + 10} ${x + r + 4},${t + 10} Q$x,${t - 6} ${x - r - 4},${t + 10}Z',
          ),
          _hairClay,
          3,
        );
      case HairStyle.braids:
        final braid = svgPath('M${x + r - 6},${y + 2} C${x + r + 2},${y + 16} ${x + r + 4},${y + 30} ${x + r - 2},${y + 44}');
        _line(to, braid, look.hairColor, 7.5);
        if (!flat) {
          _line(to, braid, _hairClay.hi, 2.2, 0.35);
          _line(to, svgPath('M${x + r - 4},${y + 10} l3,3 M${x + r - 1},${y + 20} l3,3 M${x + r},${y + 30} l3,3'), shade(look.hairColor, -0.3), 1.4);
        }
      case HairStyle.locs || HairStyle.twists:
        final twists = look.hair == HairStyle.twists;
        for (final dx in const [-14.0, -7.0, 0.0, 7.0, 14.0]) {
          _line(to, svgPath('M${x + dx},${t + 10} Q${x + dx * 1.6},${y + 20} ${x + dx * 1.7},${y + 34}'), look.hairColor, twists ? 5.2 : 4.4);
          if (!flat && twists) {
            _line(to, svgPath('M${x + dx * 1.2},${y + 4} l1,2 M${x + dx * 1.45},${y + 14} l1,2 M${x + dx * 1.62},${y + 24} l1,2'), _hairClay.hi, 1.2, 0.45);
          }
        }
      case HairStyle.ponytail:
        final tail = svgPath('M${x + 6},${t + 4} C${x + 26},${t - 2} ${x + 30},${y + 14} ${x + 22},${y + 30}');
        _line(to, tail, look.hairColor, 7.4);
        if (!flat) _line(to, tail, _hairClay.hi, 2, 0.3);
      case HairStyle.pigtails:
        for (final side in const [-1.0, 1.0]) {
          _fill(to, _oval(x + side * (r + 5), y + 6, 5.5, 9.5), _hairClay, 2.2);
          _fill(to, _oval(x + side * (r + 5), y - 2, 3.2, 1.6), _accentClay);
        }
      case HairStyle.afro:
        curl(x, y - 4, r + 12, 3.2);
      case HairStyle.curlyVolume:
        curl(x - r + 2, y - 4, 12);
        curl(x + r - 2, y - 4, 12);
        curl(x - r + 10, y - 16, 12);
        curl(x + r - 10, y - 16, 12);
        curl(x, y - 20, 13, 2.4);
        curl(x - r + 4, y + 8, 10);
        curl(x + r - 4, y + 8, 10);
      case HairStyle.headscarf:
        _fill(
          to,
          svgPath(
            'M${x - r - 6},${t + 12} C${x - r - 10},${y + 20} ${x - r - 4},${y + 44} ${x - 6},${y + 48} H${x + 8} '
            'C${x + r + 6},${y + 44} ${x + r + 10},${y + 20} ${x + r + 6},${t + 12} Q$x,${t - 8} ${x - r - 6},${t + 12}Z',
          ),
          _accentClay,
          3.2,
        );
      default:
        break;
    }
  }

  /// The hair over the forehead. True when a hairline shadow belongs under it.
  bool _hairFront(List<_Op> to) {
    const x = _x0;
    final r = _h.rx, t = _h.top;
    void fill(String d, [double rim = 2.4]) => _fill(to, svgPath(d), _hairClay, rim);
    // A cap of hair from temple to temple: [crown] above the head's top, the fringe [down] at the temples and [mid] at the centre.
    String cap(double down, double crown, double mid) =>
        'M${x - r + 1},${t + down} C${x - r},${t - crown + 4} ${x - 10},${t - crown} $x,${t - crown} C${x + 10},${t - crown} ${x + r},${t - crown + 4} ${x + r - 1},${t + down} '
        'C${x + 8},${t + mid} ${x - 8},${t + mid} ${x - r + 1},${t + down}Z';
    switch (look.hair) {
      case HairStyle.short:
        fill(
          'M${x - r + 1},${t + 16} C${x - r - 1},${t + 2} ${x - 8},${t - 4} ${x + 2},${t - 3} C${x + 14},${t - 3} ${x + r + 1},${t + 4} ${x + r - 1},${t + 15} '
          'C${x + r - 6},${t + 8} ${x + 4},${t + 4} ${x - 6},${t + 8} C${x - 12},${t + 10} ${x - r + 4},${t + 12} ${x - r + 1},${t + 16}Z',
        );
      case HairStyle.buzz:
        final path = svgPath(
          'M${x - r + 1},${t + 13} C${x - r},${t + 2} ${x - 10},${t - 2} $x,${t - 2} C${x + 10},${t - 2} ${x + r},${t + 2} ${x + r - 1},${t + 13} '
          'C${x + 8},${t + 7} ${x - 8},${t + 7} ${x - r + 1},${t + 13}Z',
        );
        to.add(_Op(path, _clay(path.getBounds(), _hairClay), null));
        return false;
      case HairStyle.curlyShort:
        fill(
          'M${x - r},${t + 15} C${x - r - 3},${t + 2} ${x - 10},${t - 6} $x,${t - 5} C${x + 10},${t - 6} ${x + r + 3},${t + 2} ${x + r},${t + 15} '
          'C${x + r - 4},${t + 10} ${x + 6},${t + 6} $x,${t + 9} C${x - 6},${t + 6} ${x - r + 4},${t + 10} ${x - r},${t + 15}Z',
        );
        for (final (cx, cy) in [
          (x - r + 1.5, t + 9),
          (x + r - 1.5, t + 9),
          (x - r + 5.5, t + 2.5),
          (x + r - 5.5, t + 2.5),
          (x - 8, t - 2),
          (x + 8, t - 2),
          (x, t - 3.5),
        ]) {
          _fill(to, _oval(cx, cy, 5.2, 5.2), _hairClay);
        }
      case HairStyle.curlyVolume || HairStyle.afro || HairStyle.locs || HairStyle.twists:
        fill(cap(12, 0, 8), 2);
      case HairStyle.longStraight:
        fill(
          'M${x - r - 1},${t + 18} C${x - r - 2},${t + 2} ${x - 8},${t - 4} $x,${t - 4} C${x + 8},${t - 4} ${x + r + 2},${t + 2} ${x + r + 1},${t + 18} '
          'L${x + r - 3},${t + 14} Q$x,${t + 6} ${x - r + 3},${t + 14}Z',
        );
      case HairStyle.bob || HairStyle.pigtails:
        fill(
          'M${x - r - 1},${t + 16} C${x - r - 2},${t + 2} ${x - 6},${t - 4} ${x + 2},${t - 4} C${x + 10},${t - 4} ${x + r + 2},${t + 2} ${x + r + 1},${t + 16} '
          'C${x + r - 2},${t + 6} ${x + 2},${t + 4} ${x - 4},${t + 10} C${x - 8},${t + 14} ${x - r + 3},${t + 12} ${x - r - 1},${t + 16}Z',
        );
      case HairStyle.bun:
        _fill(to, _oval(x, t - 2, 8, 8), _hairClay, 2.4);
        fill(cap(14, 1, 8));
      case HairStyle.topknot:
        _fill(to, _oval(x, t - 4, 7, 5.5), _hairClay, 2.2);
        fill(cap(12, 1, 6), 1.8);
      case HairStyle.braids:
        fill(cap(14, 1, 8));
        if (!flat) _line(to, svgPath('M${x - 6},${t + 1} Q${x + 4},${t + 4} ${x + 10},${t + 10}'), _hairClay.lo, 1.2);
      case HairStyle.cornrows:
        fill(cap(12, 3, 8), 1.8);
        if (!flat) {
          for (final dx in const [-12.0, -6.0, 0.0, 6.0, 12.0]) {
            _line(to, svgPath('M${x + dx * 0.6},${t + 9.5} Q${x + dx * 0.9},${t + 2} ${x + dx * 1.2},${t - 2.2}'), _hairClay.hi, 0.9, 0.55);
          }
        }
      case HairStyle.wavyMedium:
        fill(
          'M${x - r - 1},${t + 18} C${x - r - 2},${t + 2} ${x - 8},${t - 5} ${x + 2},${t - 4} C${x + 12},${t - 4} ${x + r + 2},${t + 2} ${x + r + 1},${t + 18} '
          'C${x + r - 3},${t + 10} ${x + 10},${t + 4} $x,${t + 10} C${x - 8},${t + 12} ${x - r + 3},${t + 12} ${x - r - 1},${t + 18}Z',
        );
      case HairStyle.sidePart:
        fill(
          'M${x - r + 1},${t + 15} C${x - r - 2},${t + 2} ${x - 10},${t - 6} ${x + 4},${t - 5} C${x + 16},${t - 5} ${x + r + 2},${t + 3} ${x + r - 1},${t + 15} '
          'C${x + r - 6},${t + 6} ${x + 10},${t + 2} ${x - 8},${t + 12} C${x - 12},${t + 13} ${x - r + 3},${t + 12} ${x - r + 1},${t + 15}Z',
        );
      case HairStyle.ponytail:
        fill(cap(14, 2, 8));
      case HairStyle.headscarf:
        _fill(
          to,
          svgPath(
            'M${x - r - 2},${t + 20} C${x - r - 4},${t + 2} ${x - 8},${t - 6} $x,${t - 6} C${x + 8},${t - 6} ${x + r + 4},${t + 2} ${x + r + 2},${t + 20} '
            'C${x + r - 2},${t + 10} ${x + 10},${t + 5} $x,${t + 5} C${x - 10},${t + 5} ${x - r + 2},${t + 10} ${x - r - 2},${t + 20}Z',
          ),
          _accentClay,
          2.6,
        );
      case HairStyle.bald:
        _specular(to, x - 6, t + 7, 5.5, 2.4, 0.22);
        if (look.age == AgeBand.elder) {
          // What is left at the temples.
          for (final side in const [-1.0, 1.0]) {
            _fill(to, _oval(x + side * (r - 0.5), _y0 - 5, 2.6, 6), _hairClay);
          }
        }
        return false;
    }
    return true;
  }

  void _hats(List<_Op> to) {
    const x = _x0, y = _y0;
    final r = _h.rx, t = _h.top;
    final extras = look.extras;
    if (extras.contains(Extra.headband)) _line(to, svgPath('M${x - r + 2},${t + 11} Q$x,${t + 4} ${x + r - 2},${t + 11}'), ClothColors.coral, 3.2);
    if (extras.contains(Extra.cap)) {
      final color = look.cloth == ClothColors.navy ? ClothColors.charcoal : ClothColors.navy;
      _fill(
        to,
        svgPath('M${x - r - 1},${t + 12} C${x - r},$t ${x - 10},${t - 6} $x,${t - 6} C${x + 10},${t - 6} ${x + r},$t ${x + r + 1},${t + 12}Z'),
        _Clay(color, 0.18, -0.3),
        2.6,
      );
      _fill(
        to,
        svgPath('M${x - r - 1},${t + 12} H${x + r + 12} q3,0 2,3 Q${x + 10},${t + 13} ${x - r - 1},${t + 12}Z'),
        _Clay(shade(color, -0.2), 0.14, -0.28),
      );
    }
    if (extras.contains(Extra.beanie)) {
      _fill(
        to,
        svgPath(
          'M${x - r - 2},${t + 14} C${x - r - 2},${t - 2} ${x - 10},${t - 9} $x,${t - 9} C${x + 10},${t - 9} ${x + r + 2},${t - 2} ${x + r + 2},${t + 14}Z',
        ),
        _accentClay,
        2.6,
      );
      _fill(to, _round(x - r - 3, t + 9, r * 2 + 6, 6, 3), _Clay(shade(look.accent, -0.12), 0.14, -0.28));
    }
    if (extras.contains(Extra.headphones)) {
      final cups = _Clay(_charcoal, 0.2, -0.3);
      _line(to, svgPath('M${x - r - 2},${y + 2} C${x - r - 2},${t - 6} ${x + r + 2},${t - 6} ${x + r + 2},${y + 2}'), _charcoal, 2.4);
      _fill(to, _round(x - r - 4.5, y - 2.5, 7, 9.5, 3), cups, 1.6);
      _fill(to, _round(x + r - 2.5, y - 2.5, 7, 9.5, 3), cups, 1.6);
    }
  }

  void _ears() {
    if (look.hair == HairStyle.headscarf) return;
    const gold = Color(0xFFE6B35A);
    for (final side in const [-1.0, 1.0]) {
      final cx = _x0 + side * (_h.rx + 1);
      _fill(_under, _oval(cx, _y0 + 2, 3.6, 4.8), _skinClay, 2.2);
      if (!flat) _plain(_under, _oval(cx, _y0 + 2.5, 1.7, 2.8), _soft, 0.45);
      if (look.earrings == Earrings.studs) {
        _fill(_under, _oval(cx, _y0 + 5.8, 1.3, 1.3), _Clay(gold, 0.2, -0.3));
      } else if (look.earrings == Earrings.hoops) {
        _line(_under, _oval(cx, _y0 + 9.2, 2.7, 2.7), gold, 1.4);
      }
    }
  }

  void _faceDetails() {
    if (flat) {
      final b = _h.bottom;
      _plain(_under, svgPath('M${_x0 - 12},${b - 6} Q$_x0,${b + 2} ${_x0 + 12},${b - 6} Q$_x0,${b - 3} ${_x0 - 12},${b - 6}Z'), _soft, 0.22);
      return;
    }
    if (look.freckles) {
      for (final (dx, dy) in const [(-13.0, 7.0), (-10.5, 9.0), (-14.5, 10.0), (13.0, 7.0), (10.5, 9.0), (14.5, 10.0)]) {
        _plain(_under, _oval(_x0 + dx, _y0 + dy, 0.55, 0.55), _soft, 0.5);
      }
    }
    if (look.age == AgeBand.elder) {
      _line(_under, svgPath('M${_x0 - 15},${_y0 + 6} q1,3 3,4 M${_x0 + 15},${_y0 + 6} q-1,3 -3,4'), _soft, 1, 0.55);
      _line(_under, svgPath('M${_x0 - 8},${_y0 + 14} q-2,3 -1,6 M${_x0 + 8},${_y0 + 14} q2,3 1,6'), _soft, 0.9, 0.45);
    }
  }

  void _nose() {
    if (flat) {
      _line(_under, svgPath('M${_x0 - 1},${_y0 + 5} q-2,5 1.5,6'), _soft, 1.4);
      return;
    }
    const ny = _y0 + 9.3;
    _plain(_under, _oval(_x0, ny + 2.1, 2.8, 1.1), _soft, 0.35);
    _fill(_under, _oval(_x0, ny, 3.2, 2.7), _skinClay);
    _plain(_under, _oval(_x0 - 1.2, ny - 1.1, 0.9, 0.9), _white, 0.45);
  }

  /// A beard lies under the mouth (an open mouth shows over it); a moustache lies over the upper lip.
  void _facialHair() {
    const x = _x0, y = _y0, my = _mouthY;
    final r = _h.rx, b = _h.bottom;
    switch (look.facialHair) {
      case FacialHair.none:
        break;
      case FacialHair.stubble:
        _plain(_under, svgPath('M${x - 14},${y + 8} Q$x,${b + 2} ${x + 14},${y + 8} Q$x,${y + 20} ${x - 14},${y + 8}Z'), look.hairColor, 0.18);
      case FacialHair.beard:
        _fill(
          _under,
          svgPath(
            'M${x - r + 1},${y + 2} C${x - r},${y + 20} ${x - 10},${b + 4} $x,${b + 4} C${x + 10},${b + 4} ${x + r},${y + 20} ${x + r - 1},${y + 2} '
            'C${x + r - 4},${y + 12} ${x + 8},${y + 10} $x,${y + 20} C${x - 8},${y + 10} ${x - r + 4},${y + 12} ${x - r + 1},${y + 2}Z',
          ),
          _hairClay,
          2,
        );
      case FacialHair.moustache:
        final path = svgPath(
          'M${x - 7},${my - 2.5} Q${x - 3},${my - 6} $x,${my - 3} Q${x + 3},${my - 6} ${x + 7},${my - 2.5} Q$x,${my - 1} ${x - 7},${my - 2.5}Z',
        );
        _over.add(_Op(path, _clay(path.getBounds(), _hairClay)));
      case FacialHair.goatee:
        final path = svgPath('M${x - 5},${my + 5} Q$x,${b + 3} ${x + 5},${my + 5} Q$x,${my + 7.5} ${x - 5},${my + 5}Z');
        _under.add(_Op(path, _clay(path.getBounds(), _hairClay)));
        _line(_over, svgPath('M${x - 6},${my - 2.5} Q$x,${my - 5} ${x + 6},${my - 2.5}'), look.hairColor, 1.8);
    }
  }

  void _glasses(List<_Op> to) {
    final w = flat ? 1.4 : 1.5;
    Path lens(double cx) => look.glasses == Glasses.round ? _oval(cx, _eyeY, 6.4, 6.4) : _round(cx - 6.4, _eyeY - 4.8, 12.8, 9.6, 2.5);
    if (look.glasses == Glasses.none) return;
    for (final cx in const [_x0 - _eyeDx, _x0 + _eyeDx]) {
      if (!flat) _plain(to, lens(cx), _white, 0.08);
      _line(to, lens(cx), _frame, w);
    }
    final bridge = _eyeY - (look.glasses == Glasses.round ? 0.5 : 1);
    _line(to, svgPath('M${_x0 - 3},$bridge H${_x0 + 3}'), _frame, w - 0.2);
  }

  /* ---- drawing ---- */

  static void _drawOps(Canvas canvas, List<_Op> ops) {
    for (final op in ops) {
      canvas.drawPath(op.path, op.paint);
      final rim = op.rim;
      if (rim != null) {
        canvas.save();
        canvas.clipPath(op.path);
        canvas.drawPath(op.path, rim);
        canvas.restore();
      }
    }
  }

  /// Paints the portrait in its 120 × 120 space.
  void paint(Canvas canvas, ClayPose pose) {
    final disc = _oval(60, 60, 56, 56);
    canvas.drawPath(disc, _disc);
    canvas.save();
    canvas.clipPath(disc);
    // Closer than the roster's bust: these faces are shown small, so the head fills the disc.
    canvas.translate(_x0, 56);
    canvas.scale(_zoom);
    canvas.translate(-_x0, -56);
    canvas.translate(0, -pose.lift);
    if (pose.squash != 0) {
      canvas.translate(_x0, 116);
      canvas.scale(1 + 0.05 * pose.squash, 1 - 0.07 * pose.squash);
      canvas.translate(-_x0, -116);
    }

    canvas.save();
    canvas.translate(_x0, -_neckRise);
    canvas.scale(_shoulders, 1);
    canvas.translate(-_x0, 0);
    _drawOps(canvas, _torso);
    canvas.restore();

    canvas.save();
    canvas.translate(_x0, _pivotY);
    canvas.rotate(pose.tilt * math.pi / 180);
    canvas.scale(_headScale);
    canvas.translate(-_x0, -_pivotY);
    _drawOps(canvas, _under);
    _features(canvas, pose);
    _drawOps(canvas, _over);
    canvas.restore();

    if (pose.wave > 0.01) _hand(canvas, pose);
    canvas.restore();
  }

  void _features(Canvas canvas, ClayPose pose) {
    if (!flat && pose.blush > 0.01) {
      for (final side in const [-1.0, 1.0]) {
        final box = Rect.fromCenter(center: Offset(_x0 + side * 13, _y0 + 8.5), width: 12, height: 7);
        const blush = Color(0xFFF08A7A);
        canvas.drawOval(
          box,
          Paint()
            ..shader = ui.Gradient.radial(
              const Offset(0.5, 0.5),
              0.5,
              [blush.withValues(alpha: 0.5 * pose.blush.clamp(0.0, 1.0)), blush.withValues(alpha: 0)],
              null,
              TileMode.clamp,
              _boxMatrix(box),
            ),
        );
      }
    }
    _eye(canvas, pose, _x0 - _eyeDx, pose.eyeOpen);
    _eye(canvas, pose, _x0 + _eyeDx, pose.eyeOpen * (1 - pose.wink.clamp(0.0, 1.0)));
    _browsOf(canvas, pose);
    _mouth(canvas, pose);
  }

  void _eye(Canvas canvas, ClayPose pose, double cx, double open) {
    final es = _eyeScale;
    const ey = _eyeY;
    final gaze = Offset(pose.gaze.dx.clamp(-1.8, 1.8), pose.gaze.dy.clamp(-1.4, 1.4));
    final smiling = pose.happy > 0.5;
    if (smiling) {
      canvas.drawPath(svgPath('M${cx - 4.6 * es},${ey + 0.6} Q$cx,${ey - 4.6 * es} ${cx + 4.6 * es},${ey + 0.6}'), _strokeOf(_ink, flat ? 1.8 : 1.6));
      if (!flat) canvas.drawPath(svgPath('M${cx - 3},${ey + 2.6} Q$cx,${ey + 3.6} ${cx + 3},${ey + 2.6}'), _strokeOf(_soft, 0.9, 0.5));
      return;
    }
    if (open < 0.16) {
      // Shut: the lashes, resting.
      canvas.drawPath(svgPath('M${cx - 4.8 * es},${ey + 0.2} Q$cx,${ey + 2.6} ${cx + 4.8 * es},${ey + 0.2}'), _strokeOf(_ink, flat ? 1.8 : 1.4, 0.9));
      return;
    }
    if (flat) {
      final r = (open > 1.1 ? 2.2 : 1.9) * es;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + gaze.dx * 0.6, ey + gaze.dy * 0.6), width: r * 2, height: r * 2 * open.clamp(0.3, 1.0)),
        Paint()..color = _ink,
      );
      return;
    }
    final wide = ((open - 1) / 0.25).clamp(0.0, 1.0);
    final rx = (5.1 + 0.3 * wide) * es;
    final ry = (4.2 + 1.0 * wide) * es;
    final socket = Rect.fromCenter(center: Offset(cx, ey), width: rx * 2, height: ry * 2);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, ey + 0.6), width: 12 * es, height: (ry + 0.8) * 2), Paint()..color = _soft.withValues(alpha: 0.2));
    // The lid comes down from the top; the lower lid stays.
    final lidY = ey - ry + (1 - open.clamp(0.0, 1.0)) * ry * 2;
    canvas.save();
    canvas.clipPath(Path()..addOval(socket));
    canvas.drawRect(socket, Paint()..color = const Color(0xFFF7F1EC));
    canvas.drawRect(Rect.fromLTRB(socket.left, socket.bottom - ry * 0.5, socket.right, socket.bottom), Paint()..color = const Color(0x14806A5A));
    final gx = cx + gaze.dx, gy = ey + gaze.dy;
    final irisBox = Rect.fromCircle(center: Offset(gx, gy), radius: (2.9 - 0.2 * wide) * es);
    canvas.drawOval(
      irisBox,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(0.36, 0.3),
          0.8,
          [shade(look.eye, 0.3), look.eye, shade(look.eye, -0.55)],
          const [0, 0.52, 1],
          TileMode.clamp,
          _boxMatrix(irisBox),
        ),
    );
    canvas.drawCircle(Offset(gx, gy), 1.5 * es, Paint()..color = _pupil);
    canvas.drawCircle(Offset(gx - 1.1, gy - 1.2), 0.95, Paint()..color = _white);
    canvas.drawCircle(Offset(gx + 1, gy + 1.1), 0.45, Paint()..color = _white.withValues(alpha: 0.75));
    if (open < 0.97) canvas.drawRect(Rect.fromLTRB(socket.left - 1, socket.top - 1, socket.right + 1, lidY), Paint()..color = _lid);
    canvas.restore();
    if (open >= 0.97) {
      canvas.drawPath(svgPath('M${cx - 5.2 * es},${ey - 0.4} Q$cx,${ey - 2 * ry - 0.2} ${cx + 5.2 * es},${ey - 0.4}'), _strokeOf(_ink, 1.25, 0.85));
      canvas.drawPath(
        svgPath('M${cx - 4.2 * es},${ey - 3.6 * es - wide} Q$cx,${ey - 6.8 * es - wide} ${cx + 4.2 * es},${ey - 3.6 * es - wide}'),
        _strokeOf(_soft, 0.95, 0.4),
      );
    } else {
      final dy = (lidY - ey) / ry;
      final half = rx * math.sqrt((1 - dy * dy).clamp(0.0, 1.0)) + 0.3;
      canvas.drawPath(svgPath('M${cx - half},$lidY Q$cx,${lidY - 1.4 * open} ${cx + half},$lidY'), _strokeOf(_ink, 1.3, 0.85));
    }
  }

  void _browsOf(Canvas canvas, ClayPose pose) {
    const browY = _eyeY - 7.6;
    final paint = _strokeOf(_brow, flat ? 1.8 : 2.3);
    final left = pose.browLeft, right = pose.browRight;
    // A raised brow arches a little more at its inner end; a lowered one comes down there (a frown).
    double inner(double lift) => lift >= 0 ? lift * 0.2 : lift * 1.2;
    canvas.drawPath(
      svgPath(
        'M${_x0 - _eyeDx - 4.6},${browY - left} Q${_x0 - _eyeDx},${browY - left - 2.4 - inner(left)} ${_x0 - _eyeDx + 4.6},${browY - left - inner(left)}',
      ),
      paint,
    );
    canvas.drawPath(
      svgPath(
        'M${_x0 + _eyeDx - 4.6},${browY - right - inner(right)} Q${_x0 + _eyeDx},${browY - right - 2.4 - inner(right)} ${_x0 + _eyeDx + 4.6},${browY - right}',
      ),
      paint,
    );
  }

  void _mouth(Canvas canvas, ClayPose pose) {
    const x = _x0, my = _mouthY;
    final smile = pose.smile.clamp(-0.5, 1.0);
    final open = pose.open.clamp(0.0, 1.0);
    final half = 5.4 + 1.9 * smile - 1.6 * open * (1 - smile.clamp(0.0, 1.0));
    final corner = my - 0.7 * smile;
    final sag = my + 5.8 * smile + 0.3;
    if (open < 0.06) {
      canvas.drawPath(svgPath('M${x - half},$corner Q$x,$sag ${x + half},$corner'), _strokeOf(_lip, flat ? 1.6 : 1.75));
      if (flat) return;
      if (smile > 0.75) {
        canvas.drawPath(svgPath('M${x - 4.5},${my + 0.7} Q$x,${my + 3.5} ${x + 4.5},${my + 0.7}Z'), Paint()..color = _teeth.withValues(alpha: 0.9));
      }
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, my + 2.2 + 1.6 * smile.clamp(0.0, 1.0)), width: 7.6, height: 2.6),
        Paint()..color = _lip.withValues(alpha: 0.4),
      );
      return;
    }
    final top = my - 2.4 * open + 1.4 * smile;
    final bottom = sag + 9 * open;
    final shape = svgPath('M${x - half},$corner Q$x,$top ${x + half},$corner Q$x,$bottom ${x - half},$corner Z');
    canvas.drawPath(shape, Paint()..color = _mouthDark);
    if (flat) return;
    canvas.save();
    canvas.clipPath(shape);
    final upper = (corner + top) / 2;
    final lower = (corner + bottom) / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(x - half + 1.2, upper - 2, x + half - 1.2, upper + 1.1 + 0.9 * open), const Radius.circular(0.8)),
      Paint()..color = _teeth,
    );
    canvas.drawOval(Rect.fromCenter(center: Offset(x, lower - 0.4), width: 5.6 + 2 * open, height: 3 + 1.6 * open), Paint()..color = _tongue);
    canvas.restore();
    canvas.drawPath(shape, _strokeOf(_lip, 0.9, 0.9));
  }

  /// The hand that comes up to wave, from the lower right.
  void _hand(Canvas canvas, ClayPose pose) {
    const px = 96.0, py = 74.0;
    final up = Curves.easeOut.transform(pose.wave.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(0, (1 - up) * 62);
    canvas.translate(px - 4, py + 26);
    canvas.rotate(pose.waveSwing * math.pi / 180);
    canvas.translate(-(px - 4), -(py + 26));
    // The forearm, out of its sleeve.
    canvas.drawPath(svgPath('M${px - 4},${py + 34} Q${px - 6},${py + 12} ${px - 1.5},${py + 2}'), _strokeOf(shade(_skin, -0.1), 6));
    canvas.drawPath(svgPath('M${px - 4},${py + 36} Q${px - 5},${py + 28} ${px - 4.6},${py + 20}'), _strokeOf(look.cloth, 9.5));
    final ops = <_Op>[];
    _fill(ops, _round(px - 7, py - 8, 13, 14, 5), _skinClay, 2);
    for (final (dx, top, length) in const [(-7.0, -16.0, 10.0), (-3.5, -18.0, 12.0), (0.0, -17.0, 11.0), (3.5, -14.0, 8.0)]) {
      _fill(ops, _round(px + dx, py + top, 3, length, 1.5), _skinClay);
    }
    _drawOps(canvas, ops);
    // The thumb, held out.
    canvas.translate(px - 9, py - 3);
    canvas.rotate(-30 * math.pi / 180);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-2, -1, 5, 3), const Radius.circular(1.5)), Paint()..color = _skin);
    canvas.restore();
  }
}

/// Paints a [ClayRig] in a [ClayPose], the disc filling the box.
class ClayPainter extends CustomPainter {
  ClayPainter({required this.rig, required this.pose});

  final ClayRig rig;
  final ClayPose pose;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !size.isFinite) return;
    final side = size.shortestSide;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(side / 112);
    canvas.translate(-60, -60);
    rig.paint(canvas, pose);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ClayPainter old) => old.rig != rig || old.pose != pose;
}
