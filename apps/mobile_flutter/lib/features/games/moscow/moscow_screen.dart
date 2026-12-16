import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/audio/ambience.dart';
import '../../../core/layout/motion.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/learner_store.dart';
import '../../../core/theme/typography.dart';
import 'city_controls.dart';
import 'conversation.dart';
import 'neighborhood.dart';
import 'preferences.dart';
import 'projection.dart';
import 'street.dart';
import 'stage.dart';

class MoscowScreen extends ConsumerStatefulWidget {
  const MoscowScreen({super.key});
  @override
  ConsumerState<MoscowScreen> createState() => _MoscowScreenState();
}

class _MoscowScreenState extends ConsumerState<MoscowScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final world = Neighborhood(movement: prefs.movement);
  final buffer = FaceBuffer();
  late final CitySettings prefs;
  late final Ticker ticker;
  late final AmbienceController sounds;
  final conversation = GlobalKey<StreetConversationState>();
  Neighbor? speaking;
  late Neighbor? nearby = world.nearest;
  Duration last = Duration.zero;
  bool paused = false, menu = false;
  int? pointer;
  Offset? tap;
  LogicalKeyboardKey? key;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    prefs = CitySettings.load(ref.read(learnerStoreProvider));
    ticker = createTicker(_step);
    sounds = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    _ambience();
  }

  void _ambience() {
    if (paused || !prefs.sound || !ref.read(appStateProvider).learner.placeSounds) {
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
    final active = !paused && !menu && (!world.reduced || world.moving);
    if (active == ticker.isActive) return;
    if (active) {
      last = Duration.zero;
      ticker.start();
    } else {
      ticker.stop();
    }
  }

  void _step(Duration elapsed) {
    final delta = (elapsed - last).inMicroseconds * 1e-6;
    final fps = prefs.saver || !world.moving ? 30 : 60;
    if (delta < 1 / fps - .0003) return;
    last = elapsed;
    world.tick(delta);
    _updateTicker();
    if (speaking != null) return;
    final next = world.nearest;
    if (next != nearby) setState(() => nearby = next);
  }

  void _stop() {
    pointer = null;
    tap = null;
    key = null;
    world.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    paused = state != AppLifecycleState.resumed;
    if (paused) _stop();
    _updateTicker();
    _ambience();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sounds.stop();
    ticker.dispose();
    world.dispose();
    super.dispose();
  }

  void _talk(Neighbor? who) {
    pointer = null;
    tap = null;
    key = null;
    world.converse(who);
    setState(() {
      speaking = who;
      nearby = world.nearest;
    });
    _updateTicker();
    _ambience();
  }

  void _save() {
    unawaited(prefs.save(ref.read(learnerStoreProvider)));
    setState(() {});
  }

  Future<void> _settings() async {
    _stop();
    final canChange = conversation.currentState?.openSettings() ?? true;
    menu = true;
    _updateTicker();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * .94),
      builder: (c) => CitySettingsSheet(prefs, allowLevel: canChange, changed: _save),
    );
    if (!mounted) return;
    menu = false;
    _updateTicker();
    _ambience();
  }

  void _exit() {
    if (speaking != null) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/play');
    }
  }

  KeyEventResult _keys(FocusNode focus, KeyEvent event) {
    if (speaking != null || menu) return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (event is KeyUpEvent && k == key) {
      _stop();
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent || pointer != null) return KeyEventResult.ignored;
    if ((k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.keyE) && nearby != null) {
      _talk(nearby);
      return KeyEventResult.handled;
    }
    final v = switch (k) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.keyW => const Offset(0, -50),
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.keyS => const Offset(0, 50),
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.keyA => const Offset(-50, 0),
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.keyD => const Offset(50, 0),
      _ => null,
    };
    if (v == null) return KeyEventResult.ignored;
    key = k;
    world.grab(Offset.zero);
    world.drag(v, digital: true);
    _updateTicker();
    return KeyEventResult.handled;
  }

  // The same stick works over the street and the talk button. Give them
  // distinct hit regions so a tap on a resident always picks that person.
  Widget _stick({required Widget child, required Neighbor? Function(Offset) pick}) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      if (pointer != null || menu || speaking != null) return;
      pointer = e.pointer;
      tap = e.localPosition;
      world.grab(e.position);
    },
    onPointerMove: (e) {
      if (e.pointer != pointer || speaking != null) return;
      if (tap != null && (e.localPosition - tap!).distance > Neighborhood.deadZone) tap = null;
      world.drag(e.position);
      _updateTicker();
    },
    onPointerUp: (e) {
      if (e.pointer != pointer || speaking != null) return;
      final who = tap == null ? null : pick(tap!);
      _stop();
      if (who != null) _talk(who);
    },
    onPointerCancel: (e) {
      if (pointer == e.pointer) _stop();
    },
    child: child,
  );

  Widget _walk() => Focus(
    autofocus: true,
    onKeyEvent: _keys,
    onFocusChange: (active) {
      if (!active && key != null) _stop();
    },
    child: LayoutBuilder(
      builder: (context, box) => _stick(
        pick: (at) => StreetCamera(box.biggest, world).hit(at, world),
        child: ExcludeSemantics(
          key: const ValueKey('moscow-street'),
          excluding: speaking != null,
          child: Semantics(
            container: true,
            label: 'Balade à Moscou. $movementHint Relâchez pour vous arrêter.',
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

  Widget _invite(Neighbor person) {
    final label = 'Parler à ${person.label}';
    return Positioned(
      bottom: 30,
      left: 18,
      right: 18,
      child: SafeArea(
        top: false,
        child: Center(
          child: Semantics(
            container: true,
            excludeSemantics: true,
            button: true,
            label: label,
            onTap: () => _talk(person),
            child: _stick(pick: (_) => person, child: PrimaryAction(LucideIcons.messageCircleMore, label)),
          ),
        ),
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
    return PopScope(
      canPop: who == null,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && speaking != null) _talk(null);
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ExcludeFocus(excluding: who != null, child: _walk()),
            ),
            if (who == null && nearby != null) _invite(nearby!),
            if (who != null) StreetConversation(key: conversation, person: who, course: course!, prefs: prefs, level: prefs.level, world: world),
            Positioned(
              left: 17,
              right: 17,
              top: 14,
              child: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    if (who == null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, elevation: 4, minimumSize: const Size(0, 47)),
                        onPressed: _exit,
                        icon: const Icon(LucideIcons.x, size: 21),
                        label: Text('Quitter', style: displayStyle(size: 17, color: ink)),
                      ),
                    if (who != null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, elevation: 4, minimumSize: const Size(0, 45)),
                        onPressed: () => _talk(null),
                        icon: const Icon(LucideIcons.footprints, size: 19),
                        label: Text('Repartir', style: displayStyle(size: 16, color: ink)),
                      ),
                    const Spacer(),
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
