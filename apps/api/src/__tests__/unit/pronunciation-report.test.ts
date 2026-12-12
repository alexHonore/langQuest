/**
 * `POST /v1/speech/pronunciation-report`: a mission's takes listened to in ONE model call at its end (the owner's cost
 * rule of 2026-12-11), through the real app and the real `@langquest/ai` judge with the offline fake OpenRouter. The
 * takes reach the model as audio parts after their phrases; the report comes back per phrase in the order sent, with
 * what went well and what to rework mapped to phrases; silent takes are never sent (all silent: no call at all); only
 * published content of the enrollment's variety; nothing is recorded as mastery evidence.
 */
import { bytesToBase64, pcm16ToWav } from '@langquest/ai/util';
import { PronunciationReportResponseSchema, apiEnvelope } from '@langquest/contracts';
import { describe, expect, it } from 'vitest';
import { enrollmentRow, profileRow, routeHarness, type DbRow } from './route-fixtures';

const LEARNER = '11111111-1111-4111-8111-111111111111';
const NOW = () => new Date().toISOString();
const tone = (ms: number, hz: number, rate = 16_000): Uint8Array => {
  const n = Math.round((ms / 1000) * rate);
  const out = new Uint8Array(n * 2);
  const view = new DataView(out.buffer);
  for (let i = 0; i < n; i += 1) view.setInt16(i * 2, Math.round(Math.sin((2 * Math.PI * hz * i) / rate) * 0.3 * 32767), true);
  return out;
};
const take = (hz: number) => bytesToBase64(pcm16ToWav(tone(700, hz), 16_000));
const expression = (variety: string, text: string, state = 'published'): DbRow => ({ id: crypto.randomUUID(), target_variety_id: variety, canonical_text: text, state, intent_id: 'greet', origin: 'authored', register: 'neutral', difficulty: 1, reviewed: true, reviewer_id: null, scenario_tags: [], phonetic_annotations: {}, script_annotations: {}, content_rights_id: null, created_at: NOW(), updated_at: NOW() });

const line = (n: number, score: number, tip = '') => ({ line: n, targetIpa: 't', heardIpa: 'h', heard: 'x', matchesTarget: true, score, words: [{ word: 'w', status: score >= 90 ? 'good' : 'mispronounced', tip: score >= 90 ? null : 'tip' }], tip });

async function setup(options: { openRouter?: boolean } = {}) {
  const h = routeHarness({ openRouter: options.openRouter ?? true });
  h.db.seed('profiles', [profileRow(LEARNER)]);
  const [russian] = h.db.seed('user_course_enrollments', [enrollmentRow(LEARNER, 'russian', { source_language_code: 'fr' })]);
  const [hello, how, nice, japanese] = h.db.seed('expressions', [expression('ru', 'Здравствуйте!'), expression('ru', 'Как у вас дела?'), expression('ru', 'Очень приятно.'), expression('ja', 'こんにちは')]);
  const id = (row: DbRow | undefined) => ({ id: row!.id as string });
  return { h, token: await h.token(LEARNER), russian: id(russian), hello: id(hello), how: id(how), nice: id(nice), japanese: id(japanese) };
}
type Fixture = Awaited<ReturnType<typeof setup>>;

const takeOf = (expressionId: string, hz: number, peakLevelDb = -14) => ({ expressionId, audio: { source: 'inline', base64: take(hz), encoding: 'wav', sampleRateHz: 16_000 }, recording: { peakLevelDb } });
const body = (f: Fixture, takes: unknown[]) => ({ enrollmentId: f.russian.id, targetVarietyId: 'ru', missionId: crypto.randomUUID(), takes, clientRequestId: crypto.randomUUID() });
const Envelope = apiEnvelope(PronunciationReportResponseSchema);

describe('POST /v1/speech/pronunciation-report (one AI report per mission)', () => {
  it('one model call for every take; the report comes back per phrase, in order, with strengths and focus mapped to phrases', async () => {
    const f = await setup();
    f.h.openrouter.chat = () =>
      JSON.stringify({
        lines: [line(1, 64, 'Dites « ZDRAST-vouï-té ».'), line(2, 92), line(3, 58, '« pri-YAT-na »')],
        summary: 'Clair, avec un accent.',
        strengths: ['Le rythme de « Как у вас дела? »'],
        focus: [{ title: 'Les o non accentués', tip: 'Un o hors de l’accent se dit « a ».', lines: [3, 1] }],
      });
    const takes = [takeOf(f.hello.id, 220), takeOf(f.how.id, 330), takeOf(f.nice.id, 440)];
    const res = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, takes) });
    expect(res.status, JSON.stringify(res.json)).toBe(200);
    const parsed = Envelope.parse(res.json);
    if (!parsed.ok) throw new Error('expected ok');
    expect(parsed.data.lines.map((l) => [l.expressionId, l.score, l.band, l.tip])).toEqual([
      [f.hello.id, 64, 'clear_accent', 'Dites « ZDRAST-vouï-té ».'],
      [f.how.id, 92, 'native_like', ''],
      [f.nice.id, 58, 'clear_accent', '« pri-YAT-na »'],
    ]);
    expect(parsed.data).toMatchObject({ method: 'ai_listening', score: 71, band: 'clear_accent', summary: 'Clair, avec un accent.', strengths: ['Le rythme de « Как у вас дела? »'] });
    expect(parsed.data.focus).toEqual([{ title: 'Les o non accentués', tip: 'Un o hors de l’accent se dit « a ».', expressionIds: [f.hello.id, f.nice.id] }]);

    const chat = f.h.openrouter.callsTo('/chat/completions');
    expect(chat).toHaveLength(1);
    const parts = (chat[0]!.body!.messages as { content: { type: string; text?: string; input_audio?: { data: string } }[] }[])[0]!.content;
    expect(parts.map((p) => p.type)).toEqual(['text', 'text', 'input_audio', 'text', 'input_audio', 'text', 'input_audio']);
    expect(parts[0]!.text).toContain('learners whose first language is French');
    expect(parts[3]!.text).toBe('Recording 2: the phrase "Как у вас дела?".');
    expect(parts[4]!.input_audio!.data).toBe(takes[1]!.audio.base64);

    await f.h.flush();
    expect(f.h.db.rows('learning_observations')).toHaveLength(0);
    expect(f.h.db.rows('xp_ledger')).toHaveLength(0);
    const ledger = f.h.db.rows('ai_requests');
    expect(ledger).toHaveLength(1);
    expect(ledger[0]).toMatchObject({ task: 'pronunciation_feedback', success: true });
  });

  it('a silent take is answered no_speech and not sent; the others are judged in one call', async () => {
    const f = await setup();
    f.h.openrouter.chat = () => JSON.stringify({ lines: [line(1, 80, 'tip')], summary: 's', strengths: [], focus: [{ title: 't', tip: 'x', lines: [1] }] });
    const res = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, [takeOf(f.hello.id, 220, -72), takeOf(f.nice.id, 440)]) });
    expect(res.status, JSON.stringify(res.json)).toBe(200);
    expect(res.json.data.lines.map((l: { band: string; score: number | null }) => [l.band, l.score])).toEqual([
      ['no_speech', null],
      ['clear_accent', 80],
    ]);
    expect(res.json.data.focus).toEqual([{ title: 't', tip: 'x', expressionIds: [f.nice.id] }]);
    const parts = (f.h.openrouter.callsTo('/chat/completions')[0]!.body!.messages as { content: { type: string }[] }[])[0]!.content;
    expect(parts.filter((p) => p.type === 'input_audio')).toHaveLength(1);
  });

  it('every take silent: no model call, nothing claimed', async () => {
    const f = await setup();
    const res = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, [takeOf(f.hello.id, 220, -80)]) });
    expect(res.status).toBe(200);
    expect(res.json.data).toMatchObject({ score: null, band: 'no_speech', strengths: [], focus: [], model: null });
    expect(f.h.openrouter.callsTo('/chat/completions')).toHaveLength(0);
  });

  it('only published content of the enrollment\'s variety; 1 to 12 takes', async () => {
    const f = await setup();
    const other = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, [takeOf(f.hello.id, 220), takeOf(f.japanese.id, 330)]) });
    expect(other.status).toBe(422);
    const none = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, []) });
    expect(none.status).toBe(422);
    const many = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, Array.from({ length: 13 }, () => takeOf(f.hello.id, 220))) });
    expect(many.status).toBe(422);
    expect(f.h.openrouter.callsTo('/chat/completions')).toHaveLength(0);
  });

  it('a report that misses a phrase is a provider error, never a report completed by guesswork', async () => {
    const f = await setup();
    f.h.openrouter.chat = () => JSON.stringify({ lines: [line(1, 70)], summary: '', strengths: [], focus: [] });
    const res = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, [takeOf(f.hello.id, 220), takeOf(f.how.id, 330)]) });
    expect(res.status).toBe(503);
    expect(res.json.error.code).toBe('provider_unavailable');
  });

  it('without AI on the deployment: capability_unsupported', async () => {
    const f = await setup({ openRouter: false });
    const res = await f.h.call('/v1/speech/pronunciation-report', { token: f.token, body: body(f, [takeOf(f.hello.id, 220)]) });
    expect(res.status).toBe(501);
    expect(res.json.error.code).toBe('capability_unsupported');
  });
});
