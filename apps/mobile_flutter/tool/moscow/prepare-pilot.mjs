// Prepare an isolated, French-to-Russian guest preview of the Flutter release.
// Run from the Flutter app with arguments: path to web release, empty site dist.
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [build, out] = process.argv.slice(2);
if (!build || !out || !existsSync(join(build, 'main.dart.js'))) {
  throw Error('Expected Flutter web build and destination directory');
}
const copy = (from, to = from) => cpSync(from, join(out, to), { recursive: true });
cpSync(build, out, {
  recursive: true,
  filter: (path) => !/\.symbols$|skwasm|webparagraph|wimp\./.test(path),
});
for (const name of readdirSync('web').filter((name) => name.startsWith('moscow-scene.'))) {
  copy(join('web', name), name);
}
const save = (name, text) => writeFileSync(join(out, name), text);
save('config.json', JSON.stringify({ contentBaseUrl: '/data/' }));
mkdirSync(join(out, 'data'), { recursive: true });
save('data/index.json', JSON.stringify({ files: {} }));
for (const name of [
  'catalog',
  'cast',
  'skills',
  'examples',
  'chapters/russian',
  'voices/russian',
  'narration/fr/russian',
]) {
  copy('assets/content/' + name + '.json', 'data/content/' + name + '.json');
}
for (const name of readdirSync('assets/audio/lines').filter((n) => n.startsWith('russian-'))) {
  copy(join('assets/audio/lines', name), join('data/audio/lines', name));
}
const init = `<script>
  const key = 'flutter.langquest.learner.new-v';
  if (!localStorage.getItem(key)) {
    const learner = { v:1, uiLanguage:'fr', activeCourseId:'russian|fr',
      enrollments:[{trackId:'russian',source:'fr', enrolledAt:new Date().toISOString()}],
      placeSounds:true };
    localStorage.setItem(key, JSON.stringify(JSON.stringify(learner)));
  }
  if(!location.hash || location.hash === '#/') {
    history.replaceState(null,'',location.pathname+location.search+'#/play/moscow');
  }
</script>`;
save(
  'index.html',
  readFileSync(join(build, 'index.html'), 'utf8')
    .replace('<title>LangQuest</title>', '<title>Balade à Moscou · LangQuest</title>')
    .replace('<script src="flutter_bootstrap.js"', init + '\n  <script src="flutter_bootstrap.js"'),
);
