import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'neighborhood.dart';
import 'preferences.dart';

Color shade(Color color, double value) => Color.lerp(color, value > 0 ? Colors.white : const Color(0xff210e28), value.abs())!;

/// Joint positions in a character's local space, rotated around its vertical
/// axis. Round parts are analytic ellipsoids, with the far limbs drawn first.
class Cast {
  Cast(this.canvas, this.look);
  final Canvas canvas;
  final Look look;
  final _ink = Paint();
  static const brown = Color(0xff462331), blue = Color(0xff344877), cream = Color(0xfffff4df);
  void oval(double x, double y, double rx, double ry, Color c, {bool lit = true}) {
    final r = Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2);
    _ink.color = c;
    if (lit) {
      _ink.shader = RadialGradient(
        center: const Alignment(-.35, -.45),
        radius: .86,
        colors: [shade(c, .15), c, shade(c, -.27)],
        stops: const [0, .54, 1],
      ).createShader(r);
    }
    canvas.drawOval(r, _ink);
    _ink.shader = null;
  }

  void line(Offset a, Offset b, double w, Color c) {
    canvas.drawLine(
      a,
      b,
      _ink
        ..color = c
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round,
    );
  }

  void rounded(double x, double y, double width, double height, double radius, Color c) {
    final rect = Rect.fromCenter(center: Offset(x, y), width: width, height: height);
    _ink.shader = LinearGradient(colors: [shade(c, -.08), shade(c, .09), c, shade(c, -.25)], stops: const [0, .24, .56, 1]).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), _ink);
    _ink.shader = null;
  }

  void human(
    Neighbor? npc, {
    double angle = math.pi,
    double stride = 0,
    double time = 0,
    bool seated = false,
    bool confused = false,
    bool talking = false,
    double tilt = 0,
  }) {
    final me = npc == null, dima = npc == Neighbor.dima, olga = npc == Neighbor.olga, val = npc == Neighbor.valentina;
    final skin = me
        ? tones[look.skin]
        : dima
        ? tones[1]
        : olga
        ? tones[0]
        : val
        ? const Color(0xfff2b182)
        : tones[npc.slot % tones.length];
    final coat = me
        ? jackets[look.jacket]
        : olga
        ? const Color(0xff167579)
        : val
        ? const Color(0xff8c286a)
        : dima
        ? cream
        : npc == Neighbor.dmitri
        ? const Color(0xff253667)
        : jackets[(npc.slot * 7) % jackets.length];
    final hair = me
        ? hairColors[look.color]
        : olga
        ? const Color(0xffac411b)
        : val
        ? const Color(0xffbcb5b8)
        : npc == Neighbor.dmitri
        ? const Color(0xff51261a)
        : hairColors[npc.slot % 6];
    final glasses = val || me && look.glasses;
    final female = me && look.sex == AvatarSex.female;
    final male = me && look.sex == AvatarSex.male;
    final varsity = me && look.outfit == Outfit.varsity;
    final overcoat = me && look.outfit == Outfit.coat;
    final bag = me && look.backpack;
    final shaved = me && look.hair == 5;
    final bobCut = me && look.hair == 2;
    final braids = me && look.hair == 3;
    final apron = val ? const Color(0xffffa416) : const Color(0xff71402a);
    final curls = olga || me && look.hair == 0;
    final hat = me && look.hasHat;
    final bagTint = accessoryColors[look.bag];
    final frameTint = me ? accessoryColors[look.frames] : brown;
    final band = accessoryColors[look.bands];
    final beard = npc == Neighbor.dmitri || me && look.facialHair == FacialHair.beard;
    final style = me ? look.hair : -1;
    final outfit = me ? look.outfit : null;
    final shoeTint = look.shoeColor == null ? coat : accessoryColors[look.shoeColor!];
    final skirt = me && look.bottom == Bottom.skirt;
    final fabric = trousers[look.pants];
    final c = math.cos(angle), s = math.sin(angle);
    final bob = .036 * stride.abs() + .007 * math.sin(3 * time);
    // Positive local z faces away from the camera when angle = 0.
    Offset at(double x, double y, double z) => Offset(x * c + z * s, -y - z * c * tilt + x * s * tilt);
    final near = s >= 0 ? 1.0 : -1.0;
    for (final side in [-near, near]) {
      final swing = side * stride;
      final hip = at(.119 * side, .68 + bob, 0);
      final knee = seated ? at(.124 * side, .65, .33) : at(.124 * side, .406 + .058 * swing.abs(), swing * .135 + .037);
      final foot = seated ? at(.129 * side, .29, .36) : at(.129 * side, .116 + .104 * math.max(0, -swing), swing * .255);
      final pants = me
          ? (skirt ? const Color(0xff262437) : fabric)
          : dima
          ? const Color(0xff3a3031)
          : npc == Neighbor.dmitri
          ? const Color(0xffbf956a)
          : blue;
      line(hip, knee, .192, pants);
      line(knee, foot, .162, pants);
      if (me && look.bottom == Bottom.cargo) {
        final pocket = Offset.lerp(hip, knee, .7)!;
        rounded(pocket.dx + side * c * .06, pocket.dy, .135, .142, .02, shade(pants, -.14));
        rounded(pocket.dx + side * c * .06, pocket.dy - .047, .141, .034, .01, shade(pants, .08));
      } else if (me && look.bottom == Bottom.joggers) {
        final edge = Offset(side * c * .078, 0);
        line(hip + edge, knee + edge, .021, cream);
        line(knee + edge, foot + edge, .018, cream);
      }
      if (me && look.shoes == Footwear.boots) {
        final top = Offset.lerp(foot, knee, .5)!;
        line(foot, top, .19, shoeTint);
        rounded(top.dx, top.dy, .211, .058, .022, shade(shoeTint, -.19));
      }
      final shoe = foot + Offset(.046 * s, 0);
      rounded(
        shoe.dx,
        shoe.dy + .048,
        .204 + .094 * s.abs(),
        .1,
        .044,
        me && look.shoes != Footwear.sneakers
            ? brown
            : me || npc == Neighbor.dmitri
            ? cream
            : brown,
      );
      rounded(
        shoe.dx,
        shoe.dy,
        .194 + .094 * s.abs(),
        .136,
        .064,
        me
            ? shade(shoeTint, .09)
            : npc == Neighbor.dmitri
            ? cream
            : const Color(0xff5c3326),
      );
      if (me && look.shoes == Footwear.sneakers) line(Offset(shoe.dx - .062, shoe.dy + .011), Offset(shoe.dx + .062, shoe.dy + .011), .025, cream);
    }
    canvas.save();
    canvas.translate(0, -bob);
    void arm(double side) {
      final z = -side * stride * .23 + (val || dima ? 0.12 : .02);
      final x =
          side *
          (val
              ? .36
              : male
              ? .336
              : female
              ? .281
              : .306);
      final a = at(side * .212, 1.112, 0), b = at(x, .891, z * .55), h = at(x, .68 + z.abs() * .42, z + .052);
      final sleeve = varsity ? cream : coat;
      line(a, b, .175, shade(sleeve, -.07));
      final forearm = outfit == Outfit.polo ? skin : sleeve;
      line(b, h, .145, forearm);
      if (outfit == Outfit.knit || outfit == Outfit.polo) {
        line(Offset.lerp(a, b, .57)!, Offset.lerp(a, b, .68)!, .18, cream);
      }
      if (outfit == Outfit.puffer) {
        for (final t in [.2, .6, 1.0]) {
          final puff = Offset.lerp(a, b, t)!;
          oval(puff.dx, puff.dy, .112, .085, sleeve);
        }
      }
      line(h, at(x, .645 + z.abs() * .42, z + .055), .15, outfit == Outfit.polo ? skin : shade(coat, -.21));
      oval(h.dx, h.dy + .079, .065, .082, skin);
    }

    void pack() {
      final p = at(0, .958, -.243);
      final w = .195 + .191 * c.abs();
      rounded(p.dx, p.dy, w, .446, .104, shade(bagTint, -.32));
      rounded(p.dx, p.dy - .016, w, .43, .107, bagTint);
      final x = p.dx - .027 * s;
      if (c > .14) {
        rounded(x, p.dy + .09, w * .85, .16, .06, shade(bagTint, -.13));
        line(Offset(x - .1 * c, p.dy + .058), Offset(x + .1 * c, p.dy + .058), .009, shade(bagTint, -.42));
        final star = Path()..moveTo(x, p.dy - .15);
        for (int i = 1; i < 8; i++) {
          final a = i * math.pi / 4, r = i.isEven ? 0.061 : .021;
          star.lineTo(x + math.sin(a) * r * c, p.dy - .089 - math.cos(a) * r);
        }
        canvas.drawPath(star..close(), _ink..color = cream);
      }
    }

    if (skirt) {
      for (int i = -4; i <= 4; i++) {
        line(Offset(i * .046, -.68), Offset(i * .069, -.454), .095, shade(fabric, i.isEven ? .055 : -.12));
      }
    }
    arm(-near);
    if (bag && c < 0) pack();
    final wide = val
        ? .65
        : male
        ? .587
        : female
        ? .495
        : .536;
    rounded(0, olga ? -.81 : -.897, wide, olga ? 0.805 : .646, .16, coat);
    if (varsity) {
      rounded(0, -.632, wide, .091, .04, coat);
      rounded(0, -.637, wide, .022, .01, cream);
    }
    if (overcoat) {
      rounded(0, -.662, wide + .04, .502, .077, coat);
      rounded(0, -.835, wide + .015, .066, .02, shade(coat, -.3));
    }
    if (outfit == Outfit.puffer) {
      for (int i = 0; i < 4; i++) {
        rounded(0, -1.09 + i * .128, wide + .038, .161, .073, coat);
      }
    }
    if (outfit == Outfit.knit) {
      for (int i = 0; i < 4; i++) {
        rounded(0, -1.063 + i * .115, wide, .048, .02, cream);
      }
    }
    if (olga || val) rounded(0, -.595, wide + .019, .31, .092, coat);
    if (c < 0) {
      final a = at(0, 1.18, .194), b = at(0, .61, .183);
      line(a, b, .012, shade(coat, -.22));
      if (me) {
        if (bag) {
          for (double side in [-1, 1]) {
            line(at(.18 * side, 1.16, .124), at(.215 * side, .81, .138), .047, bagTint);
          }
        }
        if (outfit == Outfit.suit || outfit == Outfit.cardigan || outfit == Outfit.overshirt) {
          final top = at(0, 1.155, .258);
          final end = at(0, outfit == Outfit.overshirt ? .731 : .924, .258);
          line(top, end, .114, cream);
          if (outfit == Outfit.suit) line(top, end, .054, accessoryColors[look.tie]);
          for (final d in [-1.0, 1.0]) {
            line(at(.123 * d, 1.169, .21), at(.036 * d, .929, .246), .055, shade(coat, -.27));
            if (outfit == Outfit.overshirt) {
              final pocket = at(d * .123, 1.01, .229);
              rounded(pocket.dx, pocket.dy, .112, .129, .016, shade(coat, -.14));
              rounded(pocket.dx, pocket.dy - .032, .112, .027, .01, shade(coat, .19));
            }
          }
        } else if (outfit == Outfit.moto) {
          line(at(-.085, 1.151, .231), at(.097, .707, .23), .021, cream);
          for (final d in [-1.0, 1.0]) {
            line(at(d * .15, 1.168, .229), at(d * .052, 1.009, .242), .072, brown);
          }
        } else if (outfit == Outfit.polo) {
          line(a, at(0, .977, .241), .027, cream);
          for (final d in [-1.0, 1.0]) {
            line(at(d * .118, 1.171, .215), at(d * .054, 1.086, .224), .062, cream);
          }
        }
        if (overcoat || varsity || outfit == Outfit.cardigan) {
          for (final dx in overcoat ? [-.083, .083] : [0.0]) {
            for (int row = 0; row < 4; row++) {
              final q = at(dx, 1.064 - row * (overcoat ? .15 : .103), .226);
              oval(q.dx, q.dy, .02, .02, overcoat ? const Color(0xffffbe48) : cream);
            }
          }
        } else {
          line(a, a + const Offset(0, .072), .025, cream);
        }
      } else if (val || dima) {
        for (double side in [-1, 1]) {
          line(at(.148 * side, 1.19, .12), at(.138 * side, .98, .174), .037, apron);
        }
        rounded(a.dx, -.79, wide * (-c) * .87, .51, .045, apron);
        if (val) rounded(a.dx, -.737, .26 * (-c), .149, .045, shade(apron, -.13));
      } else if (olga) {
        line(at(.22, .835, .1), at(-.22, .835, .1), .045, shade(coat, -.32));
        rounded(b.dx, -.835, .064, .056, .009, const Color(0xffe7ae55));
      }
    }
    arm(near);
    oval(0, -1.208, .113, .128, skin);
    if (dima) {
      for (final side in [-1.0, 1.0]) {
        line(at(side * .11, 1.195, .152), at(side * .065, 1.095, .202), .056, shade(cream, -.09));
      }
    } else {
      final collar = overcoat
          ? accessoryColors[look.scarf]
          : varsity || outfit == Outfit.polo
          ? cream
          : olga
          ? const Color(0xffee4636)
          : me
          ? coat
          : val
          ? shade(coat, -.13)
          : const Color(0xff819dc5);
      if (olga) line(at(.12, 1.15, .18), at(.108, .94, .223), .092, collar);
      oval(0, -1.17, .239, .092, collar);
      if (overcoat && c < 0) line(at(.11, 1.19, .193), at(.13, .954, .256), .097, cream);
      if (c > 0 && (!me || outfit == Outfit.hoodie)) oval(-s * .11, -1.091, .235, .145, collar);
    }
    if (bag && c >= 0) pack();
    canvas.translate(0, -1.454);
    if (confused) canvas.rotate(-.132);
    if (val) oval(-s * .16, -.266, .13, .135, hair);
    if (style == 12 || style == 14) {
      final p = at(0, -.184, -.251);
      rounded(p.dx, p.dy, .617, .674, .22, hair);
    }
    if (style == 9) oval(-s * .084, -.09, .369, hat ? .26 : .36, hair);
    if (curls || bobCut) {
      for (int i = 0; i < 9; i++) {
        final a = (i - 4) * math.pi / 8;
        final p = at(.24 * math.sin(a), -.085, -.208 * math.cos(a));
        oval(p.dx, p.dy, .1, olga || bobCut ? 0.16 : .107, hair);
      }
    }
    for (double side in [-1, 1]) {
      final p = at(side * .243, -.017, 0);
      oval(p.dx, p.dy, .055, .069, skin);
    }
    oval(
      0,
      0,
      male
          ? .267
          : female
          ? .242
          : .253,
      .283,
      skin,
    );
    if (male) rounded(0, .13, .433, .28, .12, skin);
    if (c < .1) {
      for (double side in [-1, 1]) {
        if (side * s < -.84 || c > -.08 && side * s < 0) continue;
        final eye = at(.102 * side, .002, .217);
        final x = eye.dx, y = eye.dy;
        final w = (.046 * (-c) + .023 * side * s).clamp(.009, .049);
        if (time > 0 && time % 4.24 < .106) {
          line(Offset(x - w, y), Offset(x + w, y), .012, brown);
        } else {
          oval(x, y, w, .055, Colors.white, lit: false);
          oval(x, y, w * .78, .044, brown);
          oval(x, y - .004, w * .56, .031, const Color(0xff21182b), lit: false);
          oval(x - .009, y - .018, .01, .012, Colors.white, lit: false);
          oval(x + .012, y + .012, .005, .005, cream, lit: false);
        }
        if (female) line(Offset(x + w * side * .77, y - .026), Offset(x + w * side * 1.29, y - .053), .013, brown);
        final cheek = at(.154 * side, -.076, .201);
        oval(cheek.dx, cheek.dy, .052, .022, const Color(0x30e66457), lit: false);
        final dy = confused ? -.021 * side : 0.0;
        line(
          Offset(x - w * .9, y - .08 + dy),
          Offset(x + w * .9, y - .08 + dy + .008 * side),
          male
              ? .031
              : female
              ? .014
              : .019,
          shade(hair, -.35),
        );
        if (glasses) {
          canvas.drawOval(
            Rect.fromCenter(center: eye, width: w * 3.26, height: .145),
            _ink
              ..color = frameTint
              ..style = PaintingStyle.stroke
              ..strokeWidth = .013,
          );
          _ink.style = PaintingStyle.fill;
        }
      }
      if (glasses) line(at(-.03, 0, .236), at(.03, 0, .236), .012, frameTint);
      final m = at(0, -.116, .22);
      if (beard) oval(m.dx, m.dy + .03, .195, .149, hair);
      final lip = .075 * c.abs();
      final lipColor = beard ? cream : brown;
      if (talking) {
        oval(m.dx, m.dy, lip, .025 + .022 * math.sin(time * 17), brown, lit: false);
      } else {
        final mouth = Path()
          ..moveTo(m.dx - lip, m.dy)
          ..quadraticBezierTo(m.dx, m.dy + (confused ? -.021 : .079), m.dx + lip, m.dy);
        canvas.drawPath(
          mouth,
          _ink
            ..color = lipColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = .014,
        );
        _ink.style = PaintingStyle.fill;
      }
      if (me && look.facialHair != FacialHair.none) {
        for (final d in [-1.0, 1.0]) {
          line(m + Offset(d * .012, -.028), m + Offset(d * .087, -.009), .038, hair);
        }
      }
      final nose = at(0, -.058, .254);
      oval(nose.dx, nose.dy, .032, .026, shade(skin, -.05));
    }
    // Back of the head and a crown of curls. Only the near locks overlap the face.
    if (shaved || style == 6 || style == 15) {
      if (c >= 0) oval(-s * .06, -.042, .253, .223, hair);
      oval(0, -.175, .223, .117, hair);
    } else {
      if (c >= 0) oval(-s * .095, -.025, .265, .275, hair);
      for (int j = 0; j < 11; j++) {
        final a = j * math.pi / 10 + math.pi / 2;
        final q = at(.247 * math.sin(a), .003, .223 * math.cos(a));
        if (c >= 0 || -math.cos(a) * c + math.sin(a) * s > .04) oval(q.dx, q.dy, curls ? 0.094 : .04, curls ? 0.114 : .10, hair);
      }
      if (!curls) {
        for (final side in [-1, 1]) {
          oval(side * .222, -.114, .045, .094, hair);
        }
      }
      oval(0, -.212, .251, .096, hair);
      if (!hat && style < 6) {
        for (int j = 0; j < 5; j++) {
          oval((j - 2) * .084, -.235 - .033 * math.sin(j * 1.21), .093, .084, hair);
        }
      }
      if (bobCut) {
        for (final side in [-1, 1]) {
          final p = at(.241 * side, -.071, -.013);
          oval(p.dx, p.dy, .078, .18, hair);
        }
      }
      if (braids) {
        for (final side in [-1.0, 1.0]) {
          if (side * s < -.75) continue;
          for (int j = 0; j < 6; j++) {
            final p = at((.24 + .011 * j) * side, .012 - .071 * j, -.067);
            oval(p.dx, p.dy, .068 - .005 * j, .063, j == 4 ? band : hair);
          }
        }
      }
      if (me && look.hair == 4 && c > -.5) {
        final tail = at(0, -.186, -.294);
        oval(tail.dx, tail.dy, .13, .197, hair);
        oval(tail.dx, tail.dy - .146, .084, .04, band);
      }
    }
    if (style >= 6) {
      if (style == 6) {
        rounded(0, hat ? -.128 : -.216, .47, hat ? .076 : .212, .083, hair);
      } else if (style == 7) {
        line(at(-.176, .117, .131), at(.099, .246, .115), .146, hair);
      } else if (style == 8) {
        final q = at(0, .258, .105);
        oval(q.dx, hat ? -.122 : q.dy, .207, hat ? .042 : .138, hair);
      } else if (style == 9) {
        for (int j = 0; j < 13; j++) {
          final a = j * math.pi / 12;
          if (!hat || j <= 2 || j >= 10) oval(.297 * math.cos(a), -.067 - .262 * math.sin(a), .098, .097, hair);
        }
      } else if (style == 10) {
        for (int i = -4; i <= 4; i++) {
          final x = .061 * i;
          final y = -.116 + i.abs() * .018;
          line(Offset(x * .87, -.205), Offset(x, y), .059, hair);
        }
      } else if (style == 11 || style == 13) {
        for (final d in style == 11 ? [0.0] : [-1.0, 1.0]) {
          final q = at(
            d * .235,
            hat
                ? .011
                : style == 11
                ? .333
                : .238,
            hat ? -.273 : -.14,
          );
          if (d == 0 && c < -.5 && hat) continue;
          oval(q.dx, q.dy + .08, .099, .043, band);
          oval(q.dx, q.dy, .138, .126, hair);
        }
      } else if (style == 12 || style == 14) {
        for (final d in [-1.0, 1.0]) {
          final x = d * .245;
          if (style == 14) {
            rounded(x, .141, .122, .604, .06, hair);
          } else {
            for (int j = 0; j < 5; j++) {
              oval(x + d * (j % 2) * .042, -.075 + j * .113, .089, .128, hair);
            }
          }
        }
        if (style == 14 && !hat && c < 0) rounded(0, -.202, .405, .16, .041, hair);
      } else if (style == 15) {
        for (int i = -3; i <= 3; i++) {
          final q = at(0, .297 - .019 * i * i, .074 * i);
          oval(q.dx, q.dy, .078, .12, hair);
        }
      }
    }
    if (hat) {
      final h = accessoryColors[look.hat];
      oval(0, -.235, .26, .182, h);
      for (int j = -3; j <= 3; j++) {
        final x = j * .059;
        line(Offset(x, -.229), Offset(x * .65, -.377 + .013 * j * j), .009, shade(h, -.09));
      }
      rounded(0, -.216, .561, .108, .049, h);
      oval(0, -.42, .044, .034, h);
    }
    canvas.restore();
  }

  void dog(double angle, double stride) {
    final dx = math.sin(angle), dz = math.cos(angle);
    const gold = Color(0xffe68428);
    for (final i in [-1, 1]) {
      for (final j in [-1, 1]) {
        final x = dx * (i * .16 + j * stride * .068) + j * .085 * dz;
        rounded(x, -.104, .079, .2, .036, gold);
        oval(x, -.04, .054, .046, cream);
      }
    }
    oval(-dx * .271, -.301, .064, .076, cream);
    oval(0, -.232, .15 + .15 * dx.abs(), .156, gold);
    canvas.save();
    canvas.translate(.222 * dx, -.382 - .014 * stride.abs());
    for (final i in [-1, 1]) {
      canvas.drawPath(
        Path()
          ..moveTo(i * .066, -.092)
          ..lineTo(i * .159, -.244)
          ..lineTo(i * .18, -.05)
          ..close(),
        _ink..color = gold,
      );
    }
    oval(0, 0, .174, .161, gold);
    if (dz < .08) {
      oval(.042 * dx, .054, .132, .087, cream);
      oval(.057 * dx, -.006, .027, .124, cream);
      for (final i in [-1, 1]) {
        oval(i * .076 + .026 * dx, -.02, .019, .024, brown);
      }
      oval(.06 * dx, .037, .037, .025, brown);
      oval(.055 * dx, .101, .027, .043, const Color(0xffef7d81));
    }
    canvas.restore();
  }
}

class Portrait extends CustomPainter {
  Portrait(this.look, {this.back = false});
  final Look look;
  final bool back;
  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.height / 2.1, size.width / 1.21);
    canvas.translate(size.width * .5, size.height * .5 + k * .924);
    canvas.scale(k);
    canvas.drawOval(const Rect.fromLTWH(-.35, -.035, .7, .091), Paint()..color = const Color(0x25744528));
    Cast(canvas, look).human(null, angle: back ? 0 : math.pi);
  }

  @override
  bool shouldRepaint(Portrait old) => true;
}
