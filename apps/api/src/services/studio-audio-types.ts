import type { Narrator, StudioAudioJob, StudioAudioPart } from '@langquest/contracts';

export type Clip = {
  voice: string;
  text: string;
  part: StudioAudioPart;
  source: Narrator | null;
  variety?: string;
  languages?: Narrator[];
};
export type Link = [number, string, Narrator | null, string];
export interface Plan {
  clips: Clip[];
  links: Link[];
  chapters: Record<string, string>;
  base: Record<string, string>;
  original: Record<string, string>;
}
export type Run = { job: StudioAudioJob; exceptions: number[]; nonce: string };
