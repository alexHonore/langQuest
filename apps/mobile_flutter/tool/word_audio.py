"""Build missing short word clips locally from the same catalog used in the UI.

Run inside apps/mobile_flutter with ffmpeg, eSpeak NG 1.52, and Python 3.11+
with piper-tts==1.9.1, numpy, jaconv==0.5.0, pypinyin==0.55.0 and unicode-rbnf.
Put the .onnx and .onnx.json files for the desired Piper voices in models/.
See assets/sounds/words/NOTICE.txt for the exact model names and licenses.
The models are local build tools and must not be added to the app.

    LQ_WORD_LIST=/tmp/words.json flutter test test/word_clips_test.dart
    python3 tool/word_audio.py /tmp/words.json german
    flutter test test/word_clips_test.dart

Omit the track to render all missing files. This is a local fallback. Restore
missing Gemini pilot recordings from version control to keep their voices.
Listen to new clips and refresh tool/speech_starts.py before release.
The fallback pronunciations need review from speakers of each variety.
"""

from pathlib import Path
import json, sys, subprocess, re, unicodedata
from io import BytesIO
import wave
import numpy as np

from piper_tts import PiperVoice, SynthesisConfig

models = {
    "russian": "ru_RU",
    "english": "en_US",
    "spanish-latin-american": "es_MX",
    "spanish-spain": "es_ES",
    "german": "de_DE",
    "french": "fr_FR",
    "italian": "it_IT",
    "danish": "da_DK",
    "greek": "el_GR",
    "portuguese-brazilian": "pt_BR",
    "portuguese-european": "pt_PT",
    "swedish": "sv_SE",
    "romanian": "ro_RO",
    "vietnamese": "vi_VN",
    "ukrainian": "uk_UA",
    "chinese-simplified": "zh_CN",
}


def phonemize(text):
    from pypinyin import lazy_pinyin, Style
    from piper_tts.phonemize_chinese import (
        _normalize_g2pw_syllable,
        _split_initial_final_tone,
    )

    sounds = []
    for syll in lazy_pinyin(text, style=Style.TONE3, neutral_tone_with_five=True):
        if not syll[-1].isdigit():
            continue
        a, b, c = _split_initial_final_tone(_normalize_g2pw_syllable(syll))
        sounds.extend([a or "Ø", b, c])
    return [sounds]


def spoken_word(voice, track, text):
    # Isolated words lack sentence-final cues. Some models stop in the
    # final consonant without punctuation. Give them a pause to render and
    # check the actual waveform *before* adding any digital silence.
    if track == "ukrainian":
        text = text.lower().replace("’", "'")
    # Add pauses as phonemes. Passing punctuation through the text
    # frontend can make the voice read a literal "dot" after a number.
    sentences = [phones for phones in voice.phonemize(text) if phones]
    if not sentences:
        raise ValueError("No phonemes")
    last = sentences[-1]
    if last[-1] not in (".", "!", "?", "。", "！", "？"):
        last.extend(", " if track == "vietnamese" else ".")
    rate = voice.config.sample_rate
    config = SynthesisConfig(length_scale=1.09)
    best = None
    for attempt in range(4):
        # If the final sound is still strong, try a longer pause.
        if attempt == 2:
            last.append(".")
        audio = np.concatenate([
            voice.phoneme_ids_to_audio(voice.phonemes_to_ids(phones), config)
            for phones in sentences
        ])
        peak = np.max(np.abs(audio))
        if not np.isfinite(peak) or peak < 1e-8:
            raise ValueError("Invalid waveform")
        audio = audio / peak
        level = np.sqrt(np.mean(audio[-(rate // 100) :] ** 2))
        if best is None or level < best[0]:
            best = (level, audio)
        if level < 0.005:
            break
    if best[0] > 0.025:
        raise ValueError("Voice still active at the end. Review this take.")
    return (best[1] * 32767).astype("<i2").tobytes(), rate


def settle_espeak(pcm, rate):
    """Release an abrupt synthetic ending before the engine's own silence."""
    samples = np.frombuffer(pcm, dtype="<i2").astype(float)
    peak = np.max(np.abs(samples), initial=0)
    if not peak:
        return pcm
    stop = np.flatnonzero(np.abs(samples) > peak * 0.0036)[-1] + 1
    window = round(rate * 0.016)
    # Ignore endings that have already settled. Leave very short inputs
    # to the silence/length checks in the encoder.
    if stop < 2 * window or np.mean(samples[stop - window : stop] ** 2) < (peak * 0.02) ** 2:
        return pcm

    # A vowel can end within a single pitch cycle. Match the waveform
    # just before the cut, then let it die away over 20 ms. Never repeat
    # unvoiced sounds (such as a final s or t).
    seam = stop - round(rate * 0.003)
    frame = samples[stop - window : seam]
    periods = np.arange(round(rate * 0.003), round(rate * 0.014))
    earlier = np.lib.stride_tricks.sliding_window_view(samples, len(frame))[
        stop - window - periods
    ]
    energy = (earlier**2).sum(axis=1) * (frame @ frame)
    score = (earlier @ frame) / np.sqrt(np.maximum(energy, 1))
    best = np.argmax(score)
    if score[best] >= 0.85:
        period = periods[best]
        release = np.resize(samples[seam - period : seam], round(rate * 0.020))
        release *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, len(release)))
        # Blend the last three milliseconds so a small pitch drift cannot
        # introduce a discontinuity at the join.
        blend = np.linspace(0, 1, stop - seam)
        release[:len(blend)] = samples[seam:stop] * (1 - blend) + release[:len(blend)] * blend
        return np.concatenate([samples[:seam], release]).astype("<i2").tobytes()

    # For a noise-like consonant only smooth the edge of the signal.
    n = round(rate * 0.008)
    samples[stop - n : stop] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
    return samples[:stop].astype("<i2").tobytes()


def encode(pcm, rate, output):
    pcm = np.frombuffer(pcm, dtype="<i2")
    active = np.flatnonzero(np.abs(pcm.astype("i4")) > 100)
    if len(active) < rate * 0.02:
        raise ValueError("silent")
    # Preserve quiet releases, allow the residual waveform to settle,
    # and top up short tails to 260 ms instead of delaying every word.
    end = min(len(pcm), active[-1] + 1 + rate // 8)
    padding = round(rate * 0.260) - (end - active[-1] - 1)
    pcm = pcm[max(0, active[0] - rate // 11) : end]
    pcm = np.clip(pcm * (27800.0 / max(abs(pcm.astype("i4")))), -30000, 30000).astype(
        "<i2"
    )
    fade = rate // 125  # 8 ms, only at the very end of the source
    pcm[-fade:] = pcm[-fade:] * np.linspace(1, 0, fade)
    output.parent.mkdir(exist_ok=True, parents=True)
    res = subprocess.run(
        [
            "ffmpeg",
            "-nostdin",
            "-v",
            "error",
            "-f",
            "s16le",
            "-ar",
            str(rate),
            "-ac",
            "1",
            "-i",
            "pipe:0",
            "-af",
            f"adelay=55,apad=pad_len={padding}",
            "-ar",
            "22050",
            "-b:a",
            "48k",
            "-map_metadata",
            "-1",
            "-f",
            "mp3",
            "-y",
            str(output.with_suffix(".tmp")),
        ],
        input=pcm.tobytes(),
    )
    res.check_returncode()
    if output.with_suffix(".tmp").stat().st_size < 700:
        raise ValueError("empty MP3")
    output.with_suffix(".tmp").replace(output)


LOCALES = {
    "swahili": "sw",
    "chinese-cantonese": "yue",
    "korean": "ko",
    "hindi": "hi",
    "haitian-creole": "ht",
    "japanese": "ja",
    "hebrew": "he",
}
FRENCH = {
    "billet",
    "boule",
    "colis",
    "entraînement",
    "gare",
    "pardon",
    "samedi",
    "s’il vous plaît",
    "taxi",
    "valise",
    "ventilateur",
    "bleu",
    "jaune",
    "orange",
    "vert",
    "violet",
    "zéro",
    "aller simple",
}


def phonemes(reading, rules):
    pattern = re.compile(
        "|".join(re.escape(k) for k in sorted(rules, key=len, reverse=True))
    )
    return "[[" + pattern.sub(lambda m: rules[m[0]], reading.lower()) + "]]"


def render(track, text, reading):
    word = text
    locale = LOCALES.get(track)
    if (reading or text).lower() in FRENCH and track in {
        "lingala",
        "kinyarwanda",
        "arabic-moroccan",
    }:
        locale, word = "fr-fr", reading or text
    elif track == "japanese":
        import jaconv

        word = jaconv.alphabet2kana(
            reading.lower().translate(
                str.maketrans(
                    {"ō": "ou", "ū": "uu", "ā": "aa", "ē": "ee", "ī": "ii", "’": "'"}
                )
            )
        )
        if re.search("[a-z]", word):
            raise ValueError(word)
    elif track.startswith("arabic-"):
        locale = "ar"
        word = phonemes(
            reading,
            {
                "ʿ": "A",
                "ʾ": "?",
                "3": "A",
                "7": "H",
                "9": "q",
                "ou": "u:",
                "ḥ": "H",
                "kh": "X",
                "gh": "gH",
                "sh": "S",
                "ch": "S",
                "j": "dZ" if track == "arabic-msa" else "Z",
                "th": "T",
                "dh": "D",
                "ā": "a:",
                "ū": "u:",
                "ī": "i:",
                "ē": "e:",
                "ō": "o:",
                "y": "j",
                "r": "R",
                "ḍ": "d[",
                "ṣ": "s[",
                "ṭ": "t[",
                "ẓ": "z[",
                "-": "",
            },
        )
    elif track == "hebrew":
        word = phonemes(reading, {"kh": "X", "sh": "S", "r": "R", "y": "j", "’": "?"})
    elif track in ("lingala", "kinyarwanda"):
        # The Swahili voice provides the five vowels, prenasalized stops,
        # palatal nasal and affricates. Adapt local orthography for that voice.
        locale = "sw"
        word = "".join(
            c
            for c in unicodedata.normalize("NFD", text.lower())
            if not unicodedata.combining(c)
        )
        if track == "kinyarwanda":
            word = word.replace("cy", "ch").replace("jy", "j").replace("shy", "sh")
            word = re.sub("c(?!h)", "ch", word)
    return subprocess.check_output(
        ["espeak-ng", "-v", locale, "-s", "133", "--stdout", word]
    )


def generate():
    words = json.loads(Path(sys.argv[1]).read_text())
    filters = sys.argv[2:]
    unknown = set(filters) - {row[0] for row in words.values()}
    if unknown:
        raise ValueError(unknown)
    for t in filters or sorted(set(row[0] for row in words.values())):
        voice = None
        count = 0
        for path, (track, text, reading) in words.items():
            if track != t:
                continue
            dest = Path("assets/sounds/words") / Path(path).name
            if dest.is_file() and dest.stat().st_size > 700:
                continue
            try:
                if t in models:
                    if voice is None:
                        m = next(Path("models").glob(models[t] + "-*.onnx"))
                        voice = PiperVoice.load(m)
                        if t == "chinese-simplified":
                            voice.phonemize = phonemize
                    pcm, rate = spoken_word(voice, track, text)
                    encode(pcm, rate, dest)
                else:
                    raw = render(track, text, reading)
                    with wave.open(BytesIO(raw)) as wav:
                        rate = wav.getframerate()
                        pcm = settle_espeak(wav.readframes(wav.getnframes()), rate)
                        encode(pcm, rate, dest)
                count += 1
            except Exception as ex:
                raise ValueError((t, text)) from ex
        print(t, count, flush=True)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    generate()
