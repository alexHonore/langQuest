// Browser smoke test of the release web build, as CI serves it from the root Dockerfile's image. The widget tests run
// on the Dart VM; this catches what only the compiled web app does (a dart2js miscompile once broke recording there
// while every VM test passed). First run → the learner's name and script → the warm-up → a lesson → record yourself with Chromium's fake microphone →
// the practice session's pairs → the Play tab → Settings › Display → reload. Any page error fails it. It also checks which course files the browser fetches: none on
// a first visit (the catalog says what each course offers), the opened course's only, then the learner's only.
//
// Usage: node web_smoke.cjs <url>   (needs the `playwright` package and its Chromium)
const { chromium } = require('playwright');
const { createHash } = require('node:crypto');

const BASE = process.argv[2] || 'http://localhost:8080/';

// Real first enrollment and cold starts. The pilot must be usable from Play
// before a lesson and keep the same accent in both places. A recording requires a live microphone.
async function checkAccentLab(browser) {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, serviceWorkers: 'block' });
  page.setDefaultTimeout(15000);
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  const button = (name) => page.getByRole('button', { name }).first();
  await page.addInitScript(() => {
    window.wordPlayed = false;
    window.wordStarted = false;
    window.speechPlays = [];
    const setter = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'src');
    const prepared = new Set();
    Object.defineProperty(HTMLMediaElement.prototype, 'src', {
      ...setter,
      set(url) {
        if (url.includes('/sounds/words/')) {
          this.addEventListener('canplay', () => { prepared.add(this); window.readyWords = prepared.size; });
        }
        setter.set.call(this, url);
      },
    });
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function () {
      if (this.src.includes('/sounds/accents/')) {
        this.addEventListener('playing', () => window.speechPlays.push({ rate: this.playbackRate, url: this.src }), { once: true });
      }
      if (this.src.includes('/sounds/words/')) {
        window.wordStarted = true;
        window.wordReady = prepared.has(this);
        this.addEventListener('ended', () => { window.wordPlayed = this.currentTime > 0.1; }, { once: true });
      }
      return play.call(this);
    };
  });
  const open = async (route) => {
    await page.goto('about:blank');
    await page.goto(new URL(`#${route}`, BASE).href);
    await page.waitForFunction(() => !document.getElementById('splash') && document.querySelector('flt-semantics-placeholder'), null, { timeout: 60000 });
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  };
  await open('/course/english?from=fr');
  const region = page.getByRole('checkbox', { name: 'Sud de l’Angleterre' });
  await region.click();
  await page.getByRole('checkbox', { name: 'Sud de l’Angleterre', checked: true }).waitFor();
  await button('Commencer ce cours').click();
  await page.waitForURL(/#\/(arrival|journey)/);

  await open('/accent-lab');
  await button('[ɑː]').waitFor();
  await button('Changer d’accent · Sud de l’Angleterre').click();
  await page.getByRole('checkbox', { name: 'États-Unis' }).click();
  await button('[ɹ]').waitFor();
  for (const [label, pace] of [['Écouter', 'normal'], ['Lentement', 'slow']]) {
    await button(label).click();
    await page.waitForFunction((pace) => window.speechPlays.some(p => {
      const url = new URL(p.url);
      return p.rate === 1 && url.pathname.includes('/sounds/accents/en-us-') && url.pathname.endsWith('-' + pace + '.mp3') && /^[a-f0-9]{16}$/.test(url.searchParams.get('v'));
    }), pace);
  }
  await page.context().grantPermissions(['microphone'], { origin: new URL(BASE).origin });
  const mic = await button('Maintenir pour parler').boundingBox();
  if (!mic || mic.y + mic.height > 844) throw new Error('The mic must be on screen');
  await page.mouse.move(mic.x + mic.width / 2, mic.y + mic.height / 2);
  await page.mouse.down();
  await button('Arrêter et valider').waitFor();
  await page.waitForTimeout(2000);
  await page.mouse.up();
  await page.getByRole('button', { name: 'Suivant', exact: true }).click();
  await button('[ɹ] ·').waitFor();

  await open('/play');
  await button('Accent Lab').click();
  await page.getByRole('heading', { name: 'Accent Lab' }).waitFor();
  await button('Changer d’accent · États-Unis').waitFor();
  await button('Maintenir pour parler').waitFor();
  await button('Série suivante').click();
  await button('[ŋ]').waitFor();

  // No installed speech engine is necessary for the isolated words.
  const word = page.waitForResponse(r => r.ok() && new URL(r.url()).pathname.includes('/sounds/words/english-'));
  await open('/play/abc/numbers');
  await page.waitForFunction(() => window.readyWords >= 3);
  if (await page.evaluate(() => window.wordStarted)) throw new Error('Preload played a word before a tap');
  await button('Écouter le mot').click();
  const wordUrl = new URL((await word).url());
  if (!wordUrl.pathname.endsWith('.mp3') || !/^[a-f0-9]{16}$/.test(wordUrl.searchParams.get('v'))) {
    throw new Error('Bundled speech needs a versioned URL for returning learners');
  }
  await page.waitForFunction(() => window.wordPlayed);
  if (!await page.evaluate(() => window.wordReady)) throw new Error('Speaker tap did not use the prepared clip');
  await page.close();
  if (errors.length) throw new Error(errors.join('\n'));
  console.log('ok - French Accent Lab selection, sample, microphone, multiple rounds and bundled word audio');
}

// No credentials or provider calls in CI. Exercise the compiled Flutter
// player with a short mono PCM response and confirm a replay costs no request.
async function checkProgressiveSpeech(browser) {
  const page = await browser.newPage({viewport: {width: 390, height: 844}, serviceWorkers: 'block'});
  const requests = [];
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  await page.route('**/course-audio', async (route) => {
    const body = route.request().postDataJSON();
    if (body.kind === 'word') requests.push(body);
    const pcm = Buffer.alloc(24000);
    for (let i = 0; i < 6000; i++) pcm.writeInt16LE(Math.round(5000 * Math.sin(Math.PI * i / 30)), i * 2);
    await route.fulfill({
      headers: { 'Access-Control-Allow-Origin': new URL(BASE).origin, 'Content-Type': 'audio/pcm;rate=24000;channels=1' },
      body: pcm,
    });
  });
  await page.addInitScript(() => {
    window.deliveredWords = 0;
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function () {
      if (this.src.startsWith('data:audio/wav')) this.addEventListener('ended', () => {
        if (this.currentTime >= 0.49) window.deliveredWords++;
      }, {once: true});
      return play.call(this);
    };
  });
  const open = async (route) => {
    await page.goto('about:blank');
    await page.goto(new URL('#' + route, BASE).href);
    await page.waitForFunction(() => !document.getElementById('splash') && document.querySelector('flt-semantics-placeholder'), null, {timeout: 60000});
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  };
  const button = (name) => page.getByRole('button', {name}).first();
  await open('/course/french?from=en');
  await button(/Start this course|Commencer ce cours/).click();
  await page.waitForURL(/#\/(arrival|journey)/);
  await open('/play/abc/numbers');
  const word = button(/Écouter le mot|Listen to the word/);
  await word.waitFor();
  if (requests.length) throw new Error('English course generated speech before the first tap');
  for (const count of [1, 2]) {
    await word.click();
    await page.waitForFunction((n) => window.deliveredWords === n, count, {timeout: 15000});
  }
  if (requests.length !== 1 || requests[0].track !== 'french' || requests[0].text !== 'zéro') throw new Error('Expected a single request for zéro');
  if (errors.length) throw new Error(errors.join('\n'));
  await page.close();
  console.log('ok - English course waits until first play, then reuses the recorded word');
}

// Safari on iPad can identify as desktop Safari. Feed a known, continuous tone
// through the real worklet, Flutter hold control and preview player. A nonempty
// blob alone does not prove that a short recording can be heard to the end.
async function checkTabletReplay(browser) {
  const context = await browser.newContext({
    viewport: { width: 820, height: 1024 },
    userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15) AppleWebKit/605.1.15 Version/18.5 Safari/605.1.15',
    hasTouch: true,
    serviceWorkers: 'block',
  });
  await context.addInitScript(() => {
    Object.defineProperty(navigator, 'maxTouchPoints', { value: 5 });
    window.micRequests = 0;
    // Check ordering, not CPU speed. A physical press must not wait for
    // Flutter Web's accessibility click debounce before opening the device.
    document.addEventListener('pointerdown', () => {
      window.freshPress = true;
      setTimeout(() => { window.freshPress = false; }, 0);
    }, true);
    const getUserMedia = async () => {
      window.immediatePress = window.freshPress;
      window.micRequests++;
      const audio = new AudioContext();
      const tone = audio.createOscillator();
      const gain = audio.createGain();
      gain.gain.value = 0.25;
      const input = audio.createMediaStreamDestination();
      tone.connect(gain).connect(input);
      tone.start();
      await audio.resume();
      window.testStream = input.stream;
      return input.stream;
    };
    Object.defineProperty(navigator, 'mediaDevices', { value: { getUserMedia } });
    const create = URL.createObjectURL.bind(URL);
    URL.createObjectURL = (blob) => {
      const url = create(blob);
      if (blob.type?.startsWith('audio/')) window.preview = { url, blob, ends: [] };
      return url;
    };
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function () {
      const preview = window.preview;
      if (preview && this.src === preview.url) this.addEventListener('ended', () => preview.ends.push(this.currentTime), { once: true });
      return play.call(this);
    };
  });
  const page = await context.newPage();
  let modules = 0;
  page.on('request', (r) => { if (new URL(r.url()).pathname === '/microphone.js') modules++; });
  const button = (name) => page.getByRole('button', { name }).first();
  await page.goto(BASE);
  await page.waitForFunction(() => !document.getElementById('splash'), null, { timeout: 60000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  // The form the learner speaks about themselves in is asked with their first name, after the course is chosen.
  for (const label of ['Choisir un cours', 'Russe', 'Commencer ce cours', 'Féminin', 'C’est parti', 'Suivant', 'Commencer par les bases', 'Entrer dans la scène', 'Passer']) {
    await button(label).click({ timeout: 15000 });
    await page.waitForTimeout(800);
  }
  const box = await button('Maintenir pour parler').boundingBox();
  if (await page.evaluate(() => window.micRequests !== 0)) throw new Error('Microphone requested before a press');
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
  await page.mouse.down();
  await button('Arrêter et valider').waitFor({ timeout: 8000 });
  if (!await page.evaluate(() => window.immediatePress)) throw new Error('Microphone request was delayed past pointer down');
  await page.waitForTimeout(1100);
  await page.mouse.up();
  const replay = button('Écouter votre enregistrement');
  await replay.waitFor({ timeout: 8000 });
  if (await button('Valider').isVisible() || await button('Envoyer').isVisible()) throw new Error('Release should confirm local practice automatically');
  const duration = await page.evaluate(async () => {
    if (window.testStream.active) throw new Error('The tablet microphone was not released');
    if (window.preview.blob.type !== 'audio/wav') throw new Error('Expected a PCM recording on iPad');
    const wav = await window.preview.blob.arrayBuffer();
    const rate = new DataView(wav).getUint32(24, true);
    const samples = new Int16Array(wav, 44);
    if (samples.length < rate) throw new Error('The held recording was truncated');
    const quiet = (part) => part.every((sample) => Math.abs(sample) < 1000);
    if (quiet(samples.slice(0, rate / 5)) || quiet(samples.slice(-rate / 5))) throw new Error('Missing sound at the start or end');
    return samples.length / rate;
  });
  for (const count of [1, 2]) {
    await replay.click();
    await page.waitForFunction((n) => window.preview.ends.length === n, count, { timeout: 10000 });
    const end = await page.evaluate(() => window.preview.ends.at(-1));
    if (Math.abs(end - duration) > 0.1) throw new Error('The preview stopped before the end of the recording');
  }
  // The microphone keeps its place after a take: holding it again is the retry.
  const second = await button('Maintenir pour parler').boundingBox();
  await page.mouse.move(second.x + second.width / 2, second.y + second.height / 2);
  await page.mouse.down();
  await button('Arrêter et valider').waitFor({ timeout: 8000 });
  await page.waitForTimeout(530);
  await page.mouse.up();
  await replay.waitFor({ timeout: 8000 });
  if (!await page.evaluate(() => window.immediatePress && window.micRequests === 2 && !window.testStream.active && !window.preview.ends.length)) {
    throw new Error('Short second word did not create a fresh recording on release');
  }
  if (modules !== 1) throw new Error(`Expected one worklet download across both holds, got ${modules}`);
  await context.close();
  console.log('ok - tablet recording includes both ends, releases the microphone and replays twice');
}

(async () => {
  const browser = await chromium.launch({ args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'] });
  const context = await browser.newContext({ viewport: { width: 390, height: 844 } });
  await context.grantPermissions(['microphone'], { origin: new URL(BASE).origin });
  // Keeps the microphone streams the app opens, to check it gives them back.
  await context.addInitScript(() => {
    window.__streams = [];
    const open = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
    navigator.mediaDevices.getUserMedia = async (constraints) => {
      const stream = await open(constraints);
      window.__streams.push(stream);
      return stream;
    };
  });
  const page = await context.newPage();
  const scripts = new Map();
  page.on('response', (response) => {
    if (response.ok() && response.request().resourceType() === 'script') scripts.set(new URL(response.url()).pathname, response);
  });
  const errors = [];
  page.on('pageerror', (e) => errors.push(`page error: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console error: ${m.text()}`);
  });
  // Exercise the public November index that used to hide the new Cairo dialogue after a web release.
  const cairoAssets = new Set();
  page.on('response', (response) => {
    const path = new URL(response.url()).pathname;
    if (response.ok() && path.startsWith('/assets/assets/content/')) cairoAssets.add(path.slice('/assets/assets/'.length));
  });
  // The content files the page fetched (`catalog.json`, `chapters/<track>.json`…), in order: from the content bucket
  // (named by content, `chapters/<track>.<hash>.json`) or a plain copy of the repository's (CI), so the hash is dropped.
  const content = [];
  page.on('request', (r) => {
    const path = new URL(r.url()).pathname;
    const at = path.indexOf('/content/');
    if (at >= 0 && path.endsWith('.json')) content.push(path.slice(at + '/content/'.length).replace(/\.[0-9a-f]{12}\.json$/, '.json'));
  });
  const courseFiles = () => content.filter((f) => f === 'chapters.json' || f.startsWith('chapters/'));
  const expectCourseFiles = (expected, when) => {
    const got = courseFiles();
    if (JSON.stringify(got) !== JSON.stringify(expected)) throw new Error(`${when}: course files fetched ${JSON.stringify(got)}, expected ${JSON.stringify(expected)}`);
  };
  const ok = (what) => console.log(`ok - ${what}`);
  const button = (name, exact = true) => page.getByRole('button', { name, exact }).first();
  const tap = async (name, { exact = true, wait = 900 } = {}) => {
    await button(name, exact).click({ timeout: 15000 });
    await page.waitForTimeout(wait);
  };
  // Long lists (every course is offered) build only the rows on screen: scroll until the button exists.
  const scrollTo = async (name) => {
    for (let i = 0; i < 40 && (await button(name, false).count()) === 0; i++) {
      await page.mouse.move(195, 500);
      await page.mouse.wheel(0, 300);
      await page.waitForTimeout(250);
    }
  };
  const expectButton = async (name) => {
    await button(name).waitFor({ timeout: 15000 });
  };

  const waitForApp = async () => {
    await page.waitForFunction(() => !document.getElementById('splash'), null, { timeout: 60000 });
    await page.waitForTimeout(1500);
    // Flutter builds its accessibility tree on demand.
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
    await page.waitForTimeout(800);
  };
  const openApp = async (path) => {
    await page.goto(new URL(path, BASE).href, { waitUntil: 'load' });
    await waitForApp();
  };
  const switchHash = async (hash) => {
    const loaded = page.waitForEvent('load', { timeout: 30000 });
    await page.evaluate((value) => { location.hash = value; }, hash);
    await loaded;
    await waitForApp();
  };

  await openApp('/classic');
  ok('first frame');
  for (const stem of ['flutter_bootstrap', 'main.dart']) {
    const entry = [...scripts].find(([path]) => path.startsWith(`/${stem}.`));
    if (!entry) throw new Error(`Missing release script: ${stem}`);
    const hash = createHash('sha256').update(await entry[1].body()).digest('hex').slice(0, 16);
    if (entry[0] !== `/${stem}.${hash}.js`) throw new Error(`The URL of ${stem} does not identify the bytes the browser loaded`);
  }
  if (!content.includes('catalog.json')) throw new Error(`the catalog was not fetched (${JSON.stringify(content)})`);
  expectCourseFiles([], 'first visit');
  ok('a first visit fetches the catalog and no course');

  await tap('Feminine');
  await tap('Choose a course', { exact: false });
  // Explanations start in the interface's language (English in this browser); this run follows a French-taught course.
  await page.getByRole('checkbox', { name: 'French', exact: true }).click({ timeout: 15000 });
  await page.waitForTimeout(700);
  await scrollTo('Arabic (Egyptian)');
  expectCourseFiles([], 'the course list');
  await tap('Arabic (Egyptian)', { exact: false });
  await tap('Start this course', { exact: false, wait: 1500 });
  expectCourseFiles(['chapters/arabic-egyptian.json'], 'opening and starting Egyptian Arabic');
  if (!['content/chapters/arabic-egyptian.json', 'content/voices/arabic-egyptian.json'].every((path) => cairoAssets.has(path))) throw new Error('The Cairo chapters and voices were not loaded together.');
  ok('opened the current Egyptian Arabic course with the previous public index');

  // Before it, Melo asks the learner's first name and how the course is written (Egyptian Arabic: its script, Latin
  // letters, or both with one first).
  await expectButton('Let’s go');
  // Typed as a learner types: the field first, then the keys once Flutter's text input has the focus. (A value filled
  // in at once can reach the page before Flutter listens to it, and be lost on a slow machine.)
  await page.getByRole('textbox', { name: 'Your first name' }).click({ timeout: 15000 });
  await page.waitForFunction(() => ['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName), null, { timeout: 15000 });
  await page.keyboard.type('Alex', { delay: 50 });
  // The learner's own introduction appears under the field as they type: Cairo's «أنا اسمي …» with their name.
  await page.getByText('أنا اسمي Alex', { exact: true }).first().waitFor({ timeout: 15000 });
  await page.waitForTimeout(500);
  // The steps below read the course's script first (the labels of the practice pairs).
  const writing = page.getByRole('radio', { name: 'Both, Arabic script first', exact: true });
  await writing.or(button('Both, Arabic script first')).first().click({ timeout: 15000 });
  await page.waitForTimeout(500);
  await tap('Let’s go', { wait: 1500 });
  await page.getByText('Hello, Alex!', { exact: true }).waitFor({ timeout: 15000 });
  ok('Melo asks the first name and how the course is written, then greets the learner by name');

  // The first course ends the first run with a warm-up phrase.
  await expectButton('Record yourself');
  await tap('Start learning', { wait: 1500 });
  await tap('Enter the scene', { wait: 1200 });
  // The learner greets first ("صباح الخير"): the scene opens on their line, with the choice to say it or not.
  await expectButton('Continue without recording');
  ok('the first-run warm-up opens the first episode’s briefing, then the scene on the learner’s first line, with a choice');

  await tap('Record and compare', { wait: 1800 });
  await tap('Stop recording', { wait: 1200 });
  await expectButton('Play your recording');
  await tap('Play your recording', { wait: 600 });
  const mic = await page.evaluate(() => ({
    streams: window.__streams.length,
    live: window.__streams.flatMap((s) => s.getTracks()).filter((t) => t.readyState !== 'ended').length,
  }));
  if (mic.streams !== 1 || mic.live !== 0) throw new Error(`the microphone was not released after the take (${JSON.stringify(mic)})`);
  await tap('Record again', { wait: 1100 });
  await tap('Stop recording', { wait: 600 });
  await expectButton('Play your recording');
  ok('recorded, played and redid a take with the same control');
  await tap('I said it');
  await tap('Close');
  await expectButton('Resume lesson');
  await tap('Resume lesson');
  await expectButton('Next');
  ok('Home resumes on the next character turn');

  // The practice session and the mini-games are built by seeded shuffles (32-bit arithmetic that only the compiled
  // app runs as JavaScript numbers): the session opens on its pairs, each card a button named by its phrase; the
  // games wait for a Learn stop to be done, and say so.
  await page.evaluate(() => {
    location.hash = '#/classic/learn/arabic_egyptian_greet_and_introduce/practice';
  });
  await page.waitForTimeout(2000);
  await expectButton('صباح الخير, sabah el-kheir');
  await expectButton('Bonjour.');
  await tap('صباح الخير, sabah el-kheir', { wait: 400 });
  await tap('Bonjour.', { wait: 900 });
  await expectButton('صباح الخير, sabah el-kheir, matched');
  ok('the practice session starts with French meanings, and a pair matches');
  await page.evaluate(() => {
    location.hash = '#/classic/play';
  });
  await page.waitForTimeout(1500);
  // The Play tab is always there; before a Learn stop it leads to the first lesson.
  await expectButton('Play');
  await expectButton('Learn my first phrases');
  ok('the Play tab waits for a first Learn stop, and leads to it');

  await page.evaluate(() => {
    location.hash = '#/classic/account';
  });
  await page.waitForTimeout(2000);
  await tap('Light');
  await tap('Larger text', { wait: 1200 });
  // Flutter puts a group's texts in its aria-label.
  const size = await page.evaluate(() =>
    [...document.querySelectorAll('flt-semantics')].some((e) => /Text size 115%/.test(`${e.getAttribute('aria-label') || ''} ${e.textContent || ''}`)),
  );
  if (!size) throw new Error('the text size did not change to 115%');
  ok('Settings › Display: light theme, text size 115%');

  // Coming back: the learner's course is read before the first frame (no other), and Home offers its next mission.
  content.length = 0;
  await page.evaluate(() => {
    location.hash = '#/classic/';
  });
  await page.reload({ waitUntil: 'load' });
  await waitForApp();
  await expectButton('Resume lesson');
  await button('from French', false).waitFor({ timeout: 15000 });
  expectCourseFiles(['chapters/arabic-egyptian.json'], 'a reload');
  ok('a reload opens Home with the French course and its saved lesson');

  // A previous classic enrollment must not swallow the new welcome screen.
  await openApp('/');
  await expectButton('Choisir un cours');
  if (new URL(page.url()).hash !== '#/welcome') throw new Error('The main route must stay unprefixed');
  await page.getByRole('heading', { name: 'Apprenez une langue en la pratiquant' }).waitFor({ timeout: 15000 });
  await tap('Choisir un cours');
  await button('Russe', false).waitFor({ timeout: 15000 });
  if (await button('Arabe (marocain)', false).count()) throw new Error('The first list should only show the language');
  await tap('Arabe', { exact: false });
  await button('Marocain (darija)', false).waitFor({ timeout: 15000 });
  await button('Égyptien', false).waitFor({ timeout: 15000 });
  await tap('Fermer');
  await tap('Chinois', { exact: false });
  for (const name of ['Simplifié', 'Mandarin', 'Cantonais']) {
    await button(name, false).waitFor({ timeout: 15000 });
  }
  await tap('Fermer');
  ok('the French catalog lets the learner choose a language before its version');

  // Existing testers can still use their bookmarked link. Change a preference
  // there, paste a main-route hash in this tab and check it survived the switch.
  await openApp('/new-v');
  await expectButton('Choisir un cours');
  if (new URL(page.url()).hash !== '#/new-v/welcome') throw new Error('The bookmarked URL lost its prefix');
  // The language switch shows two letters (FR, EN) and is named in full for assistive technology.
  await button('English').click({ timeout: 15000 });
  await expectButton('Choose a course');
  await switchHash('#/');
  await page.getByRole('heading', { name: 'Learn a language by using it' }).waitFor({ timeout: 15000 });
  if (new URL(page.url()).hash !== '#/welcome') throw new Error('The main route kept the bookmark prefix');
  await switchHash('#/classic/');
  await expectButton('Resume lesson');
  await button('from French', false).waitFor({ timeout: 15000 });
  ok('the root shares new-v preferences, switching to classic restores its own course');

  await checkTabletReplay(browser);
  await checkAccentLab(browser);
  await checkProgressiveSpeech(browser);
  await browser.close();
  if (errors.length) throw new Error(`${errors.length} page error(s):\n  ${errors.join('\n  ')}`);
  ok('no page errors');
})().catch((e) => {
  console.error(`not ok - ${e.message}`);
  process.exit(1);
});
