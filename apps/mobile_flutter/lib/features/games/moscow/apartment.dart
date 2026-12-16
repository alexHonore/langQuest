import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'characters.dart';
import 'city_book.dart';
import 'city_controls.dart';
import 'preferences.dart';

part 'room.dart';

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

extension Apartment on CityBook {
  bool owns(Fixture slot, int id) => id == 0 || memo['flat.${slot.name}.$id'] == '1';
  int installed(Fixture slot) {
    final id = int.tryParse(memo['flat.${slot.name}'] ?? '') ?? 0;
    return id >= 0 && id < slot.options.length && owns(slot, id) ? id : 0;
  }

  bool furnish(Fixture slot, int id) {
    if (id < 0 || id >= slot.options.length || installed(slot) == id) return false;
    if (!owns(slot, id)) {
      if (!buy(slot.options[id].price)) return false;
      memo['flat.${slot.name}.$id'] = '1';
    }
    memo['flat.${slot.name}'] = '$id';
    save();
    return true;
  }

  int get roomPlan => memo['flat.layout'] == '1' ? 1 : 0;
  void rearrange() {
    memo['flat.layout'] = '${1 - roomPlan}';
    save();
  }
}

class ApartmentScreen extends StatefulWidget {
  const ApartmentScreen(this.book, this.look, {super.key});
  final CityBook book;
  final Look look;
  @override
  State<ApartmentScreen> createState() => _ApartmentState();
}

class _ApartmentState extends State<ApartmentScreen> {
  Fixture slot = Fixture.sofa;
  int? preview;
  double angle = .77;
  CityBook get book => widget.book;

  Widget room() {
    final ids = [for (final f in Fixture.values) f == slot && preview != null ? preview! : book.installed(f)];
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onHorizontalDragUpdate: (e) => setState(() => angle = (angle + e.delta.dx * .006).clamp(.32, 1.24)),
          onDoubleTap: () => setState(() => angle = .77),
          child: Semantics(
            label: 'Mon appartement à Moscou. Faites glisser pour tourner la pièce.',
            child: RepaintBoundary(child: CustomPaint(painter: _Room(ids, widget.look, angle, book.roomPlan, book.light))),
          ),
        ),
        Positioned(
          top: 6,
          left: 12,
          child: TextButton.icon(
            style: TextButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink),
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Réagencer'),
            onPressed: () => setState(book.rearrange),
          ),
        ),
        if (ids[slot.index] != book.installed(slot))
          Positioned(
            top: 6,
            right: 12,
            child: TextButton.icon(
              style: TextButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white),
              icon: const Icon(Icons.close, size: 15),
              label: const Text('Aperçu'),
              onPressed: () => setState(() => preview = null),
            ),
          ),
      ],
    );
  }

  Widget catalogue() {
    final current = book.installed(slot);
    final id = preview ?? current;
    final item = slot.options[id];
    final owned = book.owns(slot, id);
    final short = item.price - book.balance;
    final equipped = id == current;
    final enabled = !equipped && (owned || short <= 0);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 45,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {...ScrollConfiguration.of(context).dragDevices, PointerDeviceKind.mouse}),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: Fixture.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final f = Fixture.values[i];
                    final selected = f == slot;
                    return TextButton.icon(
                      style: TextButton.styleFrom(backgroundColor: selected ? purple : const Color(0xfff2f0fc), foregroundColor: selected ? Colors.white : ink),
                      icon: Icon(f.icon, size: 19),
                      label: Text(f.fr),
                      onPressed: () => setState(() {
                        slot = f;
                        preview = null;
                      }),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${slot.ru} · ${slot.fr}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink),
                    ),
                  ),
                  if (equipped) const Icon(Icons.check_circle, color: Color(0xff0b866d), size: 18),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, option) in slot.options.indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Material(
                          color: id == index ? const Color(0xffeeeaff) : const Color(0xfff7f6fa),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                            side: BorderSide(width: 2, color: id == index ? purple : Colors.transparent),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => setState(() => preview = index),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                              child: Column(
                                children: [
                                  option.color == Colors.transparent
                                      ? const Icon(Icons.block_outlined, size: 24, color: Colors.grey)
                                      : CircleAvatar(
                                          backgroundColor: option.color,
                                          radius: 12,
                                          child: current == index ? const Icon(Icons.check, size: 17, color: ink) : null,
                                        ),
                                  const SizedBox(height: 5),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      option.label,
                                      style: const TextStyle(fontSize: 14, color: ink, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      current == index
                                          ? 'En place'
                                          : book.owns(slot, index)
                                          ? 'Acquis'
                                          : '${option.price} ₽',
                                      style: const TextStyle(color: Color(0xff514676), fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: purple,
                    minimumSize: const Size(0, 46),
                    disabledBackgroundColor: const Color(0xffefedf7),
                    disabledForegroundColor: const Color(0xff50466e),
                  ),
                  onPressed: enabled
                      ? () => setState(() {
                          book.furnish(slot, id);
                          preview = null;
                        })
                      : null,
                  child: Text(
                    equipped
                        ? 'En place · ${item.label}'
                        : owned
                        ? 'Installer · ${item.label}'
                        : short > 0
                        ? 'Il manque $short ₽'
                        : 'Acheter et installer · ${item.price} ₽',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffebe6ff),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: ink,
      leading: BackButton(onPressed: () => Navigator.pop(context)),
      titleSpacing: 0,
      title: const FittedBox(
        child: Text('Mon appartement', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: const Color(0xffffe1a0), borderRadius: BorderRadius.circular(20)),
          child: Text(
            '${book.balance} ₽',
            style: const TextStyle(color: Color(0xff714005), fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, size) {
          if (size.maxWidth > 610 && size.maxWidth > size.maxHeight) {
            return Row(
              children: [
                Expanded(child: room()),
                SizedBox(width: math.min(415, size.maxWidth * .5), child: catalogue()),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: room()),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: size.maxHeight * .54, maxWidth: 590),
                child: catalogue(),
              ),
            ],
          );
        },
      ),
    ),
  );
}
