import 'package:flutter/material.dart';

typedef Finish = ({String label, int price, Color color});

/// Slot names and option positions are part of the existing local save.
enum Fixture {
  sofa('Canapé', 'Диван', Icons.weekend_outlined, [
    (label: 'Lin', price: 0, color: Color(0xffd88b63)),
    (label: 'Velours bleu', price: 95, color: Color(0xff427ace)),
    (label: 'Forêt', price: 135, color: Color(0xff159482)),
    (label: 'Framboise', price: 185, color: Color(0xffbe3e70)),
  ]),
  carpet('Tapis', 'Ковёр', Icons.grid_on_rounded, [
    (label: 'Sans tapis', price: 0, color: Colors.transparent),
    (label: 'Kilim', price: 65, color: Color(0xffce5048)),
    (label: 'Vagues', price: 90, color: Color(0xff2759a2)),
    (label: 'Prairie', price: 120, color: Color(0xff367e68)),
  ]),
  walls('Murs', 'Стены', Icons.format_paint_outlined, [
    (label: 'Vanille', price: 0, color: Color(0xffffe1ac)),
    (label: 'Sauge', price: 70, color: Color(0xff99d3ba)),
    (label: 'Lavande', price: 85, color: Color(0xffc5b6ed)),
    (label: 'Minuit', price: 125, color: Color(0xff405388)),
  ]),
  floor('Sol', 'Пол', Icons.view_week_outlined, [
    (label: 'Chêne', price: 0, color: Color(0xffe2a067)),
    (label: 'Bouleau', price: 90, color: Color(0xfff6d9ab)),
    (label: 'Noyer', price: 135, color: Color(0xff98553e)),
    (label: 'Damier', price: 170, color: Color(0xff469788)),
  ]),
  plants('Plante', 'Растение', Icons.park_outlined, [
    (label: 'Sans plante', price: 0, color: Colors.transparent),
    (label: 'Ficus', price: 40, color: Color(0xff189469)),
    (label: 'Tulipes', price: 55, color: Color(0xffed5c73)),
    (label: 'Citronnier', price: 100, color: Color(0xffeba918)),
  ]),
  bed('Lit', 'Кровать', Icons.bed_outlined, [
    (label: 'Lagon', price: 0, color: Color(0xff309daf)),
    (label: 'Abricot', price: 80, color: Color(0xffff9653)),
    (label: 'Myrtille', price: 125, color: Color(0xff6857bf)),
    (label: 'Cerisier', price: 150, color: Color(0xffda6781)),
  ]),
  table('Table', 'Стол', Icons.table_restaurant_outlined, [
    (label: 'Sans table', price: 0, color: Colors.transparent),
    (label: 'Chêne', price: 85, color: Color(0xffb36139)),
    (label: 'Porcelaine', price: 130, color: Color(0xfff5ebd4)),
    (label: 'Ébène', price: 195, color: Color(0xff493348)),
  ]),
  books('Bibliothèque', 'Книжный шкаф', Icons.shelves, [
    (label: 'Sans étagère', price: 0, color: Colors.transparent),
    (label: 'Pin', price: 115, color: Color(0xffce8b4c)),
    (label: 'Ivoire', price: 180, color: Color(0xfff3e4cb)),
    (label: 'Académie', price: 260, color: Color(0xff7c4135)),
  ]),
  art('Tableau', 'Картина', Icons.landscape_outlined, [
    (label: 'Sans cadre', price: 0, color: Colors.transparent),
    (label: 'Le parc', price: 60, color: Color(0xff68bcad)),
    (label: 'Soleil rose', price: 110, color: Color(0xfff48689)),
    (label: 'Nuit polaire', price: 155, color: Color(0xff574c9b)),
  ]),
  lamp('Lampe', 'Лампа', Icons.light_outlined, [
    (label: 'Ambre', price: 0, color: Color(0xffffb730)),
    (label: 'Jade', price: 45, color: Color(0xff008473)),
    (label: 'Corail', price: 75, color: Color(0xffee6357)),
    (label: 'Prune', price: 105, color: Color(0xff793c85)),
  ]);

  const Fixture(this.fr, this.ru, this.icon, this.options);
  final String fr, ru;
  final IconData icon;
  final List<Finish> options;
}

/// East and north match the street coordinate system. Rotation is clockwise
/// on the floor plan, starting with the front of an object facing south.
class Piece {
  const Piece(this.center, [this.turns = 0]);
  final Offset center;
  final int turns;
  Rect bounds(Fixture f) {
    final (w, d) = switch (f) {
      Fixture.sofa => (2.78, 1.14),
      Fixture.bed => (1.82, 2.65),
      Fixture.lamp => (.74, .74),
      Fixture.carpet => (3.4, 2.46),
      Fixture.plants => (.86, .86),
      Fixture.books => (1.65, .56),
      Fixture.table => (1.55, .91),
      Fixture.art => (1.6, .14),
      _ => (0.0, 0.0),
    };
    return Rect.fromCenter(center: center, width: turns.isEven ? w : d, height: turns.isEven ? d : w);
  }

  String encode() => '${center.dx.toStringAsFixed(3)},${center.dy.toStringAsFixed(3)},$turns';
  static Piece? decode(String? value) {
    final fields = value?.split(',');
    if (fields == null || fields.length != 3) return null;
    final x = double.tryParse(fields[0]), y = double.tryParse(fields[1]), n = int.tryParse(fields[2]);
    if (x == null || y == null || !x.isFinite || !y.isFinite || n == null || n < 0 || n > 3) return null;
    return Piece(Offset(x, y), n);
  }
}

class HomeLayout {
  HomeLayout(this.ids, this.pieces, {this.lit = true, this.watered = false, this.tea = false, this.openBook = false, this.curtains = false});
  static const floor = Rect.fromLTRB(-4.4, -4, 4.4, 4);
  static const entry = Offset(0, -2.88);
  static const landing = Rect.fromLTRB(-.87, -4, .87, -2.47);
  static const window = Offset(0, 3.87);
  static const defaults = {
    Fixture.sofa: Piece(Offset(-3.46, .06), 1),
    Fixture.bed: Piece(Offset(3.12, 2.23)),
    Fixture.lamp: Piece(Offset(-2.51, 3.18)),
    Fixture.carpet: Piece(Offset(-.72, .05)),
    Fixture.plants: Piece(Offset(1.42, 3.25)),
    Fixture.table: Piece(Offset(-1.48, .18), 1),
    Fixture.books: Piece(Offset(3.79, -1.43), 3),
    Fixture.art: Piece(Offset(-4.28, -2.48), 1),
  };
  final Map<Fixture, int> ids;
  final Map<Fixture, Piece> pieces;
  bool lit, watered, tea, openBook, curtains;
  HomeLayout copy() => HomeLayout({...ids}, {...pieces}, lit: lit, watered: watered, tea: tea, openBook: openBook, curtains: curtains);
  Color color(Fixture f) => f.options[ids[f] ?? 0].color;
  static bool solid(Fixture f) => f != Fixture.art && f != Fixture.carpet;
  bool canStand(Offset p) => floor.deflate(.36).contains(p) && !pieces.entries.any((e) => solid(e.key) && e.value.bounds(e.key).inflate(.305).contains(p));

  /// Furniture is continuous, except for wall art which attaches to its nearest wall.
  Piece clamp(Fixture f, Piece piece) {
    final p = piece.center;
    var n = piece.turns;
    if (f == Fixture.art) {
      n = 4.4 - p.dx.abs() < 4 - p.dy.abs() ? (p.dx < 0 ? 1 : 3) : (p.dy < 0 ? 2 : 0);
    }
    final r = Piece(p, n).bounds(f);
    final x = 4.4 - r.width / 2 - .05, y = 4 - r.height / 2 - .05;
    return Piece(
      Offset(f == Fixture.art && n.isOdd ? (n == 1 ? -x : x) : p.dx.clamp(-x, x), f == Fixture.art && n.isEven ? (n == 0 ? y : -y) : p.dy.clamp(-y, y)),
      n,
    );
  }

  bool fits(Fixture f, Piece piece) {
    final r = piece.bounds(f);
    if (!floor.contains(r.topLeft) || !floor.contains(r.bottomRight)) return false;
    if (f == Fixture.art) {
      return (piece.turns.isOdd
          ? (piece.center.dx.abs() - 4.28).abs() < .01
          : (piece.center.dy.abs() - 3.88).abs() < .01 && piece.center.dx.abs() > (piece.center.dy < 0 ? 1.79 : 2.51));
    }
    if (!solid(f)) return true;
    if (landing.overlaps(r)) return false;
    return !pieces.entries.any((e) => e.key != f && solid(e.key) && e.value.bounds(e.key).inflate(.045).overlaps(r));
  }

  /// Keep existing placements when a newly delivered item needs another spot.
  Piece? space(Fixture f, Piece? preferred) {
    if (preferred != null && fits(f, preferred)) return preferred;
    final initial = defaults[f]!;
    if (fits(f, initial)) return initial;
    for (int turn = 0; turn < 2; turn++) {
      for (int y = 16; y >= -16; y--) {
        for (int x = -17; x <= 17; x++) {
          final candidate = Piece(Offset(x * .25, y * .25), turn);
          if (fits(f, candidate)) return candidate;
        }
      }
    }
    return null;
  }

  Fixture? nearest(Offset at) {
    Fixture? best;
    var distance = 1.3;
    for (final e in pieces.entries) {
      final r = e.value.bounds(e.key);
      final d = (at - Offset(at.dx.clamp(r.left, r.right), at.dy.clamp(r.top, r.bottom))).distance;
      final score = d + (e.key == Fixture.carpet ? .73 : 0);
      if (score < distance) {
        distance = score;
        best = e.key;
      }
    }
    return best;
  }

  Map<String, Object> get scene => {
    'wall': color(Fixture.walls).toARGB32() & 0xffffff,
    'floor': color(Fixture.floor).toARGB32() & 0xffffff,
    'tiles': ids[Fixture.floor] == 3,
    'lit': lit,
    'watered': watered,
    'tea': tea,
    'book': openBook,
    'curtains': curtains,
    'items': [
      for (final e in pieces.entries) [e.key.name, e.value.center.dx, -e.value.center.dy, e.value.turns, color(e.key).toARGB32() & 0xffffff, ids[e.key]],
    ],
  };
}
