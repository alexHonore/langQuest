# Balade à Moscou

Flutter owns navigation, collision, camera movement, NPC routes, sound, avatar settings and dialogue. The web game loads `web/moscow-scene.js` the first time the learner enters the neighborhood. The Three.js canvas draws the poses from Flutter. It has no separate animation loop. On native platforms and browsers without WebGL 2, Flutter draws the scene with the simpler built-in painter. Conversations keep this surface alive. Both renderers use the same off-center perspective projection for the camera and the speaker’s bubble. The bubble follows clip playback by estimating word positions from elapsed audio, while a Russian device voice can provide word boundaries directly. The voice meter drives the speaker’s mouth on the web.

A touch sets the center of the invisible joystick until release. The first six logical pixels keep taps stationary. With the default sensitivity, the avatar reaches full walking speed 33.5 pixels from the original touch. Beyond 90 pixels, the walk eases into a run. At 150 pixels and beyond, the avatar runs at 1.6 times walking speed. Pull back toward the starting point to slow down or release to stop. These running distances stay the same at every sensitivity.

Movement stays relative to the current view. Hold right or left to circle, then slide above the original touch to continue straight. Running lengthens the avatar’s stride and leaves the camera turn rate unchanged. The camera eases back on a downward drag to show more ground. It keeps its bearing for straight reverse and turns more gently on reverse diagonals. Reduced motion skips the pullback, switches to the conversation view immediately and keeps passers-by still.

## Phone controls

Open **Réglages → Déplacements** while walking or talking. The three percentages apply on returning to the street. **Réinitialiser** restores only these values.

| Control | Range | Effect at 100% |
| --- | --- | --- |
| Vitesse de marche | 50–150% | Walk at up to 3.05 metres per second and run at up to 4.88 metres per second. |
| Sensibilité du joystick | 50–200% | Move 27.5 pixels beyond the dead zone to reach full walking speed. Keyboard input stays at full walking speed. |
| Vitesse de la caméra | 50–150% | Turn at up to 2.112 radians per second when holding left or right. The old slow setting maps to 75%. |

## Avatar editor

Open **Réglages → Modifier mon avatar**. Every avatar can wear any combination of the 16 hairstyles, 10 tops, four bottoms and three shoe styles.

- **Visage** includes skin tone, sex and optional facial hair.
- **Cheveux** lets you hide the hat to see a cut and choose the colour of the hair ties on tied styles.
- **Tenue** has separate sections for tops, bottoms and shoes. Select the suit to colour the tie or the coat to colour the scarf. Shoes can match the top or use a colour of their own.
- **Accessoires** has separate switches and colour palettes for the hat, glasses frames and backpack. Turning off an item keeps its colour for next time.

**Enregistrer** saves the look on this device. **Annuler** discards the draft. The editor reads earlier saved looks, including the previous setting for a hidden hat.

## Rebuilding the web scene

Run these commands from `apps/mobile_flutter` after changing the JavaScript. Commit the bundle and its license file with the source so an ordinary Flutter web build works without a separate Node step.

```sh
cd tool/moscow
pnpm --ignore-workspace install --frozen-lockfile --ignore-scripts
node --test cast.test.js
pnpm run build
```

The district uses metres. A positive north coordinate in `neighborhood.dart` corresponds to negative Z in the renderer. Keep the buildings, stall, pond and other obstacles aligned when changing the layout.

## Microphone consent

The first tap on **Activer le micro** explains how the current service will process the recording. **Écrire** opens the text field. Dismissing the dialog leaves the microphone off. **J’accepte** stores a versioned flag in local preferences on the device for this site and processing mode. Clearing site data removes consent. Only a new hold can start recording. The browser can also ask for its own microphone permission.

## Hosted service and guest testing

The isolated [Cloudflare Worker](../../../api/moscow-pilot/worker.mjs) accepts two POST routes from the configured pilot origin and the production learner app at `https://web-languest.tayoo.app`. The production Docker build sets `MOSCOW_GUEST_ORIGIN` so the game uses this service independently of the learner account. Other activities keep their existing services.

- `/voice` takes a base64-encoded mono WAV and transcribes it in Russian. Levels 1 through 4 compare the transcript with the local lesson.
- `/chat` takes a resident, the learner's words and up to five previous lines for free conversation. It returns a Russian answer, a Latin reading, a French translation and a suggested follow-up.

The Worker uses a Workers AI binding named `AI`, the text binding `PILOT_ORIGIN` set to the exact HTTPS site origin without a trailing slash, and a Durable Object binding named `QUOTA` for the exported `Allowance` class. The initial migration is `v1` with `new_sqlite_classes = ["Allowance"]`. Compatibility date is `2026-10-01`. Changing the preview hostname also requires updating the origin binding.

The origin check limits cross-origin use by browsers. It does not authenticate individual learners. Shared limits are 96 chat requests and 150 recordings per UTC day, with 16 per minute for each endpoint. Only aggregate counters go into Durable Object storage. The Worker sends text and audio to Cloudflare for inference. It has no learner database credentials. The browser keeps the avatar and game settings in its local learner store. Clearing site data removes these preferences.

For an isolated test build set `MOSCOW_GUEST_ORIGIN` to the HTTPS Worker origin. Use a separate site root. The preparation script adds the Russian audio, supplies the French and Russian course selection on first visit and starts at `#/play/moscow`. The regular app keeps its own entry route and course selection.

```sh
flutter build web --release --no-web-resources-cdn --dart-define=MOSCOW_GUEST_ORIGIN="$MOSCOW_GUEST_ORIGIN"
dart tool/prune_web_fonts.dart build/web
node tool/moscow/prepare-pilot.mjs build/web /tmp/moscow-preview/dist
```

## Checks

```sh
flutter test test/moscow_test.dart
node tool/moscow/cast.test.js
dart analyze lib test/moscow_test.dart
node ../api/moscow-pilot/worker.test.mjs
```

On a phone, hold right or left in an open area for one full circle. Move your thumb straight above the same starting point, then below it. Check that you walk forward and back without the view flipping. Release to stop. Tap a resident. Check that both characters turn to face one another, the speaker stays visible above the response buttons and the street is still visible. Try the speaker icon and **Lent**, then open **Réglages** to adjust **Liberté de parole** mid-conversation. Check clues, translations and the keyboard on a narrow phone. Save a new avatar in settings. Check that **Repartir** returns to the same spot, that **Quitter** returns to the games list and that the avatar survives a reload. In **Graphismes allégés** the renderer disables detailed shadows and caps the canvas at 420,000 pixels.
