/** §6.2 — speaking and AI endpoints. */
import { z } from 'zod';
import { CourseTrackIdSchema, SourceLanguageCodeSchema, VarietyIdSchema } from '../catalog';
import { CapabilitySchema } from '../ai/capability';
import { CharacterTurnSchema, ConversationSessionStateSchema, EvaluatorOutputSchema, LEARNER_PHRASE_LIMITS, LearnerTurnInputSchema, ShortLivedSessionSchema } from '../ai/conversation';
import { AudioEncodingSchema, AudioInputSchema, AudioOutputSchema, SpeechEvaluationResultSchema, TranscriptResultSchema } from '../ai/io';
import { AiTaskNameSchema } from '../ai/model-profile';
import { ConversationModeSchema, ConversationStateSchema, SpeechRetentionSchema } from '../enums';
import { KeySchema, MillisSchema, NonNegativeIntSchema, TimestamptzSchema, UuidSchema } from '../primitives';
import { PronunciationFeatureSchema } from '../ai/capability';
import { ApiErrorSchema } from './common';

// --- speech detection (non-speech / recognizer-hallucination gate) ----------

/**
 * Why a learner recording was NOT credited as speech: the honest "I didn't hear you, try again" outcome. The server's
 * gate (`@langquest/ai/speech/speech-detection`) decides this before any meaning judgement, score, skill or XP credit:
 * - `empty_transcript`: the recognizer returned nothing (or punctuation only);
 * - `silent_audio`: the server measured the decoded PCM/WAV clip as silent (peak below the silence floor);
 * - `client_silence`: the recorder's own metering never rose above the silence floor during the take;
 * - `no_speech_probability`: every segment is silence by the recognizer's own no-speech / log-probability signals;
 * - `known_hallucination`: the transcript is only a known recognizer silence hallucination (YouTube outros,
 *   subtitle credits such as "Sous-titres réalisés par la communauté d'Amara.org", "ご視聴ありがとうございました");
 * - `non_speech_annotation`: only annotations such as "[Music]" / "♪";
 * - `repetition_loop`: a repetitive decoding loop: the recognizer's own `compression_ratio` above Whisper's threshold (2.4)
 *   on every segment, or a repetitive text with weak acoustic evidence.
 */
export const NO_SPEECH_REASON_VALUES = ['empty_transcript', 'silent_audio', 'client_silence', 'no_speech_probability', 'known_hallucination', 'non_speech_annotation', 'repetition_loop'] as const;
export const NoSpeechReasonSchema = z.enum(NO_SPEECH_REASON_VALUES);
export type NoSpeechReason = z.infer<typeof NoSpeechReasonSchema>;

/** Server verdict on a learner recording: `reason` is set exactly when no speech was detected. */
export const SpeechDetectionSchema = z
  .object({ speechDetected: z.boolean(), reason: NoSpeechReasonSchema.nullable() })
  .refine((v) => v.speechDetected === (v.reason === null), { message: 'reason is set exactly when speechDetected is false', path: ['reason'] });
export type SpeechDetection = z.infer<typeof SpeechDetectionSchema>;

/**
 * Optional recorder metadata sent with a learner recording. It can only make the outcome more conservative: a take whose
 * metering never rose above the silence floor is answered "no speech" without a recognizer call; it never earns credit.
 */
export const RecordingSignalsSchema = z.object({
  /** Loudest recorder metering sample of the take in dBFS (expo-audio `metering`); null when metering was unavailable. */
  peakLevelDb: z.number().min(-200).max(20).nullable(),
});
export type RecordingSignals = z.infer<typeof RecordingSignalsSchema>;

// --- conversation -----------------------------------------------------------

/**
 * What the session practises. `mission` scopes the character to a mission's objectives; `audio_lesson`
 * grounds it in a library lesson (optionally specific transcript segments the learner picked); `free`
 * is open conversation in the enrollment's variety. Persisted as sent (`conversation_sessions.scope`).
 */
export const ConversationSessionScopeSchema = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('mission'), missionId: UuidSchema }),
  z.object({ kind: z.literal('audio_lesson'), audioLessonId: UuidSchema, transcriptSegmentIds: z.array(UuidSchema).max(200).optional() }),
  z.object({ kind: z.literal('free') }),
  z.object({
    kind: z.literal('moscow'),
    person: z.enum(['olga', 'dima', 'valentina', 'dmitri']),
    cue: z.string().regex(/^[a-z]{1,12}$/),
    tea: z.boolean().optional(),
  }),
]);
export type ConversationSessionScope = z.infer<typeof ConversationSessionScopeSchema>;

/**
 * Course phrases the learner has already said, named by expression id (§3.2 "level-aware AI partner"): `known` said
 * alone and understood, `shaky` said with help. Ids only: the server reads each line from the published course of the
 * enrollment's variety, so nothing the client writes reaches a prompt. Sent with each request rather than stored: it
 * is what the learner knows now. The most useful ids come first; an id the course does not have is ignored.
 */
export const LearnerPhraseIdsSchema = z.object({
  known: z.array(UuidSchema).max(LEARNER_PHRASE_LIMITS.known).default([]),
  shaky: z.array(UuidSchema).max(LEARNER_PHRASE_LIMITS.shaky).default([]),
});
export type LearnerPhraseIds = z.infer<typeof LearnerPhraseIdsSchema>;

export const ConversationSessionCreateRequestSchema = z
  .object({
    enrollmentId: UuidSchema,
    missionId: UuidSchema.optional(),
    scenarioId: UuidSchema.optional(),
    characterId: UuidSchema.optional(),
    mode: ConversationModeSchema.default('push_to_talk'),
    /** Client-generated idempotency key for session creation. */
    clientSessionId: UuidSchema,
    inputEncoding: AudioEncodingSchema.default('opus'),
    speechRetention: SpeechRetentionSchema.optional(),
    /** Optional; when omitted the server derives `mission` from `missionId` or `free`. */
    scope: ConversationSessionScopeSchema.optional(),
    /** The learner's own phrases, for the opening line (see `LearnerPhraseIdsSchema`). */
    learnerPhrases: LearnerPhraseIdsSchema.optional(),
  })
  .refine((v) => !v.scope || v.scope.kind !== 'mission' || !v.missionId || v.scope.missionId === v.missionId, { message: 'scope.missionId must match missionId', path: ['scope', 'missionId'] });
export type ConversationSessionCreateRequest = z.infer<typeof ConversationSessionCreateRequestSchema>;

export const ConversationSessionCreateResponseSchema = z.object({
  session: ConversationSessionStateSchema,
  provider: ShortLivedSessionSchema,
  character: z.object({ id: UuidSchema, name: z.string(), role: z.string(), targetVarietyId: VarietyIdSchema, syntheticVoice: z.boolean(), portraitAssetId: UuidSchema.nullable() }),
  /** Honest capability snapshot so the UI never shows an unavailable waveform/score. */
  capabilities: z.object({ realtime: CapabilitySchema, recognition: CapabilitySchema, synthesis: CapabilitySchema, pronunciation: CapabilitySchema }),
  objectives: z.array(z.object({ id: z.string(), description: z.string(), skillKeys: z.array(KeySchema) })),
  /** Opening character turn (may be null when the learner should start). */
  openingTurn: CharacterTurnSchema.nullable(),
});
export type ConversationSessionCreateResponse = z.infer<typeof ConversationSessionCreateResponseSchema>;

/**
 * Short inline audio clip sent with a turn (no prior upload). `mime` is the container type
 * (e.g. `audio/webm;codecs=opus`, `audio/mp4`); `durationMs` is the client-measured length.
 */
export const InlineAudioClipSchema = z.object({
  base64: z.string().min(1).max(8_000_000),
  mime: z.string().min(1).max(120),
  durationMs: MillisSchema,
});
export type InlineAudioClip = z.infer<typeof InlineAudioClipSchema>;

/**
 * Audio accepted inline on a conversation turn: the generic `AudioInput` or a bare clip. The API serves learner audio
 * only inline or as the learner's own stored recording (`asset`): a caller-supplied `url` is refused with 422
 * `validation_failed` before anything is fetched (the Worker would otherwise fetch any host, internal ones included,
 * and forward the bytes to the paid recognizer). The shape stays in the union so the refusal names the field.
 */
export const ConversationTurnAudioSchema = z.union([AudioInputSchema, InlineAudioClipSchema]);
export type ConversationTurnAudio = z.infer<typeof ConversationTurnAudioSchema>;

/**
 * Replay semantics (`ROUTES.conversationTurn`): `clientTurnId` is the idempotency key. A completed turn replays
 * the original character turn (`replayed: true`); a turn still in flight answers `turn_in_progress` (409) with
 * `Retry-After` seconds and `details.retryAfterSeconds` — the client retries the SAME id, never a new one.
 *
 * Text first (`stream: true`): the reply to a fresh turn comes as server-sent events instead of one JSON body, so the
 * client can show each part when it exists (`ConversationTurnStreamEventSchema`). Whatever is settled without the
 * character is still one JSON body in the usual envelope (a refused request, a replay, a turn in flight, a take
 * without speech), so a client that sends the flag reads the answer by its content type. A server that does not
 * know the flag ignores it and answers the JSON body.
 */
export const ConversationTurnRequestSchema = z.object({
  /** Client-generated; a replay returns the original character turn (never a duplicate LLM response). */
  clientTurnId: UuidSchema,
  input: LearnerTurnInputSchema,
  /**
   * Optional inline audio for an `input.kind === 'audio'` turn whose clip was not uploaded first
   * (`input.assetId` may then be a client placeholder). The server stores it under the session's
   * retention preference and transcribes it; omitted when the clip is referenced by `assetId` only.
   */
  audio: ConversationTurnAudioSchema.optional(),
  /** Recorder metering for an audio turn (optional; see `RecordingSignalsSchema`). */
  recording: RecordingSignalsSchema.optional(),
  /** Short client state so the server can recover after a disconnect. */
  clientState: z.object({ state: ConversationStateSchema, lastSeq: NonNegativeIntSchema, lastCharacterTurnId: UuidSchema.nullable() }),
  /** True when the learner interrupted the character mid-utterance (barge-in). */
  bargeIn: z.boolean().default(false),
  /** The learner's own phrases, for this reply or hint (see `LearnerPhraseIdsSchema`). */
  learnerPhrases: LearnerPhraseIdsSchema.optional(),
  /**
   * Ask for the reply as server-sent events (`text/event-stream`): the character's line as soon as it is written and
   * checked, then the whole turn, then its voice. Left out or false: one JSON body once everything is ready.
   */
  stream: z.boolean().optional(),
  /**
   * False when the client will not play this reply (it only reads the translation it asked for): no voice is made
   * for it. Left out or true: the session's own mode decides, as before.
   */
  voice: z.boolean().optional(),
});
export type ConversationTurnRequest = z.infer<typeof ConversationTurnRequestSchema>;

export const ConversationTurnResponseSchema = z.object({
  session: ConversationSessionStateSchema,
  learnerTranscript: z.object({ text: z.string(), confidence: z.number().min(0).max(1).nullable() }).nullable(),
  characterTurn: CharacterTurnSchema.nullable(),
  replayed: z.boolean(),
  /** Evaluation runs async; the client polls/receives it on `end` or via events. */
  evaluationPending: z.boolean(),
  objectivesCompleted: z.array(z.string()),
  /**
   * Set on audio turns. `speechDetected: false` is the honest "I didn't hear you" outcome: no learner turn is recorded,
   * the character does not answer (`characterTurn: null`, `learnerTranscript: null`) and nothing is credited.
   */
  speech: SpeechDetectionSchema.optional(),
});
export type ConversationTurnResponse = z.infer<typeof ConversationTurnResponseSchema>;

/**
 * One event of a turn answered as server-sent events (`stream: true`); on the wire, `event:` carries the name and
 * `data:` the JSON. Order: `heard` first, when the take was transcribed here; `line` when the character's line is
 * written and has passed the language guard (again, with another text, when the reply had to be written again);
 * `turn` once, with the whole turn as it was recorded; `audio` with its voice; `done`. `error` can come in place of
 * any of them and ends the stream. What `turn` carries is final: `line` only lets the text show earlier.
 */
export const ConversationTurnStreamEventSchema = z.discriminatedUnion('event', [
  /** What the server understood of the learner's take, before the character answers. */
  z.object({ event: z.literal('heard'), data: z.object({ learnerTranscript: ConversationTurnResponseSchema.shape.learnerTranscript }) }),
  z.object({ event: z.literal('line'), data: z.object({ text: z.string().min(1).max(1200) }) }),
  /**
   * The same body as the JSON answer. `characterTurn.audio` is null here: the voice follows in `audio`, unless the
   * stream goes straight to `done` (a session without voice, `voice: false`, a turn the character did not answer).
   */
  z.object({ event: z.literal('turn'), data: ConversationTurnResponseSchema }),
  /** The voice of the turn just sent. `audio: null`: it could not be made; the text stands and the call goes on. */
  z.object({ event: z.literal('audio'), data: z.object({ turnId: UuidSchema, audio: CharacterTurnSchema.shape.audio }) }),
  /** The turn failed: the error of the usual envelope, with the HTTP status it would have had. */
  z.object({ event: z.literal('error'), data: ApiErrorSchema.extend({ status: z.number().int().min(400).max(599) }) }),
  z.object({ event: z.literal('done'), data: z.object({}) }),
]);
export type ConversationTurnStreamEvent = z.infer<typeof ConversationTurnStreamEventSchema>;
export const CONVERSATION_TURN_STREAM_CONTENT_TYPE = 'text/event-stream';

export const ConversationEndRequestSchema = z.object({
  reason: z.enum(['completed', 'learner_ended', 'timeout', 'error', 'abandoned']),
  clientState: z.object({ lastSeq: NonNegativeIntSchema, turnCount: NonNegativeIntSchema }),
  /** Client event id for the XP award. */
  clientEventId: UuidSchema,
});
export type ConversationEndRequest = z.infer<typeof ConversationEndRequestSchema>;
export const ConversationEndResponseSchema = z.object({
  session: ConversationSessionStateSchema,
  evaluation: EvaluatorOutputSchema,
  xpAwarded: NonNegativeIntSchema,
  scheduledReviews: z.array(z.object({ cardId: UuidSchema, targetKind: z.enum(['expression', 'skill']), targetId: z.string(), due: TimestamptzSchema })),
  /** Safe concise summary persisted (raw transcript only with opt-in retention). */
  summary: z.string(),
  transcriptRetained: z.boolean(),
});
export type ConversationEndResponse = z.infer<typeof ConversationEndResponseSchema>;

// --- transcribe -------------------------------------------------------------

export const TranscribeQuerySchema = z.object({ game: z.literal('moscow').optional() });

export const TranscribeRequestSchema = z.object({
  enrollmentId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  audio: AudioInputSchema,
  /** Reference text when the recording is a repeat/anticipation step (improves alignment, never fabricates scores). */
  expectedText: z.string().max(1000).optional(),
  clientRequestId: UuidSchema,
  /** Recorder metering for the take (optional; see `RecordingSignalsSchema`). */
  recording: RecordingSignalsSchema.optional(),
});
export type TranscribeRequest = z.infer<typeof TranscribeRequestSchema>;
export const TranscribeResponseSchema = z.object({
  /** `text` is '' (no segments) when no speech was detected; `speech.reason` says why. */
  transcript: TranscriptResultSchema,
  capability: CapabilitySchema,
  /** Stored only under the learner's retention preference (never for a take without speech). */
  recordingAssetId: UuidSchema.nullable(),
  /** Non-speech gate verdict (optional for older servers). */
  speech: SpeechDetectionSchema.optional(),
});
export type TranscribeResponse = z.infer<typeof TranscribeResponseSchema>;

// --- pronunciation ----------------------------------------------------------

export const PronunciationAssessRequestSchema = z
  .object({
    enrollmentId: UuidSchema,
    targetVarietyId: VarietyIdSchema,
    expressionId: UuidSchema.optional(),
    /** Required when no `expressionId`; must be approved content, not free text from the client. */
    referenceText: z.string().min(1).max(500).optional(),
    audio: AudioInputSchema,
    requestedFeatures: z.array(PronunciationFeatureSchema).default(['word']),
    clientRequestId: UuidSchema,
    scenarioId: z.string().optional(),
    /** Recorder metering for the take (optional; see `RecordingSignalsSchema`). */
    recording: RecordingSignalsSchema.optional(),
  })
  .refine((v) => v.expressionId !== undefined || v.referenceText !== undefined, { message: 'expressionId or referenceText is required', path: ['expressionId'] });
export type PronunciationAssessRequest = z.infer<typeof PronunciationAssessRequestSchema>;

/**
 * §6.5 exact result shape; see `PronunciationAssessmentSchema` for the numericScore refinement. A take without speech
 * answers `intelligibility: 'no_speech_detected'` with `semanticIntentMatched: false`, `meaningConfidence: 0`,
 * `transcript: null`, `shouldAdvanceConversation: false` and an `unavailable` pronunciation block (no score).
 */
export const PronunciationAssessResponseSchema = SpeechEvaluationResultSchema;

/**
 * `POST /v1/speech/pronunciation-feedback` — AI pronunciation feedback: a listening model's estimate of how a take of an
 * approved phrase sounds (a score, word by word statuses, tips in the learner's instruction language). It is NOT an
 * acoustic measurement: it never fills `PronunciationAssessment.numericScore` and is never recorded as mastery
 * evidence. The take is sent inline as WAV or MP3, the formats listening models accept (clients convert their
 * recording). A take whose recorder metering says it is silent is answered `no_speech` without calling the model.
 */
export const PronunciationFeedbackRequestSchema = z.object({
  enrollmentId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  /** The phrase said: published course content only. */
  expressionId: UuidSchema,
  audio: z.object({
    source: z.literal('inline'),
    base64: z.string().min(1),
    encoding: z.enum(['wav', 'mp3']),
    sampleRateHz: z.number().int().positive().nullable(),
  }),
  recording: RecordingSignalsSchema.optional(),
  clientRequestId: UuidSchema,
});
export type PronunciationFeedbackRequest = z.infer<typeof PronunciationFeedbackRequestSchema>;

export const PronunciationFeedbackWordSchema = z.object({
  word: z.string(),
  status: z.enum(['good', 'unclear', 'mispronounced', 'missing']),
  tip: z.string().nullable(),
});

export const PronunciationFeedbackResponseSchema = z.object({
  feedbackId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  method: z.literal('ai_listening'),
  /** The model's estimate, 0-100; null when nothing was listened to (`no_speech`). */
  score: z.number().int().min(0).max(100).nullable(),
  band: z.enum(['native_like', 'clear_accent', 'hard_to_understand', 'off_target', 'no_speech']),
  matchesTarget: z.boolean(),
  /** What the model heard, in the target script, and the same in IPA next to the expected IPA. */
  heard: z.string(),
  heardIpa: z.string(),
  targetIpa: z.string(),
  words: z.array(PronunciationFeedbackWordSchema),
  /** In the learner's instruction language. */
  summary: z.string(),
  tip: z.string(),
  model: z.string().nullable(),
  version: z.string(),
});
export type PronunciationFeedbackResponse = z.infer<typeof PronunciationFeedbackResponseSchema>;

/** A mission's report listens to at most this many takes (a mission has six to eight lines to say). */
export const PRONUNCIATION_REPORT_MAX_TAKES = 12;

/**
 * `POST /v1/speech/pronunciation-report` — the AI pronunciation report of a whole mission: every take the learner said
 * in it, listened to in ONE model call at the end of the mission (instead of one call per take), then summed up: what
 * went well, what to rework, a tip per phrase. Same honesty as `pronunciation-feedback`: a listening model's estimate,
 * never `PronunciationAssessment.numericScore`, never mastery evidence. Takes metered as silent are answered
 * `no_speech` and not sent to the model; when every take is silent, the model is not called at all.
 */
export const PronunciationReportRequestSchema = z.object({
  enrollmentId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  /** The mission the takes were said in (its server id), for the record. */
  missionId: UuidSchema.optional(),
  takes: z
    .array(
      z.object({
        /** The phrase said: published course content only. */
        expressionId: UuidSchema,
        audio: z.object({
          source: z.literal('inline'),
          base64: z.string().min(1),
          encoding: z.enum(['wav', 'mp3']),
          sampleRateHz: z.number().int().positive().nullable(),
        }),
        recording: RecordingSignalsSchema.optional(),
      }),
    )
    .min(1)
    .max(PRONUNCIATION_REPORT_MAX_TAKES),
  clientRequestId: UuidSchema,
});
export type PronunciationReportRequest = z.infer<typeof PronunciationReportRequestSchema>;

export const PronunciationReportLineSchema = z.object({
  expressionId: UuidSchema,
  /** The model's estimate, 0-100; null for a take without speech. */
  score: z.number().int().min(0).max(100).nullable(),
  band: z.enum(['native_like', 'clear_accent', 'hard_to_understand', 'off_target', 'no_speech']),
  matchesTarget: z.boolean(),
  heard: z.string(),
  heardIpa: z.string(),
  targetIpa: z.string(),
  words: z.array(PronunciationFeedbackWordSchema),
  /** The most useful thing to practise on this phrase, in the learner's instruction language ('' when nothing). */
  tip: z.string(),
});
export type PronunciationReportLine = z.infer<typeof PronunciationReportLineSchema>;

export const PronunciationReportResponseSchema = z.object({
  reportId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  method: z.literal('ai_listening'),
  /** One per take sent, in the order sent. */
  lines: z.array(PronunciationReportLineSchema),
  /** The mean estimate of the takes with speech; null when none had speech. */
  score: z.number().int().min(0).max(100).nullable(),
  band: z.enum(['native_like', 'clear_accent', 'hard_to_understand', 'off_target', 'no_speech']),
  /** In the learner's instruction language. */
  summary: z.string(),
  /** At most three things the learner did well. */
  strengths: z.array(z.string()).max(3),
  /** At most three things to rework, the most useful first, each with the phrases where it was heard. */
  focus: z.array(z.object({ title: z.string(), tip: z.string(), expressionIds: z.array(UuidSchema) })).max(3),
  model: z.string().nullable(),
  version: z.string(),
});
export type PronunciationReportResponse = z.infer<typeof PronunciationReportResponseSchema>;
export type PronunciationAssessResponse = z.infer<typeof PronunciationAssessResponseSchema>;

// --- synthesize -------------------------------------------------------------

export const SynthesizeRequestSchema = z.object({
  enrollmentId: UuidSchema,
  targetVarietyId: VarietyIdSchema,
  /** Approved content reference preferred; free text only for character turns generated server-side. */
  expressionId: UuidSchema.optional(),
  text: z.string().min(1).max(1200).optional(),
  voiceId: z.string().optional(),
  regionalOption: z.string().optional(),
  speed: z.enum(['slow', 'normal']).default('normal'),
  outputEncoding: AudioEncodingSchema.default('aac'),
}).refine((v) => v.expressionId !== undefined || v.text !== undefined, { message: 'expressionId or text is required', path: ['text'] });
export type SynthesizeRequest = z.infer<typeof SynthesizeRequestSchema>;
export const SynthesizeResponseSchema = z.object({ audio: AudioOutputSchema, capability: CapabilitySchema });
export type SynthesizeResponse = z.infer<typeof SynthesizeResponseSchema>;

/**
 * The narrator: an exercise's instruction or context read aloud in the learner's instruction language (the
 * enrollment's source language), e.g. "At the café. Karim greets you. What do you answer?". Target-language lines are
 * never narrated here: they go through `speechSynthesize` with an approved expression id, in the variety's voice.
 */
export const NarrateRequestSchema = z.object({
  enrollmentId: UuidSchema,
  text: z.string().trim().min(1).max(400),
  speed: z.enum(['slow', 'normal']).default('normal'),
});
export type NarrateRequest = z.infer<typeof NarrateRequestSchema>;
export const NarrateResponseSchema = z.object({ audio: AudioOutputSchema, capability: CapabilitySchema, language: SourceLanguageCodeSchema });
export type NarrateResponse = z.infer<typeof NarrateResponseSchema>;

// --- capabilities -----------------------------------------------------------

export const ModelCapabilitiesQuerySchema = z.object({
  trackId: CourseTrackIdSchema,
  regionalOption: z.string().optional(),
  /** Resolve capabilities for a specific enrollment (its variety, source language and regional preference). */
  enrollmentId: UuidSchema.optional(),
  /** Source (instruction) language to report coaching/explanation capability for; never silently substituted. */
  source: SourceLanguageCodeSchema.optional(),
});
export type ModelCapabilitiesQuery = z.infer<typeof ModelCapabilitiesQuerySchema>;
export const TaskCapabilitySchema = z.object({
  task: AiTaskNameSchema,
  capability: CapabilitySchema,
  /** Profile version (never model ids leaked beyond what admin exposes as public). */
  profileVersion: NonNegativeIntSchema.nullable(),
});
export type TaskCapability = z.infer<typeof TaskCapabilitySchema>;
export const ModelCapabilitiesResponseSchema = z.object({
  trackId: CourseTrackIdSchema,
  targetVarietyId: VarietyIdSchema,
  tasks: z.array(TaskCapabilitySchema),
  /** Learner-facing summary used by UI to explain honest limits (e.g. no phoneme scoring for `ary`). */
  pronunciationScoring: z.enum(['full', 'partial', 'limited', 'none']),
  realtimeLatencyEstimateMs: MillisSchema.nullable(),
  checkedAt: TimestamptzSchema,
});
export type ModelCapabilitiesResponse = z.infer<typeof ModelCapabilitiesResponseSchema>;
