import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/audio/ambience.dart';
import '../../../core/audio/clip_player.dart';
import '../../../core/audio/clip_player_provider.dart';
import '../../../core/backend/moscow_usage.dart';
import '../../../core/layout/motion.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/learner_store.dart';
import '../../../core/theme/typography.dart';
import 'apartment.dart';
import 'city_book.dart';
import 'city_controls.dart';
import 'dialogue.dart';
import 'journal.dart';
import 'conversation.dart';
import 'neighborhood.dart';
import 'preferences.dart';
import 'projection.dart';
import 'street.dart';
import 'street_marks.dart';
import 'stage.dart';
part 'home_actions.dart';

class MoscowScreen extends ConsumerStatefulWidget {
  const MoscowScreen({super.key});
  @override
  ConsumerState<MoscowScreen> createState() => _MoscowScreenState();
}

class _MoscowScreenState extends ConsumerState<MoscowScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final world = Neighborhood(movement: prefs.movement);
  final buffer = FaceBuffer();
  late final CitySettings prefs;
  late final CityBook book;
  late final ValueNotifier<DateTime?> usage;
  DateTime? shown;
  Future<void> _showBudget() async {
    final reset = usage.value;
    if (reset == null || shown == reset || !reset.isAfter(DateTime.now())) return;
    shown = reset;
    _stop();
    final saved = await book.checkpoint().catchError((_) => false);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Limite mensuelle de l’IA atteinte'),
        content: Text(
          '${saved ? "Progression sauvegardée sur cet appareil." : "Impossible de sauvegarder sur cet appareil."} ${restMessage(reset, DateTime.now())}',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Continuer la balade'))],
      ),
    );
  }

  Phrase? practice;
  // Words of [practice] the learner already produced in the Carnet.
  int practiceDone = 0;
  double lastHud = 0, walked = 0;
  late final Timer clock;
  StreetShop? shop, guide;
  Timer? captionTimer;
  String? caption;
  Fixture? closest;
  bool byWindow = false, resting = false;

  void _showCaption(String sentence) {
    caption = sentence;
    captionTimer?.cancel();
    captionTimer = Timer(const Duration(seconds: 4), () => setState(() => caption = null));
  }

  void _repaintHome() {
    setState(_sync);
    _updateTicker();
  }

  final random = math.Random();
  // Seconds of walking before the next unexpected event is tried.
  late int inviteAfter = 35 + random.nextInt(50);
  void _updateClock() {
    if (!mounted || paused) return;
    book.updateClock(DateTime.now());
    world
      ..lighting = book.light
      ..weather = book.weather
      ..festival = book.atEvent ? 1 : 0;
    world.refreshSky();
  }

  int? edge;
  bool door = false, counter = false;
  late final Ticker ticker;
  late final AmbienceController sounds;
  late final ClipPlayer? replies;
  bool get autoVoice => prefs.autoVoice ?? ref.read(appStateProvider).learner.readAloud;
  final conversation = GlobalKey<StreetConversationState>();
  Neighbor? speaking;
  late Neighbor? nearby = world.nearest;
  Duration last = Duration.zero;
  double nextFrame = 0;
  int frameRate = 0;
  bool paused = false, menu = false;
  int? pointer;
  Offset? tap;
  // A second finger on the main button while the first one steers.
  int? press;
  Offset? pressAt;
  // The closing screen of a mission that ended while the page was hidden.
  Panel? owed;
  // Every direction key still held, oldest first. Two keys walk diagonally,
  // and releasing one keeps the other going.
  final held = <PhysicalKeyboardKey>[];
  // Where the finger went down and where it is now, once it has left the
  // dead zone. The stick was invisible: nothing showed it had been grabbed.
  final thumb = ValueNotifier<(Offset, Offset)?>(null);
  final streetFocus = FocusNode(debugLabel: 'moscow-street');
  String? toast;
  bool toastInbox = false;
  // The mission offered in free roam. Refreshed with the rest of the HUD.
  Adventure? idea;
  Timer? toastTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    prefs = CitySettings.load(ref.read(learnerStoreProvider));
    book = CityBook(ref.read(learnerStoreProvider));
    replies = ref.read(clipPlayerFactoryProvider)?.call();
    world.visit(book.zone);
    clock = Timer.periodic(const Duration(minutes: 1), (_) => _updateClock());
    _sync();
    ticker = createTicker(_step);
    sounds = AmbienceController(ref.read(ambienceLoopFactoryProvider), gain: .14);
    _ambience();
    usage = ref.read(moscowUsageProvider)..addListener(_showBudget);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _showBudget();
      if (mounted) await _welcome();
    });
  }

  bool get _mouse => WidgetsBinding.instance.mouseTracker.mouseIsConnected;

  // Say once what the game is for and how to move. Nothing on the street
  // explained either before the first drag.
  Future<void> _welcome() async {
    if (book.memo['intro'] != null || menu || !canVisitMoscow(ref.read(appStateProvider).activeCourse)) return;
    _stop();
    menu = true;
    _updateTicker();
    Widget row(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 21, color: purple),
          const SizedBox(width: 11),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.32))),
        ],
      ),
    );
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bienvenue à Moscou'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Promenez-vous, parlez russe avec les habitants et aidez-les. Chaque mission terminée fait avancer votre histoire.'),
                row(LucideIcons.footprints, _mouse ? '$movementHint $keyboardHint' : movementHint),
                row(LucideIcons.messageCircleMore, 'Approchez-vous d’un habitant, puis touchez «\u00A0Parler à…\u00A0».'),
                row(Icons.lightbulb_outline_rounded, 'L’encadré en haut de l’écran indique toujours quoi faire ensuite.'),
                row(LucideIcons.settings, 'Dans Réglages, «\u00A0Liberté de parole\u00A0» règle l’aide\u00A0: de «\u00A0Un mot\u00A0» à «\u00A0Libre\u00A0».'),
              ],
            ),
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Commencer'))],
      ),
    );
    book.memo['intro'] = '1';
    book.save();
    if (!mounted) return;
    menu = false;
    _updateTicker();
    _refocus();
  }

  // A sheet, a dialog or a typed reply takes the keyboard focus. Hand it
  // back to the street, or the arrow keys stop walking.
  void _refocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && speaking == null && !menu) streetFocus.requestFocus();
    });
  }

  void _ambience() {
    if (world.flat != null || paused || !prefs.sound || !ref.read(appStateProvider).learner.placeSounds) {
      sounds.stop();
      return;
    }
    sounds.play(switch (speaking) {
      Neighbor.dima => Ambience.cafe,
      Neighbor.valentina => Ambience.market,
      Neighbor.olga => Ambience.park,
      _ => Ambience.street,
    });
  }

  void _updateTicker() {
    final active = !paused && !menu && (world.moving || (!world.reduced && world.flat == null));
    if (active == ticker.isActive) return;
    if (active) {
      last = Duration.zero;
      frameRate = 0;
      ticker.start();
    } else {
      ticker.stop();
    }
  }

  void _step(Duration elapsed) {
    final delta = (elapsed - last).inMicroseconds * 1e-6;
    final fps = world.moving ? (prefs.saver ? 30 : 60) : (prefs.saver ? 20 : 30);
    final now = elapsed.inMicroseconds * 1e-6;
    // Carry fractional frame time across 90/120 Hz display ticks. Rebase
    // immediately on movement, release or a stall instead of catching up.
    if (delta <= 0 || frameRate == fps && now + .0003 < nextFrame) return;
    final interval = 1 / fps;
    if (frameRate != fps || now - nextFrame + .0003 >= interval) nextFrame = now;
    frameRate = fps;
    nextFrame += interval;
    last = elapsed;
    world.tick(delta);
    _updateTicker();
    if (speaking != null) return;
    if (world.moving && !world.inside) {
      walked += delta.clamp(0, .2);
      if (walked >= inviteAfter) {
        // Count again from here. A try that was refused (one still waiting,
        // or today's already given) used to be the only one of the visit.
        walked = 0;
        inviteAfter = 35 + random.nextInt(50);
        // An event this version does not know would wait for ever.
        if (book.surprise case final s? when s < 0 || s >= encounters.length) book.closeInvite(solved: false);
        final choices = [
          for (int i = 0; i < encounters.length; i++)
            if (book.memo['lastEncounter'] != '$i' && (i != 2 || book.weather == 1)) i,
        ];
        if (book.invite(choices[random.nextInt(choices.length)])) {
          _notice('Un imprévu en ville !', inbox: true);
        }
      }
    }
    final next = world.nearest;
    final update = (guide != null || book.active != null) && (world.moving || book.step != 1 || world.guiding) && world.time - lastHud > .15;
    if (world.furniture != closest ||
        world.atWindow != byWindow ||
        resting != (world.resting != null) ||
        shop != world.nearbyShop ||
        next != nearby ||
        edge != world.edge ||
        door != world.entering ||
        counter != _atCounter ||
        update) {
      setState(_refreshHud);
    }
  }

  void _stop() {
    pointer = null;
    tap = null;
    press = null;
    thumb.value = null;
    held.clear();
    world.stop();
    if ((book.active != null || guide != null) && speaking == null && mounted) setState(_refreshHud);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    paused = state != AppLifecycleState.resumed;
    if (paused) {
      _stop();
      book.save();
    } else {
      _updateClock();
    }
    _updateTicker();
    _ambience();
    if (!paused && owed != null) {
      final page = owed!;
      owed = null;
      if (!menu) _journal(page);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sounds.stop();
    replies?.dispose();
    usage.removeListener(_showBudget);
    captionTimer?.cancel();
    toastTimer?.cancel();
    streetFocus.dispose();
    thumb.dispose();
    clock.cancel();
    ticker.dispose();
    world.dispose();
    super.dispose();
  }

  void _talk(Neighbor? who, {Phrase? line, int done = 0}) {
    if (who != null && autoVoice) prepareReplies(replies);
    practice = line;
    practiceDone = done;
    pointer = null;
    tap = null;
    thumb.value = null;
    held.clear();
    world.converse(who);
    setState(() {
      speaking = who;
      nearby = world.nearest;
    });
    _updateTicker();
    _ambience();
    if (who == null) _refocus();
  }

  bool get _atCounter {
    final j = book.homeBusiness;
    if (j < 0 || world.inside || book.stages[j + 1] == null) return false;
    final stall = book.zone == 1 ? const Offset(4.05, 4.33) : const Offset(-4.6, 5.3);
    return (world.player.pos - stall).distance < 2.6;
  }

  void _refreshHud() {
    nearby = world.nearest;
    lastHud = world.time;
    door = world.entering;
    edge = world.edge;
    counter = _atCounter;
    closest = world.furniture;
    byWindow = world.atWindow;
    resting = world.resting != null;
    shop = world.nearbyShop;
    if (guide == shop) guide = null;
  }

  void _sync() {
    final a = book.active;
    final target = a != null && a.zone == world.zone && !world.inside && book.step == 1;
    world
      ..lighting = book.light
      ..weather = book.weather
      ..festival = book.atEvent ? 1 : 0
      ..decoration = book.decor
      ..sky = book.memo['sky'] ?? ''
      ..poster = book.memo['ending'] ?? book.memo['poster'] ?? ''
      ..patch = book.patch
      ..shops = book.shops
      ..signs = book.signs
      ..object = target && a.collect ? a.item : ''
      ..treasure = target ? a.target : null
      ..leader = target && a.follow ? a.who : null
      ..destination = target && a.follow ? a.target : null
      // The person a step needs stays put. The errand step is the only one
      // that sends the player somewhere else.
      ..awaited = a != null && a.zone == world.zone && !world.inside && book.step != 1 ? a.who : null;
    // A paused story comes first: it is the one the player already chose.
    idea = book.paused.keys.map((id) => adventures[id - 1]).firstOrNull ?? book.suggestions.firstOrNull;
    _refreshHud();
    world.sceneRevision++;
    world.stop();
  }

  // A snack bar with an action never times out in this Flutter version, and
  // it sat on the talk button and followed the player into the shops. Keep
  // notices in the street layer, under the next-step card.
  void _notice(String text, {bool inbox = false}) {
    toastTimer?.cancel();
    toastTimer = Timer(Duration(seconds: inbox ? 9 : 6), () {
      if (mounted) setState(() => toast = null);
    });
    if (!mounted) return;
    setState(() {
      toast = text;
      toastInbox = inbox;
    });
  }

  void _dismissToast() {
    toastTimer?.cancel();
    if (toast != null) setState(() => toast = null);
  }

  Widget _toast(String text) => Positioned(
    top: 158,
    left: 16,
    right: 16,
    child: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 410),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Material(
              key: const ValueKey('moscow-notice'),
              color: const Color(0xed251d50),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                      child: Text(
                        text,
                        style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.3),
                      ),
                    ),
                  ),
                  if (toastInbox)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: const Color(0xffffdc84)),
                      onPressed: () {
                        _dismissToast();
                        _journal(Panel.inbox);
                      },
                      child: const Text('Courrier', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  IconButton(
                    tooltip: 'Fermer le message',
                    onPressed: _dismissToast,
                    icon: const Icon(Icons.close, color: Colors.white, size: 19),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _travel(Trip trip) {
    final lock = book.placeLock(trip.zone) ?? (trip.inside ? book.doorLock(trip.zone) : null);
    if (lock != null) {
      _notice(lock);
      setState(_sync);
      _updateTicker();
      return;
    }
    guide = trip.guide;
    if (guide != null && world.zone == trip.zone && !world.inside) {
      if (speaking != null) _talk(null);
      _repaintHome();
      return;
    }
    final resident = trip.to;
    // Reopen a spoken exercise in place without moving either character.
    if (resident != null && world.zone == trip.zone && (speaking == resident || (world.people.containsKey(resident) && world.reachable(resident)))) {
      _talk(resident, line: trip.practice, done: trip.done);
      if (trip.open case final panel?) _journal(panel);
      return;
    }
    final findOnFoot = resident != null && !book.known(resident);
    if (findOnFoot && world.zone == trip.zone && !world.inside) {
      if (speaking != null) _talk(null);
      setState(_sync);
      _updateTicker();
      _notice('Cherchez ${resident.label} à pied · ${resident.profile.job}');
      return;
    }
    if (speaking != null) _talk(null);
    _stop();
    final a = book.active;
    book.zone = trip.zone;
    book.save();
    world.visit(trip.zone, interior: trip.inside, edgeFrom: trip.edge, visitor: a?.zone == trip.zone ? a?.who : null);
    _ambience();
    if (trip.storefront && book.homeBusiness >= 0) {
      world.player.pos = book.zone == 1 ? const Offset(4.13, 2.2) : const Offset(-4.58, 3.1);
    }
    if (resident != null && !findOnFoot) world.approach(resident);
    setState(_sync);
    _updateTicker();
    // Let any previous microphone session dispose before a new encounter.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || menu) return;
      if (findOnFoot) {
        _notice('Cherchez ${resident.label} à pied · ${resident.profile.job}');
        return;
      }
      if (trip.to case final n?) {
        if (world.people.containsKey(n)) _talk(n, line: trip.practice, done: trip.done);
      }
      if (trip.open case final panel?) _journal(panel);
    });
  }

  Future<void> _journal(Panel page, {String? spoken, bool helped = false, Adventure? story}) async {
    if (menu || paused) return;
    if (!(conversation.currentState?.openSettings() ?? true)) return;
    _stop();
    final active = book.active, step = book.step;
    menu = true;
    _updateTicker();
    // What the sheet wants said on the street once it has closed, such as a
    // reward. A message set just before closing was never seen.
    String? said;
    final trip = await showModalBottomSheet<Trip>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xfff5f4fc),
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => CityJournal(book, world, prefs, page, who: speaking, spoken: spoken, withHelp: helped, story: story, announce: (text) => said = text),
    );
    if (!mounted) return;
    menu = false;
    if (said case final text?) {
      // Step back from the close-up so the street, and Ryzhik, are in view.
      if (speaking != null && trip == null) _talk(null);
      _notice(text);
    }
    if (trip != null) {
      _travel(trip);
      _refocus();
      return;
    }
    if (speaking != null && (book.active != active || step != book.step)) _talk(null);
    setState(_sync);
    _updateTicker();
    _refocus();
  }

  void _turn(String? drink, bool assisted) {
    final n = speaking;
    if (n == null) return;
    book.chat(n, drink: drink);
    final a = book.active;
    if (a != null && book.step == 2 && a.who == n && practice?.ru == a.ru) {
      book.assisted |= assisted;
      book.advance();
      // Saying the phrase out loud was the last thing asked. It used to
      // lead to one more sheet whose only button was « Terminer ».
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || speaking != n || menu) return;
        _talk(null);
        // Behind another window or app the sheet cannot open: it used to
        // be dropped. Keep it for the return.
        if (paused) {
          owed = Panel.reward;
        } else {
          _journal(Panel.reward);
        }
      });
    } else if (practice != null) {
      final said = practice!.ru;
      final trick = const {'Дай лапу!': 'paw', 'Прыгай!': 'jump', 'Апорт!': 'fetch'}[said];
      if (n == Neighbor.olga && trick != null) {
        world.trick = trick;
        world.trickStart = world.time;
        book.memo['trick'] = trick;
        // Olga's gift of the day, the same one as in her Activités.
        if (book.gift(n)) book.earn(n, 25);
      } else if (n == Neighbor.inga && ['Лису!', 'Кита!'].contains(said) ||
          n == Neighbor.zoya && book.animal.isNotEmpty && said == '${book.skyName}, пожалуйста.' ||
          n == Neighbor.marina && book.memo['sewn'] != null && said == '${book.skyName}!') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !menu && speaking == n) _journal(Panel.activity, spoken: said, helped: assisted);
        });
      }
    }
  }

  void _save() {
    if (speaking != null && autoVoice) prepareReplies(replies);
    unawaited(prefs.save(ref.read(learnerStoreProvider)));
    setState(() {});
  }

  Future<void> _settings() async {
    _stop();
    final canChange = conversation.currentState?.openSettings() ?? true;
    final previousLevel = prefs.level;
    final wasAutomatic = autoVoice;
    menu = true;
    _updateTicker();
    const origin = String.fromEnvironment('MOSCOW_GUEST_ORIGIN');
    final allowance = origin.isEmpty ? Future<MoscowAllowance?>.value() : readMoscowAllowance(ref.read(moscowClientProvider), Uri.parse(origin));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * .94),
      builder: (c) =>
          CitySettingsSheet(prefs, readAloud: ref.read(appStateProvider).learner.readAloud, allowance: allowance, allowLevel: canChange, changed: _save),
    );
    if (!mounted) return;
    menu = false;
    _updateTicker();
    _ambience();
    _refocus();
    conversation.currentState?.resumePrompt(changed: previousLevel != prefs.level || !wasAutomatic && autoVoice);
  }

  void _exit() {
    if (speaking != null) return;
    _stop();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/play');
    }
  }

  // By where the key sits, not by its letter: the four keys under the left
  // hand are Z Q S D on a French keyboard, where W and A did nothing.
  static Offset? _direction(PhysicalKeyboardKey k) => switch (k) {
    PhysicalKeyboardKey.arrowUp || PhysicalKeyboardKey.keyW => const Offset(0, -1),
    PhysicalKeyboardKey.arrowDown || PhysicalKeyboardKey.keyS => const Offset(0, 1),
    PhysicalKeyboardKey.arrowLeft || PhysicalKeyboardKey.keyA => const Offset(-1, 0),
    PhysicalKeyboardKey.arrowRight || PhysicalKeyboardKey.keyD => const Offset(1, 0),
    _ => null,
  };

  // Walk along the sum of the held keys. Opposite keys cancel out. Shift
  // runs: the keyboard could only ever walk.
  void _steer() {
    var v = Offset.zero;
    for (final k in held) {
      v += _direction(k)!;
    }
    if (v.distance < .5) {
      world.stop();
      if (mounted) setState(_refreshHud);
    } else {
      world.grab(Offset.zero);
      world.drag(v / v.distance * 50, digital: true, run: HardwareKeyboard.instance.isShiftPressed);
    }
    _updateTicker();
  }

  KeyEventResult _keys(FocusNode focus, KeyEvent event) {
    if (speaking != null || menu) return KeyEventResult.ignored;
    final k = event.logicalKey, at = event.physicalKey;
    if (at == PhysicalKeyboardKey.shiftLeft || at == PhysicalKeyboardKey.shiftRight) {
      if (held.isNotEmpty && event is! KeyRepeatEvent) _steer();
      return KeyEventResult.ignored;
    }
    if (event is KeyUpEvent) {
      if (!held.remove(at)) return KeyEventResult.ignored;
      _steer();
      return KeyEventResult.handled;
    }
    // A held key repeats. It is already walking.
    if (event is! KeyDownEvent) return held.contains(at) ? KeyEventResult.handled : KeyEventResult.ignored;
    if (pointer != null) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.keyE) {
      if (shop == StreetShop.home) {
        _threshold();
        return KeyEventResult.handled;
      }
      if (shop == StreetShop.furniture) {
        _roomMenu(store: true);
        return KeyEventResult.handled;
      }
      if (world.flat != null) {
        if (world.furniture != null || world.atWindow) {
          _interact(world.furniture ?? Fixture.walls);
        } else if ((world.player.pos - HomeLayout.entry).distance < 1.3) {
          // At the door, the key that came in goes back out, to the doorstep.
          _threshold();
        }
        return KeyEventResult.handled;
      }
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.keyE) {
      if (_main() case final main?) {
        _stop();
        main.run();
        return KeyEventResult.handled;
      }
    }
    if (_direction(at) == null) return KeyEventResult.ignored;
    if (!held.contains(at)) held.add(at);
    _steer();
    return KeyEventResult.handled;
  }

  // The same stick works over the street and the talk button. Give them
  // distinct hit regions so a tap on a resident always picks that person.
  //
  // [button]: the main button. A press there may slide as far as any other
  // button allows before it turns into steering (it was lost after 6 px,
  // the stick's dead zone, with nothing to show for it), and a second
  // finger can press it while the first one walks.
  Widget _stick({required Widget child, required ValueChanged<Offset> tapped, bool button = false}) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      if (!mounted || menu || speaking != null) return;
      if (pointer != null) {
        if (button && press == null) {
          press = e.pointer;
          pressAt = e.localPosition;
        }
        return;
      }
      streetFocus.requestFocus();
      held.clear();
      pointer = e.pointer;
      tap = e.localPosition;
      world.grab(e.position);
    },
    onPointerMove: (e) {
      if (!mounted) return;
      if (e.pointer == press) {
        if ((e.localPosition - pressAt!).distance > kTouchSlop) press = null;
        return;
      }
      if (e.pointer != pointer || speaking != null) return;
      if (tap != null) {
        final slid = (e.localPosition - tap!).distance;
        if (slid > (button ? kTouchSlop : Neighborhood.deadZone)) {
          tap = null;
        } else if (button) {
          return;
        }
      }
      world.drag(e.position);
      final box = tap == null ? context.findRenderObject() : null;
      thumb.value = box is RenderBox && world.origin != null ? (box.globalToLocal(world.origin!), box.globalToLocal(e.position)) : null;
      _updateTicker();
    },
    onPointerUp: (e) {
      if (!mounted) return;
      if (e.pointer == press) {
        final at = pressAt!;
        _stop();
        tapped(at);
        return;
      }
      if (e.pointer != pointer || speaking != null) return;
      final at = tap;
      _stop();
      if (at != null) tapped(at);
    },
    onPointerCancel: (e) {
      if (!mounted) return;
      if (e.pointer == press) press = null;
      if (pointer == e.pointer) _stop();
    },
    child: child,
  );

  // A tap on the person the mission is waiting for runs the mission, as the
  // main button does. Anyone else gets a chat.
  void _meet(Neighbor who) {
    final a = book.active;
    if (a != null && a.who == who && book.step != 1) {
      final lead = _lead(a);
      if (lead.ready) {
        lead.run();
        return;
      }
    }
    _talk(who);
  }

  Widget _walk() => Focus(
    focusNode: streetFocus,
    autofocus: true,
    onKeyEvent: _keys,
    onFocusChange: (active) {
      if (!active && held.isNotEmpty) _stop();
    },
    child: LayoutBuilder(
      builder: (context, box) => _stick(
        tapped: (at) {
          if (StreetCamera(box.biggest, world).hit(at, world) case final who?) _meet(who);
        },
        child: ExcludeSemantics(
          key: const ValueKey('moscow-street'),
          excluding: speaking != null,
          child: Semantics(
            container: true,
            label: world.flat != null ? 'Mon appartement. $movementHint' : 'Balade à Moscou. $movementHint Relâchez pour vous arrêter.',
            image: true,
            child: RepaintBoundary(
              child: StreetStage(
                world: world,
                look: prefs.look,
                saver: prefs.saver,
                child: CustomPaint(painter: MoscowStreet(world, prefs, buffer), size: box.biggest),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Where the running mission stands on the street: what its next step is
  /// called, where it happens and whether it can be done from here. The top
  /// card, the main button and the marker all read it, so they cannot
  /// disagree. The button used to offer small talk while the card asked for
  /// the mission, and the step of fetching an object had no button at all.
  _Lead _lead(Adventure a) {
    final name = a.who.label;
    if (book.step == 3) return _Lead('Terminer la mission', LucideIcons.check, () => _journal(Panel.reward), ready: true);
    final person = world.people[a.who];
    if (world.inside || book.zone != a.zone || person == null) {
      return _Lead('Rejoindre · ${zones[a.zone]}', Icons.tram_rounded, () => _travel(Trip(a.zone)));
    }
    if (book.step == 1) {
      final waiting = a.follow && (person.pos - a.target).distance > .65;
      final to = waiting ? person.pos : a.target;
      final ready = !waiting && (to - world.player.pos).distance < 1.7;
      return _Lead(
        waiting
            ? 'Suivre $name'
            : a.follow
            ? 'Arriver avec $name'
            : a.action,
        a.collect ? LucideIcons.hand : LucideIcons.flag,
        ready
            ? () {
                book.advance();
                setState(_sync);
              }
            : () => _journal(Panel.detail),
        to: to,
        height: waiting ? 2.5 : 1.3,
        ready: ready,
      );
    }
    final ready = world.reachable(a.who);
    final start = book.step == 0;
    return _Lead(
      !ready
          ? 'Retrouver $name'
          : start
          ? 'Écouter $name'
          : 'Répondre à $name',
      start ? LucideIcons.ear : LucideIcons.messageCircleMore,
      ready ? () => _journal(start ? Panel.clue : Panel.play) : () => _journal(Panel.detail),
      to: person.pos,
      height: 2.5,
      ready: ready,
    );
  }

  // The doors, shops, stalls and street corners within reach. Only one was
  // offered, door before corner, and a door's reach covers the middle of
  // the street's north end: the way on to the next district was hidden
  // behind « Entrer » for whoever walked straight up the street.
  List<_Offer> _places() {
    if (shop case final place?) {
      return [
        _Offer(place == StreetShop.home ? Icons.home_outlined : Icons.storefront, place.label, () {
          if (place == StreetShop.home) {
            _threshold();
          } else if (place == StreetShop.furniture) {
            _roomMenu(store: true);
          } else {
            _journal(Panel.service);
          }
        }),
      ];
    }
    // At home the door above is the way out. Enter or E away from it used
    // to leave through the venue exit below, into the middle of the street.
    if (world.flat != null) return const [];
    if (world.inside) return [_Offer(Icons.door_back_door, 'Sortir', () => _travel(Trip(book.zone)))];
    final next = edge == null ? null : neighborZone(book.zone, edge!);
    final shut = book.doorLock(book.zone) != null, closed = next != null && book.placeLock(next) != null;
    return [
      // Whoever walked to the very end of a street means to go on.
      if (next != null)
        _Offer(closed ? Icons.lock_outline : Icons.directions_walk, 'Traverser · ${zones[next]}', () => _travel(Trip(next, edge: edge)), locked: closed),
      if (counter) _Offer(Icons.storefront, book.signs[book.homeBusiness], () => _journal(Panel.projects)),
      if (door)
        _Offer(shut ? Icons.lock_outline : Icons.door_front_door, 'Entrer · ${venues[book.zone]}', () => _travel(Trip(book.zone, inside: true)), locked: shut),
    ];
  }

  // Everything that can be done from where the player stands, most wanted
  // first: the mission step when it can be done here, then the person in
  // front, then the door, shop or street corner.
  List<_Offer> _offers() {
    final a = book.active;
    final lead = a == null ? null : _lead(a);
    final mission = lead != null && lead.ready;
    final person = nearby;
    // The mission already speaks to this person. A second button for the
    // same face opened a chat instead, and looked like the way on.
    final same = mission && person == a!.who && (book.step == 0 || book.step == 2);
    final all = [
      if (mission) _Offer(lead.icon, lead.label, lead.run),
      if (person != null && !same) _Offer(LucideIcons.messageCircleMore, 'Parler à ${person.label}', () => _talk(person)),
      ..._places(),
    ];
    // What is locked is never the main button: it goes last, in white.
    return [...all.where((o) => !o.locked), ...all.where((o) => o.locked)];
  }

  /// What the main button does right now. A locked door is never the main
  /// action: it stays a white button that says why.
  _Offer? _main() {
    final first = _offers().firstOrNull;
    return first == null || first.locked ? null : first;
  }

  // One main action, always in the same place and the same purple. What else
  // is on offer sits above it in white. The second button used to move up
  // and down the screen depending on who stood nearby.
  Widget _dock() {
    final offers = _offers();
    if (offers.isEmpty) return const SizedBox.shrink();
    final main = offers.first.locked ? null : offers.first;
    final others = main == null ? offers : offers.sublist(1);
    return Positioned(
      bottom: 30,
      left: 18,
      right: 18,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (others.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final o in others)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, elevation: 3, minimumSize: const Size(0, 46)),
                      icon: Icon(o.icon, size: 20),
                      label: Text(o.label, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onPressed: o.run,
                    ),
                ],
              ),
            if (main != null) ...[
              if (others.isNotEmpty) const SizedBox(height: 10),
              Semantics(
                container: true,
                excludeSemantics: true,
                button: true,
                label: main.label,
                onTap: main.run,
                // A thumb resting here can still steer: only a tap presses.
                child: _stick(button: true, tapped: (_) => main.run(), child: PrimaryAction(main.icon, main.label, key: const ValueKey('moscow-main'))),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // The running mission, read at a glance: which step, what it asks and how
  // far. The distance used to hide behind a tap on the card.
  Widget _objective(Adventure a) {
    final lead = _lead(a);
    final delta = (lead.to ?? world.player.pos) - world.player.pos;
    final arrow = lead.to != null && !lead.ready;
    return Material(
      key: const ValueKey('moscow-next-step'),
      color: const Color(0xf3272250),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: lead.run,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 0, 9),
                child: Row(
                  children: [
                    if (arrow)
                      Transform.rotate(
                        angle: math.atan2(delta.dx, delta.dy) - world.yaw,
                        child: const Icon(Icons.arrow_upward_rounded, color: Color(0xffffdc84)),
                      )
                    else
                      Icon(lead.icon, color: lead.ready ? const Color(0xff74e9ca) : const Color(0xffffdc84), size: 22),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${math.min(book.step + 1, 3)}/3  ·  ${a.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Color(0xffded8ff)),
                          ),
                          Text(
                            '${lead.label}${arrow ? '  ·  ${delta.distance.ceil()} m' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Détails de la mission',
            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
            onPressed: () => _journal(Panel.detail),
          ),
        ],
      ),
    );
  }

  Widget _marker() => Positioned.fill(
    child: StreetMarker(world, () {
      if (guide case final place? when place.zone == world.zone && !world.inside) return (at: place.pos, height: 2.9, ready: false);
      final a = book.active;
      final lead = a == null || guide != null ? null : _lead(a);
      return lead?.to == null ? null : (at: lead!.to!, height: lead.height, ready: lead.ready);
    }),
  );

  Widget _thumb() => Positioned.fill(child: ThumbRing(thumb));

  // Free roam showed nothing at all, so a new player had no idea what to do.
  // Keep one next step in view, in the place and style of a running mission.
  Widget _nextStep() {
    final person = nearby;
    final newcomer = book.done.isEmpty && book.friends.isEmpty && book.paused.isEmpty;
    final story = newcomer ? null : idea;
    final String over, main;
    final VoidCallback run;
    if (newcomer) {
      over = 'Pour commencer';
      main = person != null ? 'Parlez à ${person.label}' : 'Approchez-vous d’un habitant pour lui parler';
      run = () => person != null ? _talk(person) : _notice(_mouse ? '$movementHint $keyboardHint' : movementHint);
    } else if (story != null) {
      over = '${book.paused.containsKey(story.id) ? 'Mission en pause' : 'Idée de mission'}  ·  ${story.who.label}';
      main = story.title;
      run = () => _journal(Panel.detail, story: story);
    } else {
      over = 'Balade libre';
      main = 'Choisir une mission dans le Carnet';
      run = () => _journal(Panel.missions);
    }
    return Material(
      key: const ValueKey('moscow-next-step'),
      color: const Color(0xf3272250),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: run,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 0, 9),
                child: Row(
                  children: [
                    Icon(newcomer ? LucideIcons.messageCircleMore : Icons.lightbulb_rounded, color: const Color(0xffffdc84)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            over,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Color(0xffded8ff)),
                          ),
                          Text(
                            main,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Toutes les missions',
            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
            onPressed: () => _journal(Panel.missions),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = ref.watch(appStateProvider.select((s) => s.activeCourse));
    if (!canVisitMoscow(course)) return const SizedBox.shrink();
    world.reduced = context.reduceMotion;
    _updateTicker();
    final who = speaking;
    // Preserve the canvas and positions throughout the encounter. Only the
    // interaction layer changes. Back always leaves the conversation first.
    final home = world.flat != null;
    return PopScope(
      canPop: who == null && !home,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && home) {
          _threshold();
          return;
        }
        if (!popped && speaking != null) _talk(null);
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ExcludeFocus(excluding: who != null, child: _walk()),
            ),
            if (!home && who == null) _marker(),
            if (who == null) _thumb(),
            if (home) _homeControls() else if (who == null) _dock(),
            if (home && caption != null) _homeCaption(caption!),
            if (!home && who == null && guide != null) _guide(guide!),
            if (!home && guide == null && who == null)
              Positioned(
                top: 73,
                left: 16,
                right: 16,
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 410),
                      child: book.active == null ? _nextStep() : _objective(book.active!),
                    ),
                  ),
                ),
              ),
            if (who == null && toast != null) _toast(toast!),
            if (who != null)
              StreetConversation(
                key: conversation,
                player: replies,
                person: who,
                course: course!,
                prefs: prefs,
                level: prefs.level,
                world: world,
                familiar: book.bond(who) > 0,
                usual: book.memo['drink'],
                practice: practice,
                done: practiceDone,
                keyboard: MediaQuery.viewInsetsOf(context).bottom > 0,
                onTurn: _turn,
                onLeave: () => _talk(null),
              ),
            Positioned(
              left: 10,
              right: 10,
              top: 14,
              child: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    if (who == null && MediaQuery.sizeOf(context).width < 378)
                      FilledButton(
                        onPressed: _exit,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: ink,
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: const SizedBox(
                          width: 54,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Quitter', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          ),
                        ),
                      )
                    else if (who == null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: ink,
                          elevation: 4,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 47),
                        ),
                        onPressed: _exit,
                        icon: const Icon(LucideIcons.x, size: 21),
                        label: Text('Quitter', style: displayStyle(size: 17, color: ink)),
                      ),
                    if (who != null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: ink,
                          elevation: 4,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 45),
                        ),
                        onPressed: () => _talk(null),
                        icon: const Icon(LucideIcons.footprints, size: 19),
                        label: Text('Repartir', style: displayStyle(size: 16, color: ink)),
                      ),
                    const Spacer(),
                    if (home)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: ink,
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: _threshold,
                        icon: const Icon(Icons.door_back_door_outlined),
                        label: const Text('Sortir'),
                      )
                    else if (who == null)
                      IconButton.filled(
                        tooltip: 'Plan de Moscou',
                        style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, elevation: 4, minimumSize: const Size.square(46)),
                        icon: const Icon(Icons.map_outlined),
                        onPressed: () => _journal(Panel.map),
                      ),
                    if (!home) ...[
                      const SizedBox(width: 6),
                      if (MediaQuery.sizeOf(context).width < 360 && who != null)
                        IconButton.filled(tooltip: 'Activités', onPressed: () => _journal(Panel.person), icon: const Icon(Icons.auto_awesome))
                      else
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xff4937b5),
                            foregroundColor: Colors.white,
                            elevation: 4,
                            minimumSize: const Size(0, 47),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: Icon(who == null ? Icons.menu_book_rounded : Icons.auto_awesome, size: 19),
                          label: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: who == null ? 60 : 115),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(who == null ? 'Carnet' : 'Activités', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            ),
                          ),
                          onPressed: () => _journal(who == null ? Panel.journal : Panel.person),
                        ),
                    ],
                    const SizedBox(width: 6),
                    IconButton.filled(
                      tooltip: 'Réglages',
                      style: IconButton.styleFrom(minimumSize: const Size.square(48), backgroundColor: Colors.white, foregroundColor: ink, elevation: 4),
                      icon: const Icon(LucideIcons.settings),
                      onPressed: _settings,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The next step of the running mission, as the street shows it.
class _Lead {
  const _Lead(this.label, this.icon, this.run, {this.to, this.height = 0, this.ready = false});
  final String label;
  final IconData icon;
  final VoidCallback run;
  // Where it happens in this district, and how high above the ground the
  // marker floats. Null when the step is in another district or anywhere.
  final Offset? to;
  final double height;
  // It can be done from where the player stands.
  final bool ready;
}

/// Something the player can do from here.
class _Offer {
  const _Offer(this.icon, this.label, this.run, {this.locked = false});
  final IconData icon;
  final String label;
  final VoidCallback run;
  final bool locked;
}
