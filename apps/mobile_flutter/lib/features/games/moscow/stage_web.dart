import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'neighborhood.dart';
import 'preferences.dart';

@JS('langQuestStage')
external _Stage _create(web.HTMLCanvasElement canvas, JSBoolean editor);

extension type _Stage(JSObject _) implements JSObject {
  external void render(JSString state);
  external void dispose();
  external JSString portrait(JSNumber setting);
}

Future<bool>? _loaded;
Future<bool> _load() async {
  final script = web.HTMLScriptElement()..src = Uri.base.resolve('moscow-scene.js?v=home3').toString();
  final ready = Completer<bool>();
  script.onload = ((web.Event e) => ready.complete(true)).toJS;
  script.onerror = ((web.Event e) => ready.complete(false)).toJS;
  web.document.head!.append(script);
  return ready.future;
}

/// The web scene only paints. Flutter owns the camera, collision, controls,
/// accessibility and dialogue state, also when WebGL is unavailable.
class StreetStage extends StatefulWidget {
  const StreetStage({super.key, required this.look, required this.child, this.world, this.saver = false, this.turn = false});
  final Look look;
  final Widget child;
  final Neighborhood? world;
  final bool saver, turn;
  @override
  State<StreetStage> createState() => _StreetStageState();
}

class _StreetStageState extends State<StreetStage> {
  _Stage? stage;
  bool failed = false;
  Size? size;
  @override
  void initState() {
    super.initState();
    widget.world?.addListener(_paint);
  }

  @override
  void didUpdateWidget(StreetStage old) {
    super.didUpdateWidget(old);
    if (old.world != widget.world) {
      old.world?.removeListener(_paint);
      widget.world?.addListener(_paint);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _paint();
    });
  }

  Future<void> _attach(Object element) async {
    final canvas = element as web.HTMLCanvasElement;
    canvas.style
      ..pointerEvents = 'none'
      ..width = '100%'
      ..height = '100%';
    if (!await (_loaded ??= _load())) {
      if (mounted) setState(() => failed = true);
      return;
    }
    if (!mounted) return;
    try {
      stage = _create(canvas, (widget.world == null).toJS);
      widget.world?.portrait = (setting) {
        if (!mounted || stage == null) return null;
        try {
          return stage!.portrait(setting.toJS).toDart;
        } catch (_) {
          return null;
        } finally {
          _paint();
        }
      };
      _paint();
      setState(() {});
    } catch (_) {
      _fallback();
    }
  }

  void _fallback() {
    stage?.dispose();
    stage = null;
    if (mounted && !failed) setState(() => failed = true);
  }

  void _paint() {
    if (stage == null || !mounted || size == null || size!.isEmpty) return;
    final world = widget.world;
    List<double> pose(Walker w) => [w.pos.dx, w.pos.dy, world!.poseYaw(w), w.stride];
    final camera = world == null ? null : StreetCamera(size!, world);
    try {
      stage!.render(
        jsonEncode({
          'w': size!.width,
          'h': size!.height,
          'saver': widget.saver,
          'turn': widget.turn,
          'look': widget.look.toJson(),
          if (world != null && camera != null) ...{
            'camera': [camera.heading, camera.focal, camera.horizon, camera.distance, camera.eye, camera.target.dx, camera.target.dy],
            'cast': [pose(world.player), ...world.people.values.map(pose)],
            'time': world.time,
            'zone': world.zone,
            'names': world.people.keys.map((n) => n.name).toList(),
            'inside': world.inside,
            if (world.roomScene != null) 'room': world.roomScene,
            if (world.resting case final f?) 'resting': f.name,
            'light': world.lighting,
            'weather': world.weather,
            'patch': world.patch,
            'sky': world.sky,
            'poster': world.poster,
            'trick': world.trick,
            'elapsed': world.time - world.trickStart,
            'festival': world.festival,
            'shops': world.shops,
            'services': [
              for (final shop in world.shopsHere) [shop.index, shop.sign, shop.pos.dx, -shop.pos.dy, shop.side, shop.name],
            ],
            'signs': world.signs,
            'decor': world.decoration,
            'item': world.object,
            if (world.treasure case final p?) 'goal': [p.dx, p.dy],
            'near': world.focus == null && world.nearest != null ? world.people.keys.toList().indexOf(world.nearest!) : null,
            'partner': world.focus == null ? null : world.people.keys.toList().indexOf(world.focus!),
            'focus': world.focusAmount,
            'voice': world.talking && !world.reduced ? world.voiceEnergy : 0,
          },
        }).toJS,
      );
    } catch (_) {
      _fallback();
    }
  }

  @override
  void dispose() {
    widget.world?.portrait = null;
    widget.world?.removeListener(_paint);
    stage?.dispose();
    stage = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return widget.child;
    return LayoutBuilder(
      builder: (context, box) {
        if (size != box.biggest) {
          size = box.biggest;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _paint();
          });
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            if (stage == null) widget.child,
            Positioned.fill(
              key: const ValueKey('street-canvas'),
              child: IgnorePointer(
                child: HtmlElementView.fromTagName(tagName: 'canvas', onElementCreated: _attach),
              ),
            ),
          ],
        );
      },
    );
  }
}
