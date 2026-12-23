part of 'moscow_screen.dart';

extension _HomeActions on _MoscowScreenState {
  void _threshold() {
    _stop();
    guide = null;
    caption = null;
    captionTimer?.cancel();
    if (world.flat != null) {
      final task = book.active;
      world.leaveRoom(visitor: task?.zone == StreetShop.home.zone ? task?.who : null);
    } else {
      world.enterRoom(book.loadRoom());
    }
    _repaintHome();
    _ambience();
  }

  Future<void> _roomMenu({required bool store}) async {
    if (menu || paused || speaking != null) return;
    _stop();
    menu = true;
    _updateTicker();
    final result = await Navigator.of(context)
        .push<HomeLayout>(MaterialPageRoute(builder: (_) => store ? FurnitureStore(book, prefs.look, level: prefs.level, script: prefs.script) : HomeEditor(book, world.flat!, script: prefs.script)));
    if (!mounted) return;
    if (result != null && !store) {
      book.saveRoom(result);
      world.updateRoom(result);
    }
    menu = false;
    _repaintHome();
    _refocus();
  }

  void _interact(Fixture f) {
    final room = world.flat!;
    String sentence;
    switch (f) {
      case Fixture.sofa:
      case Fixture.bed:
        if (world.resting != null) {
          world.resting = null;
          sentence = 'Я встаю. · Je me lève.';
        } else {
          world.resting = f;
          sentence = f == Fixture.sofa ? 'Я сижу на диване. · Je suis sur le canapé.' : 'Я отдыхаю на кровати. · Je me repose sur le lit.';
        }
      case Fixture.lamp:
        room.lit = !room.lit;
        sentence = room.lit ? 'Я включаю свет. · J’allume la lumière.' : 'Я выключаю свет. · J’éteins la lumière.';
      case Fixture.plants:
        room.watered = !room.watered;
        sentence = room.watered ? 'Я поливаю цветы. · J’arrose les fleurs.' : 'Я собираю цветы. · Je cueille les fleurs.';
      case Fixture.table:
        room.tea = !room.tea;
        sentence = room.tea ? 'Чай готов! · Le thé est prêt !' : 'Я убираю со стола. · Je débarrasse la table.';
      case Fixture.books:
        room.openBook = !room.openBook;
        sentence = room.openBook ? 'Однажды в Москве… · Un jour à Moscou…' : 'Я закрываю книгу. · Je ferme le livre.';
      case Fixture.art:
        sentence = ['', 'Это парк. · C’est un parc.', 'Я вижу закат. · Je vois le coucher du soleil.', 'Северное сияние! · Une aurore boréale !'][room.ids[f]!];
      case Fixture.carpet:
        sentence = 'Какой мягкий ковёр! · Quel tapis doux !';
      case Fixture.walls:
        room.curtains = !room.curtains;
        sentence = room.curtains ? 'Я закрываю шторы. · Je ferme les rideaux.' : 'Я открываю шторы. · J’ouvre les rideaux.';
      case Fixture.floor:
        return;
    }
    _stop();
    if (f != Fixture.sofa && f != Fixture.bed) {
      book.saveRoom(room);
      world.updateRoom(room);
    }
    _showCaption(sentence);
    _repaintHome();
  }

  Widget _homeCaption(String sentence) => Positioned(
    top: 77,
    left: 16,
    right: 16,
    child: SafeArea(
      bottom: false,
      child: IgnorePointer(
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xed251d50), borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                child: Text(
                  cityLabel(prefs.script, sentence).replaceFirst(' · ', '\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _homeControls() {
    final room = world.flat!;
    final f = world.furniture;
    final labels = {
      Fixture.sofa: 'Сесть · S’asseoir',
      Fixture.bed: 'Лечь · S’allonger',
      Fixture.lamp: room.lit ? 'Выключить · Éteindre' : 'Включить · Allumer',
      Fixture.plants: room.watered ? 'Собрать · Cueillir' : 'Полить · Arroser',
      Fixture.table: room.tea ? 'Убрать · Débarrasser' : 'Чай · Servir le thé',
      Fixture.books: room.openBook ? 'Закрыть · Fermer' : 'Читать · Lire',
      Fixture.art: 'Картина · Observer',
      Fixture.carpet: 'Ковёр · Toucher',
      Fixture.walls: room.curtains ? 'Открыть · Ouvrir les rideaux' : 'Закрыть · Fermer les rideaux',
    };
    return Positioned(
      bottom: 16,
      left: 14,
      right: 14,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            for (final item in [?f, if (world.atWindow && world.resting == null) Fixture.walls])
              FilledButton.icon(
                onPressed: () => _interact(item),
                icon: Icon(item == Fixture.walls ? Icons.curtains : item.icon),
                label: Text(cityLabel(prefs.script, world.resting != null ? 'Встать · Se lever' : labels[item]!)),
              ),
            TextButton.icon(
              style: TextButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink),
              icon: const Icon(Icons.chair_alt_outlined),
              onPressed: () => _roomMenu(store: false),
              label: const Text('Aménager'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guide(StreetShop shop) {
    final from = world.player.pos;
    // Reach the path below the birch and bench before turning toward home.
    final aim = shop == StreetShop.home && from.dx < 4.2 && from.dy < 3.3 ? const Offset(5, -.24) : shop.pos;
    final delta = aim - from;
    final remaining = delta.distance + (shop.pos - aim).distance;
    final heading = math.atan2(delta.dx, delta.dy) - world.yaw;
    return Positioned(
      top: 76,
      left: 12,
      right: 12,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: Material(
            color: const Color(0xed251d50),
            borderRadius: BorderRadius.circular(26),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 14),
                Transform.rotate(
                  angle: heading,
                  child: const Icon(Icons.arrow_upward_rounded, color: Color(0xffffde8e)),
                ),
                const SizedBox(width: 7),
                Text(
                  '${cityLabel(prefs.script, shop.sign)} · ${remaining.ceil()} m',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  tooltip: 'Arrêter le guidage',
                  onPressed: () {
                    guide = null;
                    _repaintHome();
                  },
                  icon: const Icon(Icons.close, color: Colors.white, size: 19),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
