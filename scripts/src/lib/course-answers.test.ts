import { describe, expect, it } from 'vitest';
import { alternatives, compileCourseAnswers } from './course-answers';

describe('course answer export', () => {
  it('preserves time, quantities and full sentence boundaries', () => {
    expect(alternatives('en', 'See you at six thirty.')).toContain('see you at 6:30');
    expect(alternatives('en', 'Why don’t we go to the movies?')).toEqual([
      'why do we not go to the movies',
    ]);
    expect(alternatives('en', 'Two tickets, please!')).toEqual(['2 tickets please']);
    expect(alternatives('en', 'Between two and four.')).toEqual([]);
    expect(alternatives('ro', 'Mă numesc …')).toEqual([]);
    expect(alternatives('ru', 'Я хотел бы капучино, пожалуйста.')).not.toContain('можно чай');
  });

  it('drops ambiguous exchanges, missing glosses and placeholders without inferring a reply', () => {
    const line = (speaker: string, text: string, meaning: string) => ({
      speaker,
      text,
      meanings: { fr: { meaning, note: null } },
      forms: [],
    });
    const repeated = line('character', 'Hello!', 'Bonjour !');
    const { help } = compileCourseAnswers([
      {
        key: 'chapter',
        targetVarietyId: 'en',
        missions: [
          {
            key: 'example',
            expressions: [
              repeated,
              line('learner', 'Hello', 'Bonjour'),
              repeated,
              line('learner', 'Good morning', 'Bonjour'),
              line('character', 'Two …', 'Deux …'),
              line('character', 'Unknown', ''),
              line('character', 'What is your name?', 'Comment vous appelez-vous ?'),
              line('learner', 'My name is …', 'Je m’appelle …'),
            ],
          },
        ],
      },
    ]);
    expect(Object.values(help)).toEqual([['Comment vous appelez-vous ?', '']]);
  });
});
