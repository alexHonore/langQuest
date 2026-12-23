import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'characters.dart';
import 'city_book.dart';
import 'city_controls.dart';
import 'dialogue.dart';
import 'preferences.dart';
import 'furnishings.dart';
export 'furnishings.dart';

part 'room.dart';
part 'home_editor.dart';
part 'checkout.dart';

extension Apartment on CityBook {
  bool owns(Fixture slot, int id) => id == 0 || memo['flat.${slot.name}.$id'] == '1';
  int installed(Fixture slot) {
    final id = int.tryParse(memo['flat.${slot.name}'] ?? '') ?? 0;
    return id >= 0 && id < slot.options.length && owns(slot, id) ? id : 0;
  }

  HomeLayout loadRoom() {
    final layout = HomeLayout(
      {for (final f in Fixture.values) f: installed(f)},
      {},
      lit: memo['flat.dark'] != '1',
      watered: memo['flat.watered'] == '1',
      tea: memo['flat.tea'] == '1',
      openBook: memo['flat.reading'] == '1',
      curtains: memo['flat.curtains'] == '1',
    );
    final positions = {
      for (final f in HomeLayout.defaults.keys)
        if (layout.color(f) != Colors.transparent) f: Piece.decode(memo['flat.pos.${f.name}']),
    };
    // Restore all custom positions before finding space for new deliveries.
    for (final e in positions.entries) {
      if (e.value != null && layout.fits(e.key, e.value!)) layout.pieces[e.key] = e.value!;
    }
    for (final f in positions.keys.where((f) => !layout.pieces.containsKey(f))) {
      final old = roomPlan == 0
          ? null
          : switch (f) {
              Fixture.sofa => const Piece(Offset(-3.46, 1.3), 1),
              Fixture.books => const Piece(Offset(-3.9, -2.47), 1),
              Fixture.plants => const Piece(Offset(-2.08, -2.64)),
              _ => null,
            };
      final p = layout.space(f, old);
      if (p != null) {
        layout.pieces[f] = p;
      } else {
        layout.ids[f] = 0;
      }
    }
    return layout;
  }

  void saveRoom(HomeLayout layout) {
    for (final e in layout.ids.entries) {
      if (owns(e.key, e.value)) memo['flat.${e.key.name}'] = '${e.value}';
    }
    for (final e in layout.pieces.entries) {
      memo['flat.pos.${e.key.name}'] = e.value.encode();
    }
    memo['flat.dark'] = layout.lit ? '0' : '1';
    memo['flat.watered'] = layout.watered ? '1' : '0';
    memo['flat.tea'] = layout.tea ? '1' : '0';
    memo['flat.reading'] = layout.openBook ? '1' : '0';
    memo['flat.curtains'] = layout.curtains ? '1' : '0';
    save();
  }

  bool furnish(Fixture slot, int id) {
    if (id < 0 || id >= slot.options.length || installed(slot) == id) return false;
    // Resolve delivery against all current positions before committing a charge.
    final room = loadRoom();
    if (HomeLayout.defaults.containsKey(slot)) {
      if (slot.options[id].color == Colors.transparent) {
        room.pieces.remove(slot);
      } else if (!room.pieces.containsKey(slot)) {
        final spot = room.space(slot, Piece.decode(memo['flat.pos.${slot.name}']));
        if (spot == null) return false;
        room.pieces[slot] = spot;
      }
    }
    if (!owns(slot, id)) {
      if (!buy(slot.options[id].price)) return false;
      memo['flat.${slot.name}.$id'] = '1';
    }
    room.ids[slot] = id;
    saveRoom(room);
    return true;
  }

  int get roomPlan => memo['flat.layout'] == '1' ? 1 : 0;
}

class FurnitureStore extends StatefulWidget {
  const FurnitureStore(this.book, this.look, {required this.level, this.script = ScriptDisplay.nativeFirst, super.key});
  final int level;

  /// How Russian is written: the app's choice for the course.
  final ScriptDisplay script;
  final CityBook book;
  final Look look;
  @override
  State<FurnitureStore> createState() => _StoreState();
}

class _StoreState extends State<FurnitureStore> {
  Fixture slot = Fixture.sofa;
  int? preview;
  double angle = .77;
  int display = 0;
  Future<void> order(int id) async {
    final f = slot;
    final paid = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Checkout(f, id, widget.level, widget.script),
    );
    if (!mounted || paid != true || book.owns(f, id)) return;
    if (!book.furnish(f, id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Achat annulé. Vérifiez la place disponible et votre solde.')));
      return;
    }
    setState(() => preview = null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(cityLabel(widget.script, 'Спасибо! Achat livré à votre appartement.'))));
  }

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
            label: 'Modèle d’exposition. Faites glisser pour tourner la pièce.',
            child: RepaintBoundary(child: CustomPaint(painter: _Room(ids, widget.look, angle, display, book.light))),
          ),
        ),
        Positioned(
          top: 6,
          left: 12,
          child: TextButton.icon(
            style: TextButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink),
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Exposition'),
            onPressed: () => setState(() => display = 1 - display),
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
    final enabled = !owned && short <= 0;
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
                      cityLabel(widget.script, '${slot.ru} · ${slot.fr}'),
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
                  onPressed: enabled ? () => order(id) : null,
                  child: Text(
                    equipped
                        ? 'En place · ${item.label}'
                        : owned
                        ? 'Acquis · ${item.label}'
                        : short > 0
                        ? 'Il manque $short ₽'
                        : 'Commander en russe · ${item.price} ₽',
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
      title: FittedBox(
        child: Text(cityLabel(widget.script, 'Мебель · Meubles'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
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
