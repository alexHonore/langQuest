/**
 * Reading the first field of a JSON object while the model is still writing it.
 *
 * A character's reply is one JSON object whose first field is the spoken line (`"text"`); the transliteration, the
 * translation and the goals follow. The line is complete well before the object is (measured on the live API: after
 * 0.5 s of a 1.15 s reply), and it is all the voice and the language guard need.
 */

const skipSpace = (raw: string, from: number): number => {
  let i = from;
  while (i < raw.length && (raw[i] === ' ' || raw[i] === '\n' || raw[i] === '\r' || raw[i] === '\t')) i += 1;
  return i;
};

/** The JSON string that starts at `raw[from]`, when its closing quote has been written. */
function readString(raw: string, from: number): { value: string; end: number } | null {
  if (raw[from] !== '"') return null;
  for (let i = from + 1; i < raw.length; i += 1) {
    if (raw[i] === '\\') {
      i += 1; // the escaped character is never the closing quote
      continue;
    }
    if (raw[i] !== '"') continue;
    try {
      const value: unknown = JSON.parse(raw.slice(from, i + 1));
      return typeof value === 'string' ? { value, end: i + 1 } : null;
    } catch {
      return null; // a raw control character or a broken escape: not a string the final parse would accept
    }
  }
  return null;
}

/**
 * The value of the first field of the JSON object in `raw`, when that field is `key` and its string is complete.
 * Null while the string is still being written, and null when the object starts with another field (the caller then
 * waits for the whole reply, as it would without this).
 */
export function firstStringField(raw: string, key: string): string | null {
  const open = raw.indexOf('{');
  if (open < 0) return null;
  const name = readString(raw, skipSpace(raw, open + 1));
  if (!name || name.value !== key) return null;
  const colon = skipSpace(raw, name.end);
  if (raw[colon] !== ':') return null;
  return readString(raw, skipSpace(raw, colon + 1))?.value ?? null;
}
