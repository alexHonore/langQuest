@TestOn('vm')
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';

/// Where the player may walk. The 3D scene and the game each keep their own
/// list of what is solid: the game's list has to stop a body at everything the
/// scene draws, and must never strand anybody behind a wall nobody can see.
///
/// The numbers below come from measuring the scene in `tool/moscow` at body
/// height (0.35 m to 1.45 m), district by district.

/// Everything that adds something solid to a district for a while.
final states = <(String, void Function(Neighborhood))>[
  ('by day', (w) {}),
  ('at night', (w) => w.lighting = 2),
  ('under snow', (w) => w.weather = 2),
  ('with the learner’s stalls', (w) => w.shops = const [3, 3, 3]),
  ('with the premiere poster', (w) => w.poster = 'Последний кадр'),
  (
    'with everything at once',
    (w) =>
        w
          ..lighting = 2
          ..shops = const [1, 2, 3]
          ..poster = 'Последний кадр',
  ),
];

Offset spot((int, int) cell) => Offset(cell.$1 / 10, cell.$2 / 10);

/// Every place a body can stand in the district, on a 10 cm grid.
Set<(int, int)> open(Neighborhood w) => {
  for (int i = (w.west * 10).ceil(); i <= (w.east * 10).floor(); i++)
    for (int j = (w.south * 10).ceil(); j <= (w.north * 10).floor(); j++)
      if (w.canStand(spot((i, j)))) (i, j),
};

/// The part of [free] a body reaches on foot from [start].
Set<(int, int)> walk(Set<(int, int)> free, Offset start) {
  final first = ((start.dx * 10).round(), (start.dy * 10).round());
  final seen = {first}, next = [first];
  while (next.isNotEmpty) {
    final (i, j) = next.removeLast();
    for (final cell in [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)]) {
      if (free.contains(cell) && seen.add(cell)) next.add(cell);
    }
  }
  return seen;
}

bool near(Set<(int, int)> cells, Offset p, double reach) => cells.any((c) => (spot(c) - p).distance < reach);

void main() {
  test('every district is one piece, and everything in it can be walked to', () {
    for (final (name, apply) in states) {
      final w = Neighborhood();
      apply(w);
      for (final z in cityGrid) {
        w.visit(z);
        final where = '${zones[z]} $name';
        expect(w.canStand(w.player.pos), isTrue, reason: 'the first step in $where');
        final free = open(w), reached = walk(free, w.player.pos);
        final lost = free.difference(reached);
        expect(lost, isEmpty, reason: '$where has ${lost.length} places cut off from the rest, such as ${lost.take(3).map(spot).toList()}');

        // Each way out, the door, the counters and the stall.
        final sides = <int>{};
        for (final c in reached) {
          w.player.pos = spot(c);
          if (w.edge case final side?) sides.add(side);
        }
        for (int side = 0; side < 4; side++) {
          if (neighborZone(z, side) != null) expect(sides, contains(side), reason: 'the ${directions[side]} side of $where');
        }
        expect(near(reached, w.door, 2), isTrue, reason: 'the door of ${venues[z]} $name');
        for (final shop in w.shopsHere) {
          expect(near(reached, shop.pos, 1.9), isTrue, reason: '${shop.name} in $where');
        }
        if (z == 1 || z == 6 || z == 0) {
          expect(w.canStand(z == 1 ? const Offset(4.13, 2.2) : const Offset(-4.58, 3.1)), isTrue, reason: 'the stall front in $where');
        }

        // The residents, and the place each mission sends the player to.
        for (final n in w.people.keys.toList()) {
          w.approach(n);
          expect(w.canStand(w.player.pos), isTrue, reason: 'beside ${n.label} in $where');
          expect(w.reachable(n), isTrue, reason: '${n.label} in $where');
        }
        for (final a in adventures.where((a) => a.zone == z)) {
          expect(w.canStand(a.target), isTrue, reason: 'mission ${a.id} sends the player into something in $where: ${a.target}');
          expect(near(reached, a.target, 1.5), isTrue, reason: 'mission ${a.id} in $where');
        }
      }
      w.dispose();
    }
  });

  test('walking into a district arrives on its edge, clear of walls, people and the way back', () {
    for (final (name, apply) in states) {
      final w = Neighborhood();
      apply(w);
      for (final z in cityGrid) {
        for (int side = 0; side < 4; side++) {
          final next = neighborZone(z, side);
          if (next == null) continue;
          // Leave from five places along that side.
          for (final t in [.05, .3, .5, .7, .95]) {
            w.visit(z);
            final along = side.isEven ? w.west + (w.east - w.west) * t : w.south + (w.north - w.south) * t;
            w.player.pos = side.isEven ? Offset(along, side == 0 ? w.north - .2 : w.south + .2) : Offset(side == 1 ? w.east - .2 : w.west + .2, along);
            w.visit(next, edgeFrom: side);
            final p = w.player.pos, where = 'from ${zones[z]} to ${zones[next]} $name ($t along)';
            expect(w.canStand(p), isTrue, reason: where);
            expect(w.edge, isNull, reason: 'the way back is offered straight away $where');
            expect(w.people.values.every((r) => (r.pos - p).distance > .75), isTrue, reason: 'on top of a resident $where');
            // The side arrived on is the one opposite the side left.
            final gap = switch (side) {
              0 => p.dy - w.south,
              1 => p.dx - w.west,
              2 => w.north - p.dy,
              _ => w.east - p.dx,
            };
            expect(gap, lessThan(4.5), reason: 'far from the edge $where: $p');
          }
        }
      }
      w.dispose();
    }
  });

  test('crossing keeps the walker on the same line, and Parc Orbite leads to the metro', () {
    final w = Neighborhood()..visit(1);
    w.player.pos = Offset(3, w.south + .3);
    w.visit(neighborZone(1, 2)!, edgeFrom: 2);
    expect(w.player.pos.dx, closeTo(3, .3));
    expect(w.north - w.player.pos.dy, lessThan(2.5));

    // The way down from the park used to land inside the metro station, and
    // the fallback put the walker in the middle of the district, 20 m south.
    final park = neighborZone(1, 0)!;
    w.visit(park);
    w.player.pos = Offset(0, w.south + .3);
    w.visit(1, edgeFrom: 2);
    expect(w.canStand(w.player.pos), isTrue);
    expect(w.player.pos.dy, greaterThan(17));
    expect(metro.inflate(.3).contains(w.player.pos), isFalse);
    // The view keeps its direction: the walker comes down the street towards it.
    expect(w.yaw, 0);
    expect(w.player.yaw, closeTo(math.pi, 1e-9));
    w.dispose();
  });

  test('leaving a venue puts the player in front of its door', () {
    for (final (name, apply) in states) {
      final w = Neighborhood();
      apply(w);
      for (final z in cityGrid) {
        w.visit(z);
        w.visit(z, interior: true);
        w.visit(z);
        final p = w.player.pos, where = '${venues[z]} $name';
        expect(w.entering, isTrue, reason: where);
        expect(w.canStand(p), isTrue, reason: where);
        expect(w.edge, isNull, reason: where);
        expect(w.people.values.every((r) => (r.pos - p).distance > .75), isTrue, reason: 'on top of a resident outside $where');
      }
      // Arriving by the map still starts in the middle.
      w.visit(3, interior: true);
      w.visit(5);
      expect(w.entering, isFalse);
      w.dispose();
    }

    // Whoever walked in comes back out on the same spot, with the same view.
    final w = Neighborhood()..visit(0);
    w
      ..player.pos = w.door + const Offset(1.2, -1.1)
      ..yaw = .4;
    final spot = w.player.pos;
    w.visit(0, interior: true);
    w.visit(0);
    expect((w.player.pos - spot).distance, lessThan(.01));
    expect(w.yaw, .4);
    // A visit by the map in between forgets the doorstep.
    w.visit(0, interior: true);
    w.visit(2);
    w.visit(2, interior: true);
    w.visit(2);
    expect((w.player.pos - (w.door - const Offset(0, 1.3))).distance, lessThan(.01));
    expect(w.yaw, 0);
    w.dispose();
  });

  test('what the scene draws stops a body, and nothing invisible does', () {
    final w = Neighborhood()..visit(1);
    for (final solid in const [
      Offset(9.56, 8.2), // a birch along the eastern houses
      Offset(9.56, 16.27),
      Offset(-2.243, 5.313), // the planter by the café door
      Offset(-1.68, 8.61),
      Offset(-1.5, 10), // the café's east wall
      Offset(-5, 5.5), // and its front
      Offset(-5.5, 16.8), // both ends of the bench turned towards the path
      Offset(-3.9, 17.1),
    ]) {
      expect(w.canStand(solid), isFalse, reason: '$solid');
    }
    for (final free in const [
      Offset(-4.7, 15.9), // the turned bench used to block a metre north and south of itself
      Offset(-4.7, 18),
      Offset(-3.7, 4.55), // and each table half a metre beyond its chairs
      Offset(-5.8, 1.55),
    ]) {
      expect(w.canStand(free), isTrue, reason: '$free');
    }

    // The tram is parked short of Place Iskra: its corner is free until the
    // learner builds a stall there.
    w.visit(0);
    expect(w.canStand(const Offset(-4.2, 6.4)), isTrue);
    expect(w.canStand(const Offset(-4.6, 5.3)), isTrue);
    w.visit(2);
    expect(w.canStand(const Offset(2.8, 4.8)), isFalse, reason: 'the front of a booth');
    expect(w.canStand(const Offset(2.8, 4.14)), isTrue);

    // Inside, the counter is in front of the host, not behind them.
    for (final z in cityGrid) {
      w.visit(z, interior: true);
      expect(w.canStand(const Offset(0, -1.2)), isFalse, reason: 'the counter of ${venues[z]}');
      expect(w.canStand(const Offset(0, -1.6)), isTrue);
      expect(w.nearest, hosts[z]);
    }
    w.dispose();
  });

  test('the stall, the poster and the ropes are solid only while they are there', () {
    final w = Neighborhood()..visit(0);
    const ropes = [Offset(-.58, 5), Offset(1.68, 6)], poster = Offset(3.18, 5.64), stand = Offset(-5.8, 6.5);
    for (final p in [...ropes, poster, stand]) {
      expect(w.canStand(p), isTrue, reason: '$p by day');
    }
    w.lighting = 2;
    expect(ropes.any(w.canStand), isFalse);
    expect(w.canStand(const Offset(.55, 5)), isTrue, reason: 'the red carpet between the ropes');
    w
      ..lighting = 0
      ..weather = 2;
    expect(ropes.any(w.canStand), isFalse);
    w
      ..weather = 0
      ..poster = 'Последний кадр';
    expect(w.canStand(poster), isFalse);
    expect(ropes.every(w.canStand), isTrue);
    w.shops = const [0, 0, 1];
    expect(w.canStand(stand), isFalse);

    w.visit(6);
    expect(w.canStand(const Offset(-4.6, 6.6)), isTrue, reason: 'no stall has been built in the fair yet');
    w.shops = const [0, 1, 1];
    expect(w.canStand(const Offset(-4.6, 6.6)), isFalse);
    // Zone 1 keeps its market stall whoever runs it.
    w.visit(1);
    expect(w.canStand(const Offset(4, 5.8)), isFalse);
    w.dispose();
  });

  test('a stall built where the player stands lets them walk away', () {
    final w = Neighborhood()..visit(6);
    w.player.pos = const Offset(-4.6, 6.6);
    w.shops = const [0, 1, 0];
    expect(w.canStand(w.player.pos), isFalse);
    w
      ..grab(const Offset(100, 100))
      ..drag(const Offset(100, 200));
    for (int i = 0; i < 30; i++) {
      w.tick(1 / 60);
    }
    w.stop();
    expect(w.canStand(w.player.pos), isTrue);
    expect((w.player.pos - const Offset(-4.6, 6.6)).distance, lessThan(2.5));
    w.dispose();
  });
}
