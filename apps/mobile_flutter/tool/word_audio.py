"""Build missing short word clips locally from the same catalog used in the UI.

Run inside apps/mobile_flutter with ffmpeg, eSpeak NG 1.52, and Python 3.11+
with piper-tts==1.9.1, numpy, jaconv==0.5.0, pypinyin==0.55.0 and unicode-rbnf.
Put the .onnx and .onnx.json files for the desired Piper voices in models/.
See assets/sounds/words/NOTICE.txt for the exact model names and licenses.
The models are local build tools and must not be added to the app.

    LQ_WORD_LIST=/tmp/words.json flutter test test/word_clips_test.dart
    python3 tool/word_audio.py /tmp/words.json russian
    flutter test test/word_clips_test.dart

Omit the track to render all missing files. Listen to new clips before release.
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


def encode(pcm, rate, output):
    pcm = np.frombuffer(pcm, dtype="<i2")
    active = np.flatnonzero(np.abs(pcm.astype("i4")) > 100)
    if len(active) < rate * 0.02:
        raise ValueError("silent")
    pcm = pcm[max(0, active[0] - rate // 11) : active[-1] + rate // 8]
    pcm = np.clip(pcm * (27800.0 / max(abs(pcm.astype("i4")))), -30000, 30000).astype(
        "<i2"
    )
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
            "adelay=55,apad=pad_dur=0.13",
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
                    if track == "ukrainian":
                        text = text.lower().replace("’", chr(39))
                    parts = list(
                        voice.synthesize(
                            text, syn_config=SynthesisConfig(length_scale=1.09)
                        )
                    )
                    encode(
                        b"".join(c.audio_int16_bytes for c in parts),
                        parts[0].sample_rate,
                        dest,
                    )
                else:
                    raw = render(track, text, reading)
                    with wave.open(BytesIO(raw)) as wav:
                        encode(
                            wav.readframes(wav.getnframes()), wav.getframerate(), dest
                        )
                count += 1
            except Exception as ex:
                raise ValueError((t, text)) from ex
        print(t, count, flush=True)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    generate()
