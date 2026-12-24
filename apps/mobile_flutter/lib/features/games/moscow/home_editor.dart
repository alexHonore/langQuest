part of 'apartment.dart';

/// Same metres and object footprints as the street collision model. Only
/// the draft is changed by drag gestures until the player confirms the plan.
class HomeEditor extends StatefulWidget {
  const HomeEditor(this.book, this.layout, {this.script = ScriptDisplay.nativeFirst, super.key});
  final CityBook book;

  /// How Russian is written: the app's choice for the course.
  final ScriptDisplay script;
  final HomeLayout layout;
  @override
  State<HomeEditor> createState() => _HomeEditorState();
}

class _HomeEditorState extends State<HomeEditor> {
  late HomeLayout room = widget.layout.copy();
  Fixture selected = Fixture.sofa;
  Piece? ghost;
  Offset? dragOffset;
  String? message;
  void select(Fixture f) {
    selected = f;
    ghost = null;
    message = null;
  }

  void position(Piece candidate) {
    if (room.fits(selected, candidate)) {
      room.pieces[selected] = candidate;
      message = null;
    } else {
      message = selected == Fixture.art ? 'Choisissez un mur libre.' : 'Laissez la porte et les autres meubles dégagés.';
    }
    ghost = null;
  }

  void install(int i) {
    if (!widget.book.owns(selected, i)) return;
    message = null;
    if (HomeLayout.defaults.containsKey(selected)) {
      if (selected.options[i].color == Colors.transparent) {
        room.pieces.remove(selected);
      } else if (!room.pieces.containsKey(selected)) {
        final p = room.space(selected, Piece.decode(widget.book.memo['flat.pos.${selected.name}']));
        if (p == null) {
          message = 'Libérez un peu de place.';
          return;
        }
        room.pieces[selected] = p;
      }
    }
    room.ids[selected] = i;
  }

  Widget plan() => LayoutBuilder(
    builder: (context, box) {
      final k = HomePlan.scale(box.biggest);
      Offset ground(Offset pt) {
        final delta = (pt - box.biggest.center(Offset.zero)) / k;
        return Offset(delta.dx, -delta.dy);
      }

      Fixture? hit(Offset point) {
        for (final f in [if (selected != Fixture.carpet) selected, ...room.pieces.keys.where((f) => f != Fixture.carpet), Fixture.carpet]) {
          final rect = room.pieces[f]?.bounds(f);
          if (rect != null && rect.inflate(.13).contains(point)) return f;
        }
        return null;
      }

      return GestureDetector(
        key: const ValueKey('home-plan'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => setState(() {
          final pt = ground(d.localPosition);
          final f = hit(pt);
          if (f != null) {
            select(f);
            return;
          }
          if (room.pieces[selected] case final piece?) {
            position(room.clamp(selected, Piece(pt, piece.turns)));
          }
        }),
        onPanDown: (d) {
          final point = ground(d.localPosition);
          final f = hit(point);
          if (f == null) {
            dragOffset = null;
            return;
          }
          dragOffset = room.pieces[f]!.center - point;
          setState(() => select(f));
        },
        onPanUpdate: (d) {
          if (dragOffset == null) return;
          setState(() => ghost = room.clamp(selected, Piece(ground(d.localPosition) + dragOffset!, room.pieces[selected]!.turns)));
        },
        onPanEnd: (_) {
          if (ghost != null) setState(() => position(ghost!));
        },
        onPanCancel: () => setState(() => ghost = null),
        child: CustomPaint(
          painter: HomePlan(room, selected: selected, ghost: ghost),
          size: box.biggest,
        ),
      );
    },
  );
  Widget options() {
    final pose = room.pieces[selected];
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButton<Fixture>(
                    value: selected,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final f in Fixture.values)
                        DropdownMenuItem(
                          value: f,
                          child: Text(
                            cityLabel(widget.script, '${f.fr} · ${f.ru}'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                    onChanged: (f) {
                      if (f != null) setState(() => select(f));
                    },
                  ),
                ),
                if (pose != null && selected != Fixture.art)
                  IconButton.filled(
                    tooltip: 'Tourner',
                    onPressed: () => setState(() => position(room.clamp(selected, Piece(pose.center, (pose.turns + 1) % 4)))),
                    icon: const Icon(Icons.rotate_left, color: Colors.white),
                  ),
              ],
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final (i, o) in selected.options.indexed)
                  if (widget.book.owns(selected, i))
                    ChoiceChip(
                      avatar: o.color == Colors.transparent ? null : CircleAvatar(backgroundColor: o.color),
                      label: Text(o.label),
                      selected: room.ids[selected] == i,
                      onSelected: (_) => setState(() => install(i)),
                    ),
              ],
            ),
            Text(
              message ??
                  (selected == Fixture.walls || selected == Fixture.floor
                      ? 'Choisissez une finition de votre collection.'
                      : pose != null
                      ? 'Glissez un meuble ou touchez une place libre.'
                      : cityLabel(widget.script, 'Achetez des modèles chez МЕБЕЛЬ au Marché de l’Horloge.')),
              style: TextStyle(color: message == null ? const Color(0xff494165) : Colors.red.shade800, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffeeeafa),
    appBar: AppBar(
      titleSpacing: 0,
      title: const FittedBox(child: Text('Aménager')),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: FilledButton(onPressed: () => Navigator.pop(context, room), child: const Text('Enregistrer')),
        ),
      ],
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (_, box) {
          if (box.maxWidth > box.maxHeight && box.maxWidth > 500) {
            return Row(
              children: [
                Expanded(child: plan()),
                SizedBox(width: box.maxWidth * .46, child: options()),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: plan()),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .47, maxWidth: 520),
                child: options(),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class HomePlan extends CustomPainter {
  HomePlan(this.room, {this.selected, this.ghost});
  final HomeLayout room;
  final Fixture? selected;
  final Piece? ghost;
  static double scale(Size size) => math.min(size.width / 9.65, size.height / 9.1);
  @override
  void paint(Canvas c, Size size) {
    final k = scale(size);
    if (k <= 0) return;
    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(k);
    const wood = Color(0xff915332), paper = Color(0xfffff5db);
    final paint = Paint();
    void box(double x, double y, double w, double h, Color color, [double r = .05]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: w, height: h), Radius.circular(r)), paint..color = color);
    }

    box(0, .08, 9.29, 8.53, ink, .18);
    box(0, 0, 9.21, 8.42, room.color(Fixture.walls), .16);
    box(0, 0, 8.8, 8, room.color(Fixture.floor));
    for (int i = -8; i <= 8; i++) {
      box(0, i * .45, 8.8, .022, const Color(0x2268331c));
    }
    box(0, -4.08, 3.2, .21, const Color(0xff67c6ec));
    box(0, 4.06, 1.76, .29, paper);
    box(0, 3.42, 1.74, 1.14, const Color(0x3fffffff));
    final path = Path()
      ..moveTo(-.21, 3.56)
      ..lineTo(.21, 3.56)
      ..lineTo(0, 3.85)
      ..close();
    c.drawPath(path, paint..color = paper);
    void draw(Fixture f) {
      final piece = (selected == f ? ghost : null) ?? room.pieces[f];
      if (piece == null) return;
      c.save();
      c.translate(piece.center.dx, -piece.center.dy);
      c.rotate(-piece.turns * math.pi * .5);
      final r = const Piece(Offset.zero).bounds(f);
      final w = r.width, h = r.height;
      final color = room.color(f);
      if (selected == f) box(0, 0, w + .2, h + .2, room.fits(f, piece) ? purple : Colors.red, .16);
      box(0, .04, w, h, shade(color, -.35), .1);
      box(0, -.04, w, h, color, .09);
      switch (f) {
        case Fixture.sofa:
          for (final x in [-.8, 0.0, .8]) {
            box(x, .08, .76, .64, shade(color, .25), .12);
          }
          box(-.84, -.13, .44, .38, const Color(0xffffcc55));
        case Fixture.bed:
          for (final x in [-.4, .4]) {
            box(x, -.91, .69, .42, paper, .1);
          }
          box(0, -.48, w, .16, shade(color, .39));
        case Fixture.carpet:
          box(0, 0, w - .22, h - .22, paper);
          box(0, 0, w - .34, h - .34, color);
          for (int i = -2; i <= 2; i++) {
            box(i * .57, 0, .27, .29, paper, .11);
          }
        case Fixture.plants:
          box(0, 0, .7, .7, wood, .35);
          for (int j = 0; j < 7; j++) {
            box(math.cos(j * 2) * .24, math.sin(j * 2) * .24, .4, .4, j % 2 == 0 ? const Color(0xff4aa366) : const Color(0xff397947), .2);
          }
        case Fixture.table:
          box(.38, 0, .24, .24, paper, .12);
          box(-.19, 0, .31, .49, navyColor);
        case Fixture.books:
          for (int j = 0; j < 8; j++) {
            box(-.66 + j * .19, 0, .14, .4, [paper, wood, purple, Colors.amber][j % 4]);
          }
        case Fixture.lamp:
          box(0, 0, .49, .49, room.lit ? paper : ink, .25);
        default:
          break;
      }
      c.restore();
    }

    draw(Fixture.carpet);
    for (final f in room.pieces.keys.where((f) => f != Fixture.carpet)) {
      draw(f);
    }
    c.restore();
  }

  static const navyColor = Color(0xff283966);
  @override
  bool shouldRepaint(HomePlan old) => true;
}
