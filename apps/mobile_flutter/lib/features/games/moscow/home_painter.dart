part of 'street.dart';

/// Native and low-end fallback. Uses the same world metres, collisions,
/// camera heading and saved poses as the WebGL room.
extension _HomePainter on _Frame {
  static const _wood = 0x864630, _white = 0xffedcf, _door = 0x147e76;

  void entrance(StreetShop shop, Offset axis, Offset center) {
    final home = shop == StreetShop.home;
    final point = shop.pos;
    final tint = home ? _door : 0x77355e;
    box(Rect.fromCenter(center: point, width: .45, height: 3.2), 0, 3.4, home ? 0xf6cb8d : tint);
    if (home) {
      box(Rect.fromCenter(center: center, width: .23, height: 1.64), 0, 2.48, tint);
      _post(center + axis * .55 + const Offset(-.17, 0), .068, 1.09, 1.21, _Frame.gold);
    } else {
      box(Rect.fromCenter(center: center, width: 1.1, height: 2.65), .08, .58, 0xd57146);
      box(Rect.fromCenter(center: point, width: .56, height: 2.65), .48, 1.14, 0xb86332);
    }
    flush();
    sign(canvas, camera, center - axis * 1.25, center + axis * 1.25, 3.17, .53, world.sign(shop.sign), _white);
  }

  void paintHome(HomeLayout room) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xffc9bedb), BlendMode.srcOver);
    int color(Fixture f) => room.color(f).toARGB32() & 0xffffff;
    plane(color(Fixture.floor), HomeLayout.floor, 0);
    for (int j = -7; j < 8; j++) {
      plane(0xc08156, Rect.fromLTWH(-4.4, j * .5, 8.8, .015), 0);
    }
    if (room.pieces[Fixture.carpet] case final rug?) {
      final r = rug.bounds(Fixture.carpet);
      plane(color(Fixture.carpet), r, .015);
      plane(_white, r.deflate(.09), .016);
      plane(color(Fixture.carpet), r.deflate(.14), .017);
    }
    final wall = color(Fixture.walls);
    final visible = [eyeZ < 4, eyeX > -4.4, eyeZ > -4, eyeX < 4.4];
    for (final (i, show) in visible.indexed) {
      if (!show) continue;
      final center = const [Offset(0, 4), Offset(-4.4, 0), Offset(0, -4), Offset(4.4, 0)][i];
      final half = i.isEven ? const Offset(4.4, 0) : const Offset(0, 4);
      face(wall, center - half, 5, center + half, 0);
      for (final h in [.12, .86, 3.38]) {
        face(_white, center - half, h, center + half, h - .07);
      }
    }
    if (visible[0]) {
      face(_wood, const Offset(-1.76, 4), 3.1, const Offset(1.76, 4), .91);
      face(world.lighting == 2 ? 0x384074 : 0x78cbed, const Offset(-1.65, 4), 3, const Offset(1.65, 4), 1);
      for (int j = -4; j <= 4; j++) {
        final x = j * .36;
        face(0x4e5188, Offset(x - .15, 4), 1.37 + j.abs() * .16, Offset(x + .15, 4), 1);
        face(0xffde8c, Offset(x - .07, 4), 1.25, Offset(x + .07, 4), 1.13);
      }
      face(_white, const Offset(-.04, 4), 3, const Offset(.04, 4), 1);
      for (final d in [-1.0, 1.0]) {
        face(color(Fixture.sofa), Offset(2 * d, 4), 3.22, Offset(room.curtains ? 0 : 1.48 * d, 4), .44);
      }
    }
    if (visible[2]) face(_door, const Offset(-.91, -4), 2.6, const Offset(.91, -4), 0);
    for (final e in room.pieces.entries) {
      final f = e.key, p = e.value;
      final r = p.bounds(f), c = color(f);
      if (f == Fixture.carpet) continue;
      if (f == Fixture.art) {
        if (visible[p.turns]) box(r, 1.71, 2.68, c);
        continue;
      }
      item(p.center, r.longestSide / 2, () {
        final dir = const [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)][p.turns];
        Rect across(double back, double depth) =>
            Rect.fromCenter(center: p.center - dir * back, width: p.turns.isEven ? r.width : depth, height: p.turns.isEven ? depth : r.height);
        switch (f) {
          case Fixture.sofa:
            box(r, .08, .57, c);
            box(across(.43, .22), .54, 1.13, c);
          case Fixture.bed:
            box(r, .05, .54, _wood);
            box(r, .54, .78, c);
            box(across(.84, .52), .78, .92, _white);
            box(across(1.2, .18), .76, 1.23, _wood);
          case Fixture.lamp:
            _post(p.center, .06, 0, 1.89, _wood);
            box(r, 1.71, 2.2, c, lid: room.lit ? _white : c);
          case Fixture.plants:
            box(r.deflate(.16), 0, .45, _wood);
            box(r, .44, 1.05, 0x39905e);
            if (room.watered) box(r.deflate(.18), 1.05, 1.23, c);
          case Fixture.table:
            box(r.deflate(.21), 0, .55, c);
            box(r, .54, .66, c);
            if (room.tea) _post(p.center, .12, .66, .86, _white);
          case Fixture.books:
            box(r, 0, 1.89, c);
            for (final h in [.6, 1.2, 1.8]) {
              box(r.shift(dir * .04), h - .31, h, h == 1.2 ? _door : _wood);
              box(r.inflate(.04), h, h + .05, c);
            }
            if (room.openBook) box(across(0, .42).deflate(.09), 1.9, 1.99, _white);
          default:
            break;
        }
        flush();
      }, obstructs: f == Fixture.books || f == Fixture.lamp);
    }
    flush();
    final seat = room.pieces[world.resting];
    if (seat == null) item(world.player.pos, .52, () => _human(null, world.player));
    objects.sort((a, b) => b.z.compareTo(a.z));
    for (final o in objects) {
      o.draw();
    }
    if (seat != null) {
      final bed = world.resting == Fixture.bed;
      final p = seat.center - Offset(camera.sin, camera.cos) * (bed ? .95 : .27);
      final k = camera.focal / camera.depth(p);
      final foot = camera.point(p, bed ? .89 : 0);
      canvas.save();
      canvas.translate(foot.dx, foot.dy);
      canvas.scale(k, bed ? k * .56 : k);
      cast.human(null, seated: !bed, tilt: .31);
      canvas.restore();
    }
    if (!room.lit) canvas.drawColor(const Color(0x81152653), BlendMode.srcOver);
    canvas.restore();
  }
}
