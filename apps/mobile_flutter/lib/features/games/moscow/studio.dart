part of 'journal.dart';

extension _Studio on _Journal {
  List<Widget> photography() {
    void pose(int index) {
      final raw = world.portrait?.call(index);
      if (raw == null || raw.isEmpty) {
        refresh('Photo indisponible. Essayez une autre pose.');
        return;
      }
      variant = index;
      photo = base64Decode(raw);
      refresh();
    }

    const captions = ['Portrait avec Alina', 'Un peu à gauche', 'Gros plan', 'Un peu à droite'];
    return [
      if (photo == null) ...[
        desc('Placez votre avatar et Alina devant le café. La photo du jeu reste sur cet appareil.'),
        action('Сфотографируемся! · Prendre la pose', () => pose(0), icon: Icons.photo_camera),
      ] else ...[
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(photo!, height: 185, width: 185, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
        action('Garder cette photo', () {
          b.keepPortrait(photo!);
          b.memo['photo'] = captions[variant];
          reward('Portrait avec Alina · Souvenirs');
        }, icon: Icons.favorite_rounded),
        for (final (j, s) in ['Пожалуйста, левее.', 'Подойдите поближе.', 'Правее, пожалуйста.'].indexed)
          line(s, Icons.camera_alt_outlined, () => pose(j + 1), sub: guided || gloss ? captions[j + 1] : null),
        TextButton(
          onPressed: () {
            gloss = !gloss;
            refresh();
          },
          child: const Text('Traduire'),
        ),
      ],
    ];
  }

  // Synthesize a short local percussion loop from tap timings. No microphone,
  // streaming or sound assets are needed for this activity.
  Future<void> playSong(String tune) async {
    final notes = tune.split(',').take(8).map((n) => (int.tryParse(n) ?? 300).clamp(100, 950)).toList();
    if (notes.isEmpty) return;
    final drum = audio;
    if (drum == null) return;
    audio?.stop();
    audio?.prime();
    final samples = Int16List((notes.fold<int>(0, (a, n) => a + n) + 240) * 16);
    int start = 0;
    for (final (j, ms) in notes.indexed) {
      final hz = [220, 330, 261, 392, 440, 330, 294, 220][j];
      for (int i = 0; i < 3000; i++) {
        final t = i / 16000;
        final v = math.sin(2 * math.pi * hz * t) * math.exp(-22 * t) + .36 * math.sin(2 * math.pi * 3.005 * hz * t) * math.exp(-45 * t);
        samples[start + i] += (v * 11500).round();
      }
      start += ms * 16;
    }
    await playClip(drum, 'data:audio/wav;base64,${base64Encode(pcm16ToWav(samples.buffer.asUint8List(), 16000))}');
  }

  List<Widget> jam() {
    String tune() =>
        [for (int i = 0; i < taps.length; i++) i == taps.length - 1 ? 350 : ((taps[i + 1] - taps[i]) * 100 / tempo).round().clamp(100, 950)].join(',');
    void tap() {
      if (taps.length == 8) taps.clear();
      taps.add(clock.elapsedMilliseconds);
      refresh();
      if (taps.length == 8) playSong(tune());
    }

    return [
      title(who == Neighbor.misha ? 'Sur les marches du cinéma' : 'Les sons de la rivière', size: 17),
      desc('Tapez de deux à huit fois. ${who.label} reprendra votre rythme.'),
      LinearProgressIndicator(value: taps.length / 8, minHeight: 7),
      action('Хлоп!   ·   ${taps.length} / 8', tap, icon: Icons.front_hand_rounded),
      chips(['Медленнее', 'В темпе', 'Быстрее'], [76, 100, 135].indexOf(tempo), (i) {
        tempo = [76, 100, 135][i];
        refresh(['Plus lentement', 'En rythme', 'Plus vite'][i]);
        if (taps.length > 1) playSong(tune());
      }),
      if (taps.length > 1) ...[
        action('Écouter la réponse', () => playSong(tune()), soft: true, icon: Icons.graphic_eq),
        action('Envoyer à Vera · Radio Iskra', () {
          b.memo['jingle'] = tune();
          b.memo['band'] = who.label;
          reward('À la radio avec ${who.label}', amount: 50);
          playSong(tune());
        }, icon: Icons.radio),
      ],
      if (taps.isNotEmpty)
        TextButton(
          onPressed: () {
            taps.clear();
            refresh();
          },
          child: const Text('Recommencer'),
        ),
      if (b.memo['jingle'] != null)
        line(
          'Au studio',
          Icons.headphones,
          () => go(0, to: Neighbor.vera, open: Panel.activity),
          sub: 'Retrouver Vera à la radio',
        ),
    ];
  }
}
