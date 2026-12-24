import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/clip_player.dart';
import '../../../core/audio/clip_player_provider.dart';
import '../../../core/audio/course_speech.dart';
import '../../../core/services/app_state.dart';
import '../../../core/audio/wav.dart';
import '../../../core/backend/speech_check.dart';
import '../../../core/theme/typography.dart';
import '../../mascot/melo_model.dart';
import '../../mascot/melo_widget.dart';

import 'city_book.dart';
import 'city_controls.dart';
import 'dialogue.dart';
import 'neighborhood.dart';
import 'preferences.dart';
part 'missions.dart';
part 'services.dart';
part 'activities.dart';
part 'projects.dart';
part 'studio.dart';
part 'scenes.dart';

enum Panel { address, inbox, service, journal, map, person, missions, detail, clue, play, album, projects, activity, wardrobe, review, ending, reward }

class Trip {
  const Trip(this.zone, {this.guide, this.inside = false, this.to, this.practice, this.done = 0, this.edge, this.open, this.storefront = false});
  final StreetShop? guide;
  final bool storefront;
  final int zone;
  final Neighbor? to;
  final bool inside;
  final Phrase? practice;
  // Words of [practice] already produced on the written path.
  final int done;
  final int? edge;
  final Panel? open;
}

class CityJournal extends ConsumerStatefulWidget {
  const CityJournal(
    this.book,
    this.world,
    this.prefs,
    this.initial, {
    super.key,
    this.who,
    this.spoken,
    this.withHelp = false,
    this.story,
    this.announce,
    this.changed,
  });
  final String? spoken;
  // The mission to show when the sheet opens on a story that is not running.
  final Adventure? story;
  // Hands the street a message to show once the sheet has closed.
  final ValueChanged<String>? announce;
  // Tells the street that the notebook moved the story on. The mission card
  // stays in view above the sheet: it went on offering a mission that had
  // just been accepted, and asking for an answer that had just been given.
  final VoidCallback? changed;
  final bool withHelp;
  final CityBook book;
  final Neighborhood world;
  final CitySettings prefs;
  final Panel initial;
  final Neighbor? who;
  @override
  ConsumerState<CityJournal> createState() => _Journal();
}

/// A French count: « 1 rencontre », « 2 rencontres ». Zero stays singular.
String count(int n, String noun) => '$n $noun${n > 1 ? 's' : ''}';

const _main = Color(0xff5240c0), _night = Color(0xff251d50), _teal = Color(0xff087267), _text = Color(0xff544e6b);

class _Journal extends ConsumerState<CityJournal> {
  late Panel page = widget.initial;
  CityBook get b => widget.book;
  Neighborhood get world => widget.world;
  late int region = b.zone;
  late Neighbor who = widget.who ?? hosts[b.zone];
  Adventure? selected;
  late final ClipPlayer? audio;
  final scroll = ScrollController();
  final input = TextEditingController();
  int limit = 16, storyFilter = -1;
  int filter = 0, area = -1, focus = -1;
  String category = '', query = '', message = '';
  // The message asks for another try. It used to share the green of a
  // right answer, so a mistake looked like a success.
  bool amiss = false;
  // What the mission just finished gave, for its closing screen.
  ({Adventure story, int rubles, int points, bool level, Adventure? next, int? item, int refund, List<String> opened})? outcome;
  static const _unheard = 'Audio indisponible. La phrase reste accessible par écrit.';
  bool gloss = false, pending = false, playing = false;
  int request = 0, part = 0, variant = 0;
  final picks = <int>[];
  Uint8List? photo;
  int tempo = 100;
  final taps = <int>[];
  final clock = Stopwatch()..start();
  final rng = math.Random();
  late bool swap = rng.nextBool();
  List<String> pieces = [];
  List<int> shuffled = [];
  bool get guided => widget.prefs.level <= 2;
  @override
  void initState() {
    super.initState();
    audio = ref.read(clipPlayerFactoryProvider)?.call();
    if (page == Panel.play || page == Panel.clue || page == Panel.detail || page == Panel.reward) selected = b.active;
    // Opened from the street once the last step is done: close the mission
    // here, or ask how the film ends first.
    if (page == Panel.reward) {
      page = selected == null || b.step != 3
          ? Panel.journal
          : settle()
          ? Panel.reward
          : Panel.ending;
    }
    // The mission has just been closed, before the first frame.
    if (page == Panel.reward) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.changed?.call();
      });
    }
    if (page == Panel.detail && widget.story != null) selected = widget.story;
    if (page == Panel.play && b.active != null) setupWords(b.active!);
    if (page == Panel.clue) cue(b.active!);
    if (page == Panel.person) who = widget.who!;
    if (page == Panel.projects) focus = b.homeBusiness;
    final said = widget.spoken;
    if (said != null && page == Panel.activity) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || page != Panel.activity) return;
        if (who == Neighbor.inga) {
          chooseAnimal(said == 'Лису!' ? 'fox' : 'whale');
        }
        if (who == Neighbor.zoya) stitch(b.animal);
        if (who == Neighbor.marina) skyAnswer(said, assisted: widget.withHelp);
      });
    }
  }

  void refresh([String msg = '']) {
    if (!mounted) return;
    setState(() {
      message = msg;
      amiss = false;
    });
  }

  /// Says what went wrong, in the colour of « try again ».
  void retry(String msg) {
    if (!mounted) return;
    setState(() {
      message = msg;
      amiss = true;
    });
  }

  void open(Panel next, {String? feedback}) {
    request++;
    audio?.stop();
    pending = playing = false;
    if (scroll.hasClients) scroll.jumpTo(0);
    input.clear();
    picks.clear();
    taps.clear();
    photo = null;
    part = variant = 0;
    gloss = false;
    swap = rng.nextBool();
    page = next;
    if (next == Panel.play || next == Panel.review) setupWords(selected!);
    if (next == Panel.clue) cue(selected!);
    refresh(feedback ?? '');
    widget.changed?.call();
  }

  void cue(Adventure a) {
    if (widget.prefs.autoVoice ?? ref.read(appStateProvider).learner.readAloud) {
      prepareReplies(audio);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && page == Panel.clue) unawaited(read(a.ru));
      });
    }
  }

  Future<void> read(String ru, {bool slow = false}) async {
    audio?.stop();
    prepareReplies(audio);
    final id = ++request;
    // Redraw without touching the message: « Accord obtenu » and « Essayez
    // une autre formule » were erased by the reading that followed them.
    void redraw() {
      if (mounted) setState(() {});
    }

    pending = true;
    playing = false;
    if (message == _unheard) message = '';
    redraw();
    bool ok = false;
    try {
      final clip = await ref.read(courseSpeechProvider)?.moscow(ru);
      if (!mounted || id != request) return;
      if (audio != null && clip != null) {
        pending = false;
        playing = true;
        redraw();
        ok = await playClip(audio!, clip, rate: slow ? 0.73 : 1);
      }
    } catch (_) {
      ok = false;
    }
    if (mounted && id == request) {
      pending = playing = false;
      if (ok) {
        redraw();
      } else if (message.isEmpty) {
        retry(_unheard);
      } else {
        redraw();
      }
    }
  }

  void go(int zone, {Neighbor? to, Panel? open, Phrase? practice, int done = 0}) {
    final locked = b.placeLock(zone);
    if (locked != null) {
      retry(locked);
      return;
    }
    Navigator.pop(context, Trip(zone, to: to, open: open, practice: practice, done: done));
  }

  void back() => Navigator.pop(context);
  @override
  void dispose() {
    request++;
    audio?.stop();
    audio?.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  /// How Russian is written: the app's choice for the course.
  ScriptDisplay get script => widget.prefs.script;

  /// [s] in the letters the learner reads. Every label of the notebook goes
  /// through here, so a Russian word is never left in letters they did not
  /// choose. French, figures and punctuation come out as they went in.
  String w(String s) => cityLabel(script, s);

  /// A Russian line with its other writing under it, when the learner reads
  /// both: the same two lines as in the lessons.
  List<Widget> written(String ru, {double size = 19, bool heading = false}) {
    final form = cityLine(script, ru);
    return [
      Text(
        form.lead,
        style: heading ? displayStyle(size: size, color: ink) : TextStyle(fontSize: size, fontWeight: FontWeight.bold, color: ink),
      ),
      if (form.under case final under?) Text(under, style: const TextStyle(fontSize: 14, color: _text, height: 1.3)),
    ];
  }

  Widget title(String s, {double size = 21}) => Text(
    w(s),
    style: displayStyle(size: size, color: ink),
  );
  Widget desc(String s) => Text(w(s), style: const TextStyle(fontSize: 14, color: _text, height: 1.36));
  Widget cap(String s) => Text(
    w(s),
    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _main),
  );
  Widget line(String s, IconData icon, VoidCallback? tap, {String? sub, Color color = _main, Widget? trailing}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: color.withValues(alpha: .1), foregroundColor: color, radius: 20, child: Icon(icon, size: 21)),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title(s, size: 16), if (sub != null) desc(sub)]),
              ),
              const SizedBox(width: 4),
              if (trailing != null) trailing else if (tap != null) const Icon(Icons.chevron_right_rounded, color: _text),
            ],
          ),
        ),
      ),
    );
  }

  Widget action(String s, VoidCallback? tap, {IconData icon = Icons.arrow_forward_rounded, bool soft = false}) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: soft ? const Color(0xffe7e3fc) : purple,
      foregroundColor: soft ? _main : Colors.white,
      disabledBackgroundColor: const Color(0xffe8e6ee),
      disabledForegroundColor: _text,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    ),
    onPressed: tap,
    icon: Icon(icon, size: 19),
    label: Text(
      w(s),
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
  );
  Widget box(List<Widget> rows, {Color color = Colors.white}) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
    child: stack(rows),
  );
  Widget stack(List<Widget> rows, {double gap = 9}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, w) in rows.indexed) ...[if (i > 0) SizedBox(height: gap), w],
    ],
  );
  Widget chips(List<String> labels, int value, ValueChanged<int> changed) => Wrap(
    spacing: 6,
    runSpacing: 5,
    children: [
      for (final (i, name) in labels.indexed)
        ChoiceChip(
          showCheckmark: false,
          selected: i == value,
          label: Text(
            w(name),
            style: TextStyle(fontWeight: FontWeight.w600, color: i == value ? Colors.white : ink, fontSize: 13),
          ),
          selectedColor: _main,
          backgroundColor: Colors.white,
          onSelected: (_) => changed(i),
          side: BorderSide.none,
        ),
    ],
  );
  Widget hero(String over, String main, String sub) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(21),
      gradient: const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [_night, Color(0xff5741b9)]),
    ),
    child: stack([
      Text(
        w(over),
        style: const TextStyle(color: Color(0xffffda87), fontWeight: FontWeight.bold, fontSize: 13),
      ),
      Text(w(main), style: displayStyle(size: 24, color: Colors.white)),
      Text(w(sub), style: const TextStyle(color: Color(0xffeeeaff), height: 1.32, fontSize: 14)),
    ]),
  );
  // The line is written the way the learner reads Russian, at once: the
  // Latin letters used to wait for « Traduire », which left a learner who
  // reads them with a line they could not read.
  Widget prompt(String ru, String fr, {bool reveal = false}) => box([
    ...written(ru),
    if (gloss || reveal) desc(fr),
    Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          tooltip: 'Réécouter',
          onPressed: () => read(ru),
          icon: Icon(playing ? Icons.graphic_eq : Icons.volume_up_rounded, color: _main),
        ),
        TextButton.icon(onPressed: () => read(ru, slow: true), icon: const Icon(Icons.slow_motion_video), label: const Text('Lent')),
        if (!reveal)
          TextButton(
            onPressed: () {
              gloss = !gloss;
              if (b.active != null && page == Panel.clue) b.assisted = true;
              refresh();
            },
            child: Text(gloss ? 'Masquer' : 'Traduire'),
          ),
      ],
    ),
  ]);
  Widget field(String placeholder, {ValueChanged<String>? onChanged, VoidCallback? done, bool name = false}) => TextField(
    controller: input,
    onChanged: onChanged,
    onSubmitted: (_) => done?.call(),
    style: const TextStyle(color: ink),
    maxLength: name ? 22 : 240,
    decoration: InputDecoration(
      hintText: w(placeholder),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
  String get heading => switch (page) {
    Panel.address => 'Mon appartement',
    Panel.inbox => 'Courrier',
    Panel.service => world.nearbyShop!.label,
    Panel.journal => 'Carnet',
    Panel.map => 'Plan de Moscou',
    Panel.person => who.label,
    Panel.activity => who.profile.play,
    Panel.projects => 'Mes projets',
    Panel.missions => 'Missions',
    Panel.detail => 'Histoire',
    Panel.play || Panel.clue => 'Dans la ville',
    Panel.album => 'Souvenirs',
    Panel.wardrobe => 'Collection',
    Panel.review => 'En mémoire',
    Panel.ending => 'La première',
    Panel.reward => 'Mission terminée',
  };
  @override
  Widget build(BuildContext context) {
    final body = switch (page) {
      Panel.address => [
        hero('Мой дом', 'Étangs propres', 'Votre appartement est à droite du parc. Rejoignez la porte verte МОЙ ДОМ pour entrer.'),
        desc('À l’intérieur, approchez-vous des objets pour les utiliser. Dans Aménager, déplacez et tournez vos meubles.'),
        action('Me guider chez moi', () => Navigator.pop(context, const Trip(1, guide: StreetShop.home)), icon: Icons.home_outlined),
        title('Magasin de meubles'),
        desc('À gauche du Marché de l’Horloge, cherchez МЕБЕЛЬ. Commandez en russe pour recevoir vos achats chez vous.'),
        action('Me guider au magasin', () => Navigator.pop(context, const Trip(2, guide: StreetShop.furniture)), icon: Icons.storefront, soft: true),
      ],
      Panel.inbox => inbox(),
      Panel.service => service(world.nearbyShop!),
      Panel.journal => home(),
      Panel.map => map(),
      Panel.person => person(),
      Panel.missions => browse(),
      Panel.detail => detail(),
      Panel.clue => clue(),
      Panel.play => play(),
      Panel.projects => projects(),
      Panel.activity => activity(),
      Panel.wardrobe => wardrobe(),
      Panel.album => album(),
      Panel.review => review(),
      Panel.ending => ending(),
      Panel.reward => finale(),
    };
    final compact = [Panel.clue, Panel.play, Panel.activity, Panel.review, Panel.ending].contains(page);
    return Theme(
      data: ThemeData.light(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: purple, primary: _main),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (compact ? 0.61 : .87)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 9, 5),
                  child: Row(
                    children: [
                      if (page != Panel.journal)
                        IconButton(
                          tooltip: 'Carnet',
                          icon: const Icon(Icons.menu_book_rounded, color: _main),
                          onPressed: () => open(Panel.journal),
                        ),
                      Expanded(
                        child: Text(
                          w(heading),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: displayStyle(size: 18, color: ink),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(color: const Color(0xffffe3a3), borderRadius: BorderRadius.circular(32)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          child: Text(
                            '${b.balance} ₽',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xff764505)),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Fermer',
                        onPressed: back,
                        icon: const Icon(Icons.close, color: ink),
                      ),
                    ],
                  ),
                ),
                if (pending) const LinearProgressIndicator(),
                if (message.isNotEmpty)
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: Container(
                      key: ValueKey(amiss ? 'moscow-retry' : 'moscow-ok'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                      color: amiss ? const Color(0xffffe4e1) : const Color(0xffdef8ed),
                      child: Row(
                        children: [
                          Icon(
                            amiss ? Icons.replay_rounded : Icons.check_circle_rounded,
                            size: 19,
                            color: amiss ? const Color(0xff9c2336) : const Color(0xff0a7a5f),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              w(message),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, color: amiss ? const Color(0xff9c2336) : const Color(0xff075947), fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 5, 16, 22), child: stack(body, gap: 10)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> home() {
    final a = b.active;
    return [
      hero(
        '${b.rank}  ·  ${b.xp} XP     /     ${b.done.length} sur 360',
        zones[b.zone],
        '${count(b.weekdays.length, 'jour')} de pratique cette semaine. ${b.weekdays.length >= 3 ? 'Rendez-vous du quartier réussi !' : 'À votre rythme, sans perdre vos souvenirs.'}',
      ),
      if (a == null) ...[
        line('Balade libre', Icons.directions_walk_rounded, back, sub: 'Aucune mission en cours. Parlez aux passants, jouez ou explorez.', color: _teal),
        if (b.suggestions.firstOrNull case final idea?) ...[cap('Mission conseillée'), missionCard(idea)],
      ] else ...[
        missionCard(a),
        action(
          // A replay is for fun and is not kept: do not promise a saved step.
          b.replay ? 'Arrêter de rejouer' : 'Mettre en pause',
          () {
            final again = b.replay;
            b.pause();
            refresh(again ? 'Partie rejouée arrêtée. Bonne balade !' : 'Étape sauvegardée. Bonne balade !');
          },
          icon: b.replay ? Icons.stop_rounded : Icons.pause_rounded,
          soft: true,
        ),
      ],
      line('Missions', Icons.auto_stories_rounded, () => open(Panel.missions), sub: '${b.progress}   /   ${b.paused.length} en pause'),
      line('Mon appartement', Icons.chair_outlined, () => open(Panel.address), sub: 'Мой дом · Adresse et magasin de meubles', color: _teal),
      line('Mes projets', Icons.storefront_rounded, () => open(Panel.projects), sub: 'Créer et faire grandir une activité'),
      line(
        'Messages et invitations',
        Icons.mail_outline_rounded,
        () => open(Panel.inbox),
        sub: b.surprise == null ? 'Nouvelles des voisins et fêtes du quartier' : 'Une rencontre inattendue vous attend !',
      ),
      line(
        'Souvenirs et amitiés',
        Icons.photo_library_outlined,
        () => open(Panel.album),
        sub: '${count(b.friends.length, 'rencontre')} · ${count(b.reviews.length, 'phrase')} à retrouver',
      ),
      line('Collection', Icons.backpack_outlined, () => open(Panel.wardrobe), sub: '${count(b.collection.length, 'objet')} · Modifier ma tenue'),
      if (b.atEvent) eventCard(),
      if (b.animal.isEmpty)
        line(
          'Un dessin dans le ciel',
          Icons.auto_awesome,
          () => go(4, to: Neighbor.inga, open: Panel.activity),
          sub: 'Inga vous attend au parc Orbite.',
        )
      else
        line(
          'Mon ciel de Moscou',
          Icons.auto_awesome,
          () => go(b.memo['sewn'] == null ? 3 : 8, to: b.memo['sewn'] == null ? Neighbor.zoya : Neighbor.marina, open: Panel.activity),
          sub: b.memo['sewn'] == null ? 'Montrer la carte à Zoya' : 'Rencontrer Marina sur le quai',
        ),
      desc('Progression locale sur cet appareil. Les événements reviennent. Le soir, chaque quartier fait la fête.'),
    ];
  }

  Widget eventCard() {
    final n = eventHosts[b.zone];
    return line(
      eventTitles[b.zone],
      Icons.celebration,
      () => go(b.zone, to: n, open: Panel.activity),
      color: _teal,
      sub: b.events.contains(b.zone) ? 'Fête du jour · souvenir conservé' : 'Fête du quartier · Avec ${n.label} · +45 ₽',
    );
  }

  List<Widget> map() {
    final residents = Neighbor.values.where((v) => v.district == region && b.known(v));
    final locked = b.placeLock(region);
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: AspectRatio(
          aspectRatio: 1.5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/games/moscow-map.webp', fit: BoxFit.cover),
              for (final (i, id) in cityGrid.indexed)
                Align(
                  alignment: Alignment((i % 3 - 1) * .72, (i ~/ 3 - 1) * .7),
                  child: IconButton(
                    tooltip: zones[id],
                    onPressed: () {
                      region = id;
                      refresh();
                    },
                    icon: Container(
                      width: 33,
                      height: 33,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: id == region ? const Color(0xffffcf69) : _night,
                        shape: BoxShape.circle,
                        border: Border.all(color: id == b.zone ? const Color(0xff55e6b8) : Colors.white, width: id == b.zone ? 3 : 1.5),
                      ),
                      child: b.placeLock(id) != null
                          ? Icon(Icons.lock, size: 16, color: id == region ? ink : Colors.white)
                          : Text(
                              '${i + 1}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: id == region ? ink : Colors.white),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      title('${cityGrid.indexOf(region) + 1} · ${zones[region]}'),
      desc(highlights[region]),
      for (final shop in StreetShop.values.where((s) => s.zone == region)) cap('${shop.sign} · ${shop.label} · ${shop.direction}'),
      if (b.doorLock(region) case final reason?) desc('${venues[region]} · $reason'),
      if (locked != null)
        line('Quartier verrouillé', Icons.lock_outline, null, sub: locked)
      else if (region != b.zone || world.inside)
        action('Voyager ici · Gratuit', () => go(region), icon: Icons.tram_rounded)
      else
        cap('Vous êtes ici · Marchez jusqu’au bord du quartier pour traverser.'),
      if (residents.isNotEmpty && locked == null) ...[
        title('Retrouver quelqu’un', size: 17),
        for (final n in residents) line(n.label, Icons.person_outline_rounded, () => go(region, to: n), sub: '${n.profile.job} · ${n.profile.play}'),
      ],
    ];
  }

  List<Widget> person() {
    final a = b.active;
    return [
      hero('${who.profile.job}  ·  ${b.friendship(who)}', who.label, who.profile.bio),
      if (a != null && a.who == who && a.zone == b.zone) missionCard(a),
      action(who.profile.play, () => open(Panel.activity), icon: Icons.auto_awesome),
      if (b.bond(who) >= 4)
        line(
          'Une confidence',
          Icons.favorite_rounded,
          () => go(who.district, to: who, open: Panel.activity),
          sub: '${who.label} vous invite à revenir pour la fête de ${zones[who.district]}.',
        ),
      if (partners.contains(who)) line('Notre projet', Icons.storefront, () => open(Panel.projects)),
      title('Histoires disponibles', size: 17),
      for (final m in b.available.where((m) => m.who == who)) missionCard(m),
      action('Reprendre la conversation', back, soft: true, icon: Icons.forum_outlined),
    ];
  }
}
