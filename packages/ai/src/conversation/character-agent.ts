/**
 * Character agent (§3.7, §8.3): natural in-dialect replies from a compact, safe context; handles the learner
 * commands slower / repeat / translate / example / meaning / hint / skip; every generated line passes the
 * language guard (re-prompt once, then native recovery line + quality incident — never silent mislabeling).
 *
 * A caller that can use the spoken line before the whole reply is written passes `onDraft` / `onLine`
 * (`CharacterRespondInput`): the line is the first field of the reply, so the guard and the voice start on it while
 * the model writes the rest. The guard still decides what a learner sees: `onLine` comes only for a line it passed.
 */
import { CharacterTurnSchema, findLanguage, type CharacterTurn, type ConversationCommand, type ConversationContext, type LearnerTurnInput, type ReasoningEffort, type SourceLanguageCode, type TextReasoner } from '@langquest/contracts';
import { CharacterGenerationSchema, ExplanationSchema, buildCharacterPrompt, buildExplanationPrompt, type CharacterPersona } from '../prompts/builders';
import { preparedHelp } from '../semantic/course-bank';
import { LanguageGuard, detectScript, type GuardResult } from '../prompts/language-guard';
import { getPromptPack } from '../prompts/packs';
import { newId } from '../util';
import { firstStringField } from './partial-line';

/**
 * A learner is waiting on everything this agent asks a model for, so it asks for an answer without hidden thinking,
 * from the models that allow it (the reasoner sends the value to no other model, and a profile can overrule it).
 * Measured on the live API (2026-12-25): GPT 6 Luna wrote the same reply with its spoken line complete after 0.5 s
 * instead of 2.2 s, and Claude Haiku 5.5 wrote a hint in one request instead of two (thinking had used up the
 * output budget of the first).
 */
export const CALL_REASONING_EFFORT: ReasoningEffort = 'none';

/**
 * Whether a learner who reads the Latin alphabet can read a help sentence at all: false when it holds letters and
 * not one of them is Latin. A sentence that quotes the course language still has its own words, so it passes.
 * Help for a learner who reads another alphabet is not judged.
 */
function readable(text: string, source: SourceLanguageCode): boolean {
  if (findLanguage(source)?.defaultScript !== 'Latn') return true;
  const { dominant, counts } = detectScript(text);
  return dominant === 'none' || !!counts.Latn;
}

export interface CharacterRespondInput {
  context: ConversationContext;
  persona: CharacterPersona;
  learnerInput: LearnerTurnInput | null;
  lastCharacterText: string | null;
  traceId?: string;
  /** Abort signal for barge-in cancellation. */
  signal?: AbortSignal;
  /**
   * A generated reply's spoken line is written and the local rules do not reject it. Nothing else has checked it
   * yet, so it is only for work that can be thrown away (starting the voice): it is not shown to anyone.
   */
  onDraft?: (text: string) => void;
  /**
   * The line passed the language guard and can be shown; the rest of the reply follows with the turn `respond`
   * returns, which is the only final one. Comes again, with another line, when the reply had to be written again.
   * Neither callback is called for a replayed line, a prepared one or a help answer.
   */
  onLine?: (text: string) => void;
}

export interface CharacterAgentResult {
  turn: CharacterTurn;
  guard: GuardResult | null;
  usedRecoveryLine: boolean;
  /** The exact spoken text came from the public course script. */
  preparedSpeech?: boolean;
  /** `slower`/`repeat` replay the previous line; the API applies the slow TTS rate. */
  playbackRate: number;
  model: string | null;
}

export interface CharacterResponder {
  respond(input: CharacterRespondInput): Promise<CharacterAgentResult>;
}

export interface CharacterAgentOptions {
  reasoner: TextReasoner;
  guard?: LanguageGuard;
  idFactory?: () => string;
  clock?: () => number;
}

const SLOW_RATE = 0.75;

export class CharacterAgent implements CharacterResponder {
  private readonly reasoner: TextReasoner;
  private readonly guard: LanguageGuard;
  private readonly idFactory: () => string;
  private readonly clock: () => number;

  constructor(options: CharacterAgentOptions) {
    this.reasoner = options.reasoner;
    this.guard = options.guard ?? new LanguageGuard();
    this.idFactory = options.idFactory ?? newId;
    this.clock = options.clock ?? Date.now;
  }

  async respond(input: CharacterRespondInput): Promise<CharacterAgentResult> {
    const startedAt = this.clock();
    const command = input.learnerInput?.kind === 'command' ? input.learnerInput.command : null;
    if (command === 'slower' || command === 'repeat') return this.replay(input, command, startedAt);
    if (command === 'translate' || command === 'meaning' || command === 'example' || command === 'hint') return this.explain(input, command, startedAt);
    return this.generate(input, command, startedAt);
  }

  private async replay(input: CharacterRespondInput, command: 'slower' | 'repeat', startedAt: number): Promise<CharacterAgentResult> {
    const pack = getPromptPack(input.context.language.targetVariety);
    const text = input.lastCharacterText ?? pack.recoveryLine.text;
    const turn = this.makeTurn(input, { text, transliteration: input.lastCharacterText ? null : pack.recoveryLine.transliteration, sourceGloss: null, expression: 'talking', respondsToCommand: command, tentativeObjectiveIds: [], endsConversation: false }, null, startedAt);
    return { turn, guard: null, usedRecoveryLine: !input.lastCharacterText, playbackRate: command === 'slower' ? SLOW_RATE : 1, model: null };
  }

  private async explain(input: CharacterRespondInput, command: 'translate' | 'meaning' | 'example' | 'hint', startedAt: number): Promise<CharacterAgentResult> {
    const prepared = preparedHelp(input.context, input.lastCharacterText, command);
    const explanation = prepared ?? await this.reasoner.generateStructured(
      'source_explanation', input.context.language,
      buildExplanationPrompt({ context: input.context, persona: input.persona, command, lastCharacterText: input.lastCharacterText, learnerText: null }),
      ExplanationSchema, { traceId: input.traceId, reasoningEffort: CALL_REASONING_EFFORT },
    );
    const pack = getPromptPack(input.context.language.targetVariety);
    const spoken = explanation.example?.target ?? input.lastCharacterText ?? pack.recoveryLine.text;
    let guard: GuardResult | null = null;
    let text = spoken;
    let transliteration = explanation.example?.transliteration ?? null;
    let usedRecoveryLine = false;
    if (explanation.example) {
      // The lesson compiler already fixed the script and variety for prepared
      // examples. Keep the local guard without paying for another classifier.
      guard = prepared
        ? this.guard.checkHeuristic(explanation.example.target, input.context.language.targetVariety, input.context.language.targetScriptMode,
            { allowTransliterationOnly:false, sourceLanguage:input.context.language.sourceLanguage,
              regionalPreference:input.context.language.regionalPreference ?? null, track:input.context.language.targetTrack })
        : await this.guard.check(explanation.example.target, input.context.language, { task: 'source_explanation', allowTransliterationOnly: false });
      if (!guard.ok) {
        text = input.lastCharacterText ?? pack.recoveryLine.text;
        transliteration = input.lastCharacterText ? null : pack.recoveryLine.transliteration;
        usedRecoveryLine = !input.lastCharacterText;
      }
    }
    // The help sentence is for the learner's own language. Tried on the model with a learner's lines in the
    // prompt, a hint came back with it in Russian for a French speaker. A sentence the learner cannot read is
    // not shown: the translation of the suggested line takes its place, when that line is the one shown.
    const source = input.context.language.sourceLanguage;
    const shown = explanation.example && text === explanation.example.target ? explanation.example.gloss : null;
    const help = readable(explanation.explanation, source) ? explanation.explanation : shown && readable(shown, source) ? shown : null;
    const turn = this.makeTurn(input, { text, transliteration, sourceGloss: help, expression: command === 'hint' ? 'friendly_success' : 'talking', respondsToCommand: command, tentativeObjectiveIds: [], endsConversation: false }, null, startedAt);
    return { turn, guard, usedRecoveryLine, preparedSpeech: !!prepared && !usedRecoveryLine, playbackRate: 1, model: null };
  }

  private async generate(input: CharacterRespondInput, command: ConversationCommand | null, startedAt: number): Promise<CharacterAgentResult> {
    const learnerText = learnerTextOf(input.learnerInput);
    if (input.learnerInput?.kind === 'audio' && learnerText === null) {
      throw new Error('Audio learner turns must be transcribed before the character agent runs (transcriptHint missing)');
    }
    const pack = getPromptPack(input.context.language.targetVariety);
    let repairHint: string | null = null;
    let lastGuard: GuardResult | null = null;
    for (let attempt = 0; attempt < 2; attempt += 1) {
      input.signal?.throwIfAborted();
      const prompt = buildCharacterPrompt({ context: input.context, persona: input.persona, learnerText, command, lastCharacterText: input.lastCharacterText, repairHint });
      const early = this.earlyLine(input);
      let generated;
      try {
        generated = await this.reasoner.generateStructured('character_dialogue', input.context.language, prompt, CharacterGenerationSchema, { traceId: input.traceId, reasoningEffort: CALL_REASONING_EFFORT, ...(early ? { onPartialText: early.read } : {}) });
        input.signal?.throwIfAborted();
      } catch (error) {
        early?.cancel();
        throw error;
      }
      // The line was already sent to the guard while the rest of the reply was written: the same verdict, asked once.
      const guard = await (early?.verdictOf(generated.text) ?? this.guard.check(generated.text, input.context.language, { task: 'character_dialogue' }));
      lastGuard = guard;
      if (guard.ok) {
        const turn = this.makeTurn(input, { ...generated, respondsToCommand: command === 'skip' ? 'skip' : generated.respondsToCommand }, null, startedAt);
        return { turn, guard, usedRecoveryLine: false, playbackRate: 1, model: null };
      }
      repairHint = guard.issues.map((i) => `${i.kind}: ${i.detail}`).join('; ');
    }
    // Two failures: honest in-variety recovery line (incident already recorded by the guard).
    const turn = this.makeTurn(input, { text: pack.recoveryLine.text, transliteration: pack.recoveryLine.transliteration, sourceGloss: null, expression: 'confusion', respondsToCommand: null, tentativeObjectiveIds: [], endsConversation: false }, null, startedAt);
    return { turn, guard: lastGuard, usedRecoveryLine: true, playbackRate: 1, model: null };
  }

  /**
   * Reads one attempt's reply while it is written. Once its spoken line is complete: a line the local rules reject
   * starts nothing (it will be written again); any other line is announced as a draft and sent to the language guard
   * at once, and announced as a line when the guard passes it. `verdictOf` gives that verdict for the final text, so
   * the guard is never asked twice about the same line; when the final text is another one, or the attempt failed
   * (`cancel`), nothing more is announced. A reply the client had to ask for again by itself (the connection to the
   * model was cut) is written from its start a second time within the same attempt: the same line changes nothing,
   * another line is announced after the first, and the caller keeps the last one (each passed the same checks).
   * Null when the caller wants neither announcement.
   */
  private earlyLine(input: CharacterRespondInput): { read: (soFar: string) => void; verdictOf: (text: string) => Promise<GuardResult> | null; cancel: () => void } | null {
    if (!input.onDraft && !input.onLine) return null;
    const language = input.context.language;
    const tell = (callback: ((text: string) => void) | undefined, text: string): void => {
      try {
        if (!input.signal?.aborted) callback?.(text);
      } catch {
        // A listener that fails does not fail the reply.
      }
    };
    let seen: string | null = null;
    let verdict: Promise<GuardResult> | null = null;
    return {
      read: (soFar) => {
        const line = firstStringField(soFar, 'text');
        if (line === null || line === seen) return;
        seen = line;
        verdict = null;
        const local = this.guard.checkHeuristic(line, language.targetVariety, language.targetScriptMode, { sourceLanguage: language.sourceLanguage, regionalPreference: language.regionalPreference ?? null, track: language.targetTrack });
        if (!local.ok) return;
        tell(input.onDraft, line);
        const checking = this.guard.check(line, language, { task: 'character_dialogue' });
        verdict = checking;
        checking.then(
          (result) => {
            if (result.ok && seen === line) tell(input.onLine, line);
          },
          () => {}, // raised again where the verdict is awaited
        );
      },
      verdictOf: (text) => {
        if (text === seen) return verdict;
        seen = null;
        return null;
      },
      cancel: () => {
        seen = null;
      },
    };
  }

  private makeTurn(
    input: CharacterRespondInput,
    gen: { text: string; transliteration: string | null; sourceGloss: string | null; expression: CharacterTurn['expression']; respondsToCommand: ConversationCommand | null; tentativeObjectiveIds: string[]; endsConversation: boolean },
    model: string | null,
    startedAt: number,
  ): CharacterTurn {
    return CharacterTurnSchema.parse({
      turnId: this.idFactory(),
      characterId: input.persona.id,
      text: gen.text.slice(0, 1200),
      transliteration: gen.transliteration,
      sourceGloss: gen.sourceGloss,
      expression: gen.expression,
      respondsToCommand: gen.respondsToCommand,
      tentativeObjectiveIds: gen.tentativeObjectiveIds,
      audio: null,
      endsConversation: gen.endsConversation,
      model,
      latencyMs: Math.max(0, this.clock() - startedAt),
    });
  }
}

export const learnerTextOf = (input: LearnerTurnInput | null): string | null => {
  if (!input) return null;
  switch (input.kind) {
    case 'text':
      return input.text;
    case 'transcript':
      return input.text;
    case 'audio':
      return input.transcriptHint;
    default:
      return null;
  }
};
