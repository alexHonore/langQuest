# Balade à Moscou

Flutter owns navigation, collision, camera movement, NPC routes, sound, avatar settings and dialogue. The web game loads `web/moscow-scene.js` the first time the learner enters the neighborhood. The Three.js canvas draws the poses from Flutter. It has no separate animation loop. On native platforms and browsers without WebGL 2, Flutter draws the scene with the simpler built-in painter. Conversations keep this surface alive. Both renderers use the same off-center perspective projection for the camera and the speaker’s bubble. The bubble follows clip playback by estimating word positions from elapsed audio. The voice meter drives the speaker’s mouth on the web.

A touch sets the center of the invisible joystick until release. The first six logical pixels keep taps stationary. A press that starts on the main button may slide as far as on any other button before it steers instead, and a second finger can press that button while the first one walks. With the default sensitivity, the avatar reaches full walking speed 33.5 pixels from the original touch. Beyond 90 pixels, the walk eases into a run. At 150 pixels and beyond, the avatar runs at 1.6 times walking speed. Pull back toward the starting point to slow down or release to stop. These running distances stay the same at every sensitivity.

Movement stays relative to the current view. Hold right or left to circle, then slide above the original touch to continue straight. Running lengthens the avatar’s stride and leaves the camera turn rate unchanged. The camera eases back on a downward drag to show more ground. It keeps its bearing for straight reverse and turns more gently on reverse diagonals. Reduced motion skips the pullback, switches to the conversation view immediately and keeps passers-by still.

The web renderer sends poses, camera position and speech on motion frames. It sends the district, wardrobe and furnishings when the scene changes. Multiple changes in a frame share one render. Movement targets 60 fps and idle scenes target 30 fps. **Graphismes allégés** uses 30 and 20 respectively. If movement stays slow at normal quality, the renderer lowers the pixel budget for that session.

## First conversations

In **Réglages → Liberté de parole**, level 1 teaches one word at a time. Each of the 45 resident slots has two short cues in `first_words.dart`. For example, greet Olga with **Привет!** or ask Dima for **Чай**. The French meaning is visible. Level 2 offers two short choices. Levels 3 through 5 keep guided, assisted and free conversation.

Russian is written the way the learner chose for the course in the app (**Réglages → Affichage → Écriture**): Cyrillic, Latin letters, or both with one leading. The game has no switch of its own. **Réglages → Écriture du russe** in the game shows the same four choices and saves them to the app. `script.dart` holds the rule. A dialogue line shows both writings when the learner reads both (`cityLine`). A button, a tile, a caption or a shop sign has room for one and takes the letters that lead (`cityLabel`). Signs painted in the street follow the same letters in both renderers: Dart sends `latin` with the scene and `shapes.js` spells them with the same table. Typed answers are accepted in Cyrillic and in Latin letters (`saysRussian`). Check with **Lettres latines** that no Cyrillic is left in a talk, in the Carnet, at the furniture counter or on the café sign.

Mission listening keeps the authored recording. At level 1, learners build the reply one word at a time and retry only the current word. Spoken practice also accepts the entire answer in one take. At level 2 the speaking guide groups up to two words. In the furniture store, start with a single noun, then the chosen model at level 2. Confirm the displayed amount in digits at both levels. Longer orders and prices in words start at level 3.

**Voix automatiques des personnages** follows the app’s read-aloud preference until explicitly changed. **Sons du quartier** controls ambience separately. On the web, the first gesture prepares a reusable audio element for delayed responses. A failed playback can retry the same clip once before sound starts. Leaving the conversation cancels pending playback. In a phone browser, mute the ambience, speak twice at level 5 and verify that both replies start without touching the speaker. Test the reverse setting with automatic voice disabled and replay enabled.

## Quartiers and the Carnet

With French as the source and Russian as the target, open **Mini-jeux → Balade à Moscou** or **#/play/moscow**. Each session opens in free roam. Use the street’s **Plan de Moscou** icon to visit the nine neighborhoods. Tap a locked pin to see its requirement. Travel arrives outdoors. Walk up to a door to enter. Crossing a district boundary checks the same unlock conditions. **Retrouver quelqu’un** appears only for residents whose first mission you have finished. An invitation to a new resident takes you to the neighborhood and leaves the search to you. Talk to a resident and choose **Activités** to find free activities and stories.

**Carnet → Missions** holds 40 stories per district, eight per language level from A1 through C1. All 360 entries can be searched from day one. Everyone starts at A1 and advances automatically after eight distinct completions at the current level. Replays do not count again. Series require the preceding episode. The level filter changes only the list and is independent of **Réglages → Liberté de parole**. The game recalculates the level from previous completions and preserves accepted stories when upgrading an older save. An accepted story has a listening decision, a walking objective, an interaction and a final Russian response. The header points to the next task. Tap its three dots to pause. Incomplete stories save their step locally. To repeat a finished story, select it under **Terminées**. A replay preserves the original rewards and ending. Vocabulary practice resurfaces in **Souvenirs et amitiés**.

Moscow time (UTC+3) sets the lighting, and a local seasonal weather simulation changes every four hours. Both refresh while playing and on resume. **Carnet → Messages et invitations** holds invitations, messages and optional encounters. An unexpected event can arrive after 35–85 seconds of walking. One event per Moscow day is saved until answered or declined.

Walk to **БАНК** on the right of Place Iskra to transfer roubles to or from savings. **РАБОТА** on the left of Gare centrale offers one paid shift per unlocked level per Moscow day. At Marché de l’Horloge, the clothing and hat counters face you and the bags are on the right. Previously acquired items remain in **Collection**.

**Mes projets** supports a café, a pottery workshop and a radio station. Earn the initial investment by meeting people, practicing at a festival or completing a mission. Negotiate stock, choose a name, fill customer orders and reinvest at three construction stages. Construction changes the street, and the journal shows what is needed for the next stage. No simulated debt or maintenance charges accrue between sessions.

**Carnet → Mon appartement** gives walking directions to two street locations. A district change brings you to its arrival point and keeps your active mission. Follow the compass to the green **МОЙ ДОМ** door on the right at Étangs propres. Tap **Mon appartement** to go inside. Walk with the usual stick and approach a piece of furniture or the window for a Russian action with a French translation. **Sortir** returns to the street outside the door. Indoor rendering pauses when the avatar stops.

In **Aménager**, drag items or select one and tap an empty spot. Rotate in quarter turns. The door stays clear and wall art snaps to a wall. A rug can go under furniture. **Enregistrer** saves positions, finishes and rotations on this device. Back discards changes. Earlier purchases and both legacy layouts carry over.

At Marché de l’Horloge, walk left to the sofa under **МЕБЕЛЬ**. Tap **Magasin de meubles** to browse ten categories. Select a model and choose **Commander en russe**. Pick or type the request and then confirm the price. The checkout uses local phrases, optional translations and model answers. Cancelling or getting an answer wrong costs nothing. The final correct payment spends game roubles and delivers the item to your apartment. Reuse owned designs at no cost.

**Réglages** reads `/usage` once on opening. It displays the percentage used against the closest applicable monthly ceiling and the days until the UTC reset. Neither a failed read nor an uncapped policy is interpreted as a zero balance.

The city ledger uses the device preference key `langquest.moscow.fr-ru.city.v1` with the app's usual course-mode suffix. A single small game-rendered portrait is stored separately. No microphone recordings or conversation transcripts go into the city ledger. Activities use a mixture of authored text, tap gestures and the existing conversation practice controls. The local portrait and detailed environmental reactions require WebGL.

When editing the catalogue, keep numeric mission IDs and resident slots stable across saves. Keep the Russian audio allowlist and resident names in `apps/api/moscow-pilot/city.json` aligned with the Flutter catalogue. The expansion test checks coverage, navigation, save and replay behavior, project orders, and the constellation story. Run it from the mobile app with the API directory available.

## Phone controls

Open **Réglages → Déplacements** while walking or talking. The three percentages apply on returning to the street. **Réinitialiser** restores only these values.

| Control | Range | Effect at 100% |
| --- | --- | --- |
| Vitesse de marche | 50–150% | Walk at up to 3.05 metres per second and run at up to 4.88 metres per second. |
| Sensibilité du joystick | 50–200% | Move 27.5 pixels beyond the dead zone to reach full walking speed. The arrow keys and the four keys under the left hand (W A S D by position, so Z Q S D on AZERTY) walk at full speed. Hold Shift to run. |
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

The district uses metres. A positive north coordinate in `neighborhood.dart` corresponds to negative Z in the renderer. Keep the buildings, stall, pond and other obstacles aligned when changing the layout: the renderer and `neighborhood.dart` each keep their own list of what is solid. Anything drawn between 0.35 m and 1.45 m high inside a district's walkable area needs a rectangle in `obstacles` or `limits`, or in `sometimes` when it is only there part of the time (the learner's stall, the premiere poster, the red-carpet ropes). `test/moscow_world_test.dart` walks every district on a 10 cm grid and fails when a wall cuts off a resident, a mission spot, a door or a way out.

## Microphone consent

The first tap on **Activer le micro** explains how the current service will process the recording. **Écrire** opens the text field. Dismissing the dialog leaves the microphone off. **J’accepte** stores a versioned flag in local preferences on the device for this site and processing mode. Clearing site data removes consent. Only a new hold can start recording. The browser can also ask for its own microphone permission.

## Hosted service and guest testing

The [Cloudflare Worker](../../../api/moscow-pilot/worker.mjs) accepts five POST routes from the configured pilot origin and the production learner app at `https://web-languest.tayoo.app`. The production Docker build sets `MOSCOW_GUEST_ORIGIN` to use this service. The first-party host receives the account session and installation key for Moscow calls. The API authenticates the session and derives the same pseudonymous device tag used in Studio. Public vocabulary, course narration and custom preview hosts receive neither credential. Other activities keep their existing services.

- `/voice` takes a base64-encoded mono WAV and transcribes it in Russian. Levels 1 through 4 compare the transcript with the local lesson.
- `/chat` takes a resident, the learner's words and up to five previous lines for free conversation. It returns a Russian answer, a Latin reading, a French translation and a suggested follow-up.
  The reply is asked of OpenRouter first (`openai/gpt-6-luna` with thinking off, a strict JSON schema, read as a stream; about one second in the 2026-12-25 test) when the Worker has `OPENROUTER_API_KEY`. Cloudflare Workers AI (`@cf/meta/llama-3.3-70b-instruct-fp8-fast`) is the safety net: it writes the reply when OpenRouter gives none within 4.5 seconds (an error status, a cut or unreadable answer, no connection), and it is the only writer when the key is absent. The Worker logs why it fell back (`chat: no reply from OpenRouter (...)`). A key or an account credit that OpenRouter refuses (status 401 or 402) is left alone for ten minutes in that isolate: Cloudflare is asked directly, no round trip is lost, and the reply is recorded once, as Cloudflare's; the log line then appears once per pause. Both writers get the same messages, and their replies pass the same checks.
  It also takes the learner's level and the ids of up to 22 course lines they have already said (16 said alone, 6 still being learned), so the resident builds on them. Only ids travel: the Worker reads the wording from [`phrases.json`](../../../api/moscow-pilot/phrases.json), its copy of the Russian course's learner lines, and ignores anything else. `flutter test test/learner_brief_test.dart` fails when that file no longer matches the course; `--dart-define=WRITE_MOSCOW_PHRASES=true` rewrites it.

- `/turn-audio` accepts a signed Russian reply or suggestion from `/chat` for up to one hour. Gemini 3.8 Flash Lite TTS via OpenRouter reads the generated text (`live` in `speech.mjs`: the learner is waiting on it, and its clip of a line is whole in about 1 s instead of 2.7 s), asked once. When it refuses the request or the voice, is busy, fails, sends something that is not usable sound or sends a clip that is cut while it arrives, Gemini 3.8 Flash TTS, the model of every stored clip, reads it instead. Not when the key or the balance is refused, nor when the request ran out of time or OpenRouter was not reached. The two attempts share the 35 s one voice has (the app stops waiting after 42 s): the second gets what is left, and is neither asked nor charged with less than 10 s left. Audio stays in memory for the current turn only. Scripted dialogue uses published course lines and local recordings, including six additional Russian clips for branching dialogue.
- `/course-audio` accepts exact published vocabulary, approved Moscow dialogue and hashes of narration prompts. English-source vocabulary is generated only on play. The server saves public audio into the private `COURSE_AUDIO` bucket under `natural/v1/`. Concurrent listeners share the same generation and subsequent requests read the saved file. Storage failures never authorize new synthesis. This endpoint also accepts the native client header without a browser origin.

Deploy the main API Worker first. Its `MoscowBudget` entrypoint is reachable only over a Cloudflare service binding. Coordinate the web release with the Moscow Worker because older production builds lack the authentication headers. Deploy the Moscow Worker from `apps/api` with `pnpm exec wrangler deploy --keep-vars --config moscow-pilot/wrangler.toml` after setting the Worker secrets `OPENROUTER_API_KEY` and `SPEECH_SIGNING_KEY`. The checked-in configuration defines the origin, AI, R2, private API and Durable Object bindings. The existing v1 migration covers both limits and coordination. Changing the preview hostname requires updating the origin. Override `COURSE_AUDIO_ORIGIN` at Flutter build time to use another deployment. Run `node --test moscow-pilot/*.test.mjs` before deployment.

The Moscow Worker serializes new paid attempts through a Durable Object. The bound API checks the account, device and global Studio rules and records the estimated cost of each authorized attempt before contacting a provider. This includes malformed replies and retries. A chat attempt names who is asked (`route: 'openrouter'`), so the ledger prices and records it as that provider's; a reply that falls back to Cloudflare is authorized and recorded a second time, as Cloudflare's, within the same place of the shared daily allowance. A spoken reply does the same with its two voice models (`route: 'live'` for the lighter one, no route for the model of the stored clips). A failed budget read or write stops the attempt. The isolated guest preview shares a single device allowance and global rules. A monthly refusal carries the UTC reset date. The game saves the mission step and shows the remaining days. Cached speech and written practice remain available.

The origin check also limits browser use. Shared limits per UTC day are 96 chat attempts, 150 transcriptions, 240 spoken game lines and 1,500 new public recordings. Their respective minute limits are 16, 16, 32 and 60. Reads of stored course audio do not count. Only aggregate counters go into Durable Object storage. The Worker sends microphone audio to Cloudflare, and chat context (the learner's words, up to five previous lines, their level and the wording of course lines they have said) to OpenRouter, or to Cloudflare when OpenRouter gives no reply; neither request carries an account or device id. Only generated Russian dialogue or approved course text goes to the speech provider. The Worker has no learner database credentials. Clearing site data removes local avatar and game settings.

For an isolated test build set `MOSCOW_GUEST_ORIGIN` to the HTTPS Worker origin. Use a separate site root. The preparation script adds the Russian audio, supplies the French and Russian course selection on first visit and starts at `#/play/moscow`. The regular app keeps its own entry route and course selection.

```sh
flutter build web --release --no-web-resources-cdn --dart-define=MOSCOW_GUEST_ORIGIN="$MOSCOW_GUEST_ORIGIN"
dart tool/prune_web_fonts.dart build/web
node tool/moscow/prepare-pilot.mjs build/web /tmp/moscow-preview/dist
```

## Checks

```sh
flutter test test/moscow_test.dart test/moscow_expansion_test.dart
node tool/moscow/cast.test.js
dart analyze lib test/moscow_test.dart
node ../api/moscow-pilot/worker.test.mjs
```

On a phone, hold right or left in an open area for one full circle. Move your thumb straight above the same starting point, then below it. Check that you walk forward and back without the view flipping. Release to stop. Tap a resident. Check that both characters turn to face one another, the speaker stays visible above the response buttons and the street is still visible. Try the speaker icon and **Lent**, then open **Réglages** to adjust **Liberté de parole** mid-conversation. Check clues, translations and the keyboard on a narrow phone. Save a new avatar in settings. Check that **Repartir** returns to the same spot, that **Quitter** returns to the games list and that the avatar survives a reload. In **Graphismes allégés** the renderer disables detailed shadows and caps the canvas at 420,000 pixels.
