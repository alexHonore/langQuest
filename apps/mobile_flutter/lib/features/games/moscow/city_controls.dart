import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/backend/moscow_usage.dart';
import '../../../core/theme/typography.dart';
import '../../../l10n/l10n.dart';
import '../../onboarding/script_choice.dart';
import 'characters.dart';
import 'preferences.dart';
import 'script.dart';
import 'stage.dart';

const purple = Color(0xff6654e8);
const ink = Color(0xff19172a);
const movementHint = 'Glissez le doigt pour marcher. Glissez plus loin pour courir.';
const keyboardHint = 'Au clavier : les flèches pour marcher, Maj pour courir, Entrée pour agir.';

class Freedom extends StatelessWidget {
  const Freedom(this.level, this.change, {super.key});
  final int level;
  final ValueChanged<int>? change;
  static const titles = ['Un mot', 'Choix courts', 'Guidé', 'Avec aide', 'Libre'];

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Liberté de parole', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Text(
              titles[level - 1],
              textAlign: TextAlign.end,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            void pick(double x) => change?.call((1 + 4 * ((x - 21) / (box.maxWidth - 42))).round().clamp(1, 5));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: change == null ? null : (d) => pick(d.localPosition.dx),
              onTapUp: change == null ? null : (d) => pick(d.localPosition.dx),
              child: SizedBox(
                height: 54,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 21),
                      child: LinearProgressIndicator(value: (level - 1) / 4, color: purple, backgroundColor: purple.withValues(alpha: .18), minHeight: 5),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (int j = 1; j <= 5; j++)
                          Semantics(
                            button: true,
                            selected: j == level,
                            label: '$j · ${titles[j - 1]}',
                            excludeSemantics: true,
                            onTap: change == null ? null : () => change!(j),
                            child: InkWell(
                              onTap: change == null ? null : () => change!(j),
                              borderRadius: BorderRadius.circular(30),
                              child: SizedBox(
                                width: 42,
                                height: 50,
                                child: Center(
                                  child: Container(
                                    width: 33,
                                    height: 33,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: j == level
                                          ? purple
                                          : j < level
                                          ? const Color(0xffe2ddff)
                                          : const Color(0xfff2f0fa),
                                      boxShadow: j == level
                                          ? [const BoxShadow(color: Colors.white, spreadRadius: 2), const BoxShadow(color: Color(0xffaa9ffb), spreadRadius: 4)]
                                          : null,
                                    ),
                                    child: Text(
                                      '$j',
                                      textScaler: TextScaler.noScaling,
                                      style: TextStyle(color: j == level ? Colors.white : ink, fontWeight: FontWeight.w700, fontSize: 16),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class PrimaryAction extends StatelessWidget {
  const PrimaryAction(this.icon, this.label, {this.press, this.active = false, super.key});
  final IconData icon;
  final String label;
  final VoidCallback? press;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final face = Padding(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 23),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              label,
              style: displayStyle(size: 17, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        boxShadow: [
          BoxShadow(color: active ? const Color(0xffa33045) : const Color(0xff483bb5), offset: const Offset(0, 4)),
          const BoxShadow(color: Color(0x37291661), blurRadius: 13, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        color: active ? const Color(0xffd33d58) : purple,
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: press != null ? InkWell(onTap: press, child: face) : face,
      ),
    );
  }
}

class CitySettingsSheet extends StatefulWidget {
  final Future<MoscowAllowance?>? allowance;
  final bool readAloud;
  const CitySettingsSheet(
    this.prefs, {
    required this.changed,
    this.allowance,
    this.allowLevel = true,
    this.readAloud = true,
    this.written,
    this.scripts = ScriptChoice.order,
    super.key,
  });
  final CitySettings prefs;
  final VoidCallback changed;

  /// Saves how Russian is written. It is the course's choice in the app's
  /// own settings, offered here in the same words and the same order
  /// ([scripts]), so the city and the lessons never disagree.
  final ValueChanged<ScriptDisplay>? written;
  final List<ScriptDisplay> scripts;
  final bool allowLevel;
  @override
  State<CitySettingsSheet> createState() => _CitySettingsSheetState();
}

class _CitySettingsSheetState extends State<CitySettingsSheet> {
  void edit(VoidCallback update) {
    setState(update);
    widget.changed();
  }

  // One way of writing Russian, shown on a greeting.
  Widget _script(ScriptDisplay display) {
    final chosen = widget.prefs.script == display;
    final sample = cityLine(display, 'Привет!');
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        button: true,
        child: ListTile(
          key: ValueKey('moscow-script-${display.name}'),
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: 6,
          leading: Icon(chosen ? LucideIcons.circleCheck : LucideIcons.circle, color: chosen ? purple : null, size: 22),
          title: Text(
            scriptChoiceLabel(context.l10n, display, 'Cyrl'),
            style: TextStyle(fontWeight: chosen ? FontWeight.w700 : FontWeight.w600, fontSize: 15),
          ),
          subtitle: Text(sample.under == null ? sample.lead : '${sample.lead}  ·  ${sample.under}'),
          onTap: chosen
              ? null
              : () {
                  setState(() => widget.prefs.script = display);
                  widget.written?.call(display);
                },
        ),
      ),
    );
  }

  Widget _slider(String id, IconData icon, String title, int value, ValueChanged<int> update, {int max = MovementSettings.maximum}) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ),
              const SizedBox(width: 6),
              Text(
                '$value %',
                style: TextStyle(fontSize: 15, color: accent, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        Semantics(
          label: title,
          child: Slider(
            key: ValueKey('moscow-$id'),
            min: MovementSettings.minimum.toDouble(),
            max: max.toDouble(),
            divisions: (max - MovementSettings.minimum) ~/ 5,
            value: value.toDouble(),
            activeColor: purple,
            inactiveColor: purple.withValues(alpha: .16),
            semanticFormatterCallback: (v) => '${v.round()} %',
            onChanged: (v) => setState(() => update(v.round())),
            // Reflect finger movement immediately and write to storage once per drag.
            onChangeEnd: (_) => widget.changed(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs, movement = p.movement;
    final foreground = Theme.of(context).colorScheme.onSurface;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text('Réglages', style: displayStyle(size: 26, color: foreground)),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(LucideIcons.x), tooltip: 'Fermer les réglages'),
              ],
            ),
          ),
          if (widget.allowance != null) UsageStrip(widget.allowance!),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
              child: Column(
                children: [
                  ListTile(
                    tileColor: purple.withValues(alpha: .08),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    leading: Container(
                      width: 56,
                      height: 56,
                      clipBehavior: Clip.antiAlias,
                      decoration: const BoxDecoration(color: Color(0xffffead3), shape: BoxShape.circle),
                      child: Transform.scale(
                        scale: 2.1,
                        alignment: Alignment.topCenter,
                        child: CustomPaint(painter: Portrait(p.look)),
                      ),
                    ),
                    title: Text('Modifier mon avatar', style: displayStyle(size: 18, color: foreground)),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () async {
                      final look = await Navigator.of(context).push<Look>(MaterialPageRoute(builder: (_) => _Editor(p.look), fullscreenDialog: true));
                      if (mounted && look != null) edit(() => p.look = look);
                    },
                  ),
                  const SizedBox(height: 18),
                  Freedom(p.level, widget.allowLevel ? (n) => edit(() => p.level = n) : null),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Déplacements', style: displayStyle(size: 18, color: foreground)),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                        onPressed: () => edit(movement.reset),
                        icon: const Icon(LucideIcons.rotateCcw, size: 15),
                        label: const Text('Réinitialiser', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(WidgetsBinding.instance.mouseTracker.mouseIsConnected ? '$movementHint $keyboardHint' : movementHint),
                    ),
                  ),
                  _slider('speed', LucideIcons.footprints, 'Vitesse de marche', movement.speed, (v) => movement.speed = v),
                  _slider(
                    'sensitivity',
                    LucideIcons.joystick,
                    'Sensibilité du joystick',
                    movement.sensitivity,
                    (v) => movement.sensitivity = v,
                    max: MovementSettings.maxSensitivity,
                  ),
                  _slider('camera', LucideIcons.camera, 'Vitesse de la caméra', movement.camera, (v) => movement.camera = v),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.languages, size: 21),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text('Écriture du russe', style: displayStyle(size: 18, color: foreground)),
                        ),
                      ],
                    ),
                  ),
                  for (final display in widget.scripts) _script(display),
                  const SizedBox(height: 8),
                  for (final (icon, label, on, toggle) in <(IconData, String, bool, ValueChanged<bool>)>[
                    (LucideIcons.messageCircle, 'Voix automatiques des personnages', p.autoVoice ?? widget.readAloud, (v) => p.autoVoice = v),
                    (LucideIcons.volume2, 'Sons du quartier', p.sound, (v) => p.sound = v),
                    (LucideIcons.gauge, 'Graphismes allégés', p.saver, (v) => p.saver = v),
                  ]) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(icon, size: 21),
                      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      value: on,
                      onChanged: (v) => edit(() => toggle(v)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.original);
  final Look original;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final look = Look.from(widget.original.toJson());
  int tab = 0;
  bool turn = false;
  int outfitTab = 0;

  Widget _title(String title) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(title, style: displayStyle(size: 17, color: Theme.of(context).colorScheme.onSurface)),
  );

  Widget _palette(String title, List<Color> colors, List<String> names, int current, ValueChanged<int> choose) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _title(current < 0 ? '$title · Assorties au haut' : '$title · ${names[current]}'),
      LayoutBuilder(
        builder: (context, box) {
          final columns = colors.length <= 6 ? colors.length : (colors.length + 1) ~/ 2;
          return Wrap(
            children: [
              for (int i = 0; i < colors.length; i++)
                SizedBox(
                  width: box.maxWidth / columns - .01,
                  child: Semantics(
                    button: true,
                    selected: current == i,
                    label: '$title · ${names[i]}',
                    child: InkResponse(
                      onTap: () => setState(() => choose(i)),
                      child: SizedBox(
                        height: 50,
                        child: Center(
                          child: Container(
                            width: 38,
                            height: 38,
                            margin: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: colors[i],
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0x1519172a)),
                              boxShadow: i == current
                                  ? [const BoxShadow(color: Colors.white, spreadRadius: 2), const BoxShadow(color: purple, spreadRadius: 4)]
                                  : null,
                            ),
                            child: i == current ? Icon(LucideIcons.check, size: 21, color: colors[i].computeLuminance() > .42 ? ink : Colors.white) : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _choices<T>(String title, List<T> values, T value, String Function(T) name, ValueChanged<T> choose) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _title(title),
      Wrap(
        spacing: 7,
        children: [
          for (final v in values)
            ChoiceChip(
              label: Text(name(v)),
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              showCheckmark: false,
              selected: v == value,
              onSelected: (_) => setState(() => choose(v)),
            ),
        ],
      ),
    ],
  );

  Widget _toggle(String title, bool value, ValueChanged<bool> change) =>
      SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(title), value: value, onChanged: (v) => setState(() => change(v)));

  Widget _accent(String title, int current, ValueChanged<int> choose) => _palette(title, accessoryColors, accessoryNames, current, choose);

  Widget _outfitTabs() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 5, 12, 0),
    child: Row(
      children: [
        for (final (i, text) in const ['Hauts', 'Bas', 'Chaussures'].indexed)
          Expanded(
            child: Semantics(
              selected: outfitTab == i,
              button: true,
              child: InkWell(
                onTap: () => setState(() => outfitTab = i),
                child: Container(
                  height: 43,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: outfitTab == i ? purple : const Color(0x306654e8), width: outfitTab == i ? 3 : 1),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: outfitTab == i ? Theme.of(context).colorScheme.primary : null),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _options() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (tab == 0) ...[
        _choices('Sexe', AvatarSex.values, look.sex, (v) => v.label, (v) => look.sex = v),
        _palette('Teint', tones, const ['Ivoire', 'Pêche', 'Caramel', 'Châtain', 'Cacao', 'Ébène'], look.skin, (v) => look.skin = v),
        _choices('Pilosité', FacialHair.values, look.facialHair, (v) => v.label, (v) => look.facialHair = v),
      ],
      if (tab == 1) ...[
        _toggle('Bonnet', look.hasHat, (v) => look.hasHat = v),
        _choices('Coiffure', hairStyles, hairStyles[look.hair], (v) => v, (v) => look.hair = hairStyles.indexOf(v)),
        _palette('Couleur des cheveux', hairColors, hairNames, look.color, (v) => look.color = v),
        if (look.hasBands) _accent('Élastiques', look.bands, (v) => look.bands = v),
      ],
      if (tab == 2 && outfitTab == 0) ...[
        _choices('Haut', Outfit.values, look.outfit, (v) => v.label, (v) => look.outfit = v),
        _palette('Couleur du haut', jackets, jacketNames, look.jacket, (v) => look.jacket = v),
        if (look.outfit == Outfit.suit) _accent('Cravate', look.tie, (v) => look.tie = v),
        if (look.outfit == Outfit.coat) _accent('Écharpe', look.scarf, (v) => look.scarf = v),
      ],
      if (tab == 2 && outfitTab == 1) ...[
        _choices('Bas de la tenue', Bottom.values, look.bottom, (v) => v.label, (v) => look.bottom = v),
        _palette(look.bottom == Bottom.skirt ? 'Jupe' : 'Pantalon', trousers, trouserNames, look.pants, (v) => look.pants = v),
      ],
      if (tab == 2 && outfitTab == 2) ...[
        _choices('Modèle', Footwear.values, look.shoes, (v) => v.label, (v) => look.shoes = v),
        _accent('Chaussures', look.shoeColor ?? -1, (v) => look.shoeColor = v),
        Align(
          alignment: Alignment.centerLeft,
          child: ChoiceChip(label: const Text('Assorties au haut'), selected: look.shoeColor == null, onSelected: (_) => setState(() => look.shoeColor = null)),
        ),
      ],
      if (tab == 3) ...[
        _toggle('Bonnet', look.hasHat, (v) => look.hasHat = v),
        if (look.hasHat) _accent('Couleur du bonnet', look.hat, (v) => look.hat = v),
        const Divider(height: 16),
        _toggle('Lunettes', look.glasses, (v) => look.glasses = v),
        if (look.glasses) _accent('Monture', look.frames, (v) => look.frames = v),
        const Divider(height: 16),
        _toggle('Sac à dos', look.backpack, (v) => look.backpack = v),
        if (look.backpack) _accent('Couleur du sac', look.bag, (v) => look.bag = v),
      ],
    ],
  );

  Widget _preview() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Row(
          children: [
            IconButton.filledTonal(tooltip: 'Annuler', onPressed: () => Navigator.pop(context), icon: const Icon(LucideIcons.arrowLeft)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Mon avatar', style: displayStyle(size: 23, color: ink)),
              ),
            ),
            IconButton.filledTonal(tooltip: 'Tourner', onPressed: () => setState(() => turn = !turn), icon: const Icon(LucideIcons.rotate3d)),
          ],
        ),
      ),
      Expanded(
        child: StreetStage(
          look: look,
          turn: turn,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                for (final other in [false, true])
                  Expanded(
                    child: CustomPaint(
                      painter: Portrait(look, back: other != turn),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _panel(bool wide) {
    const tabs = [('Visage', LucideIcons.userRound), ('Cheveux', LucideIcons.scissors), ('Tenue', LucideIcons.shirt), ('Accessoires', LucideIcons.glasses)];
    return Material(
      borderRadius: wide ? const BorderRadius.horizontal(left: Radius.circular(26)) : const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
              child: Row(
                children: [
                  for (final (index, item) in tabs.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: tab == index,
                        child: InkWell(
                          onTap: () => setState(() => tab = index),
                          borderRadius: BorderRadius.circular(15),
                          child: Ink(
                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
                            decoration: BoxDecoration(color: tab == index ? purple : null, borderRadius: BorderRadius.circular(15)),
                            child: Column(
                              children: [
                                Icon(item.$2, size: 19, color: tab == index ? Colors.white : null),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.$1,
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: tab == index ? Colors.white : null),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (tab == 2) _outfitTabs(),
            Expanded(
              child: SingleChildScrollView(key: ValueKey((tab, outfitTab)), padding: const EdgeInsets.fromLTRB(18, 0, 18, 12), child: _options()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryAction(LucideIcons.check, 'Enregistrer', press: () => Navigator.pop(context, look)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffffeed7),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth > box.maxHeight * 1.2 && box.maxWidth > 540) {
              return Row(
                children: [
                  Expanded(child: _preview()),
                  SizedBox(width: box.maxWidth * .54, child: _panel(true)),
                ],
              );
            }
            return Column(
              children: [
                Expanded(child: _preview()),
                SizedBox(width: box.maxWidth.clamp(0, 600), height: (box.maxHeight * .57).clamp(0, 482), child: _panel(false)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class UsageStrip extends StatelessWidget {
  const UsageStrip(this.reading, {super.key});
  final Future<MoscowAllowance?> reading;
  @override
  Widget build(BuildContext context) => FutureBuilder<MoscowAllowance?>(
    future: reading,
    builder: (context, snapshot) {
      final reading = snapshot.data;
      final percent = reading?.percent;
      final days = reading == null ? null : daysUntilReset(reading.reset, DateTime.now());
      final label = snapshot.connectionState == ConnectionState.waiting
          ? '…'
          : reading == null
          // Only the counter is missing. « Indisponible » alone read as if
          // the game's AI were out of order.
          ? 'Suivi indisponible'
          : percent == null
          ? 'Sans plafond'
          : '$percent % utilisés';
      final color = (percent ?? 0) >= 90 ? Theme.of(context).colorScheme.error : purple;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                const Text('IA du mois', style: TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ExcludeSemantics(
              excluding: percent == null,
              child: LinearProgressIndicator(
                value: (percent ?? 0) / 100,
                minHeight: 4,
                color: color,
                backgroundColor: purple.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(4),
                semanticsLabel: 'Limite mensuelle de l’IA',
              ),
            ),
            if (percent != null) Text("Renouvellement dans $days jour${days == 1 ? '' : 's'}", style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    },
  );
}
