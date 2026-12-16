"""Audit the shipped vocabulary against the Worker's on-demand catalog.

Run from apps/mobile_flutter with soundfile installed. To update the catalog,
run flutter test --dart-define=WRITE_COURSE_AUDIO=true test/word_clips_test.dart
and review the matching regional voices in ../api/moscow-pilot/profiles.json.
Use reviewed Gemini recordings for new static words, then run
python3 tool/speech_starts.py and flutter test test/word_clips_test.dart.
"""

import hashlib
import json
from pathlib import Path

import soundfile as sf


def main():
    service = Path("../api/moscow-pilot")
    words = json.loads((service / "words.json").read_text(encoding="utf8"))
    voices = json.loads((service / "profiles.json").read_text(encoding="utf8"))
    directory = Path("assets/sounds/words")
    expected = set()
    for track, items in words.items():
        if not all(voices[track]) or len(items) != len(set(items)):
            raise ValueError(f"Invalid voice or duplicate entries for {track}")
        # French is offered only from English. Its vocabulary is entirely on demand.
        if track == "french":
            continue
        for text in items:
            digest = hashlib.sha256(text.encode("utf8")).hexdigest()[:16]
            clip = directory / f"{track}-{digest}.mp3"
            with sf.SoundFile(clip) as audio:
                if (audio.format, audio.samplerate, audio.channels) != ("MP3", 24000, 1):
                    raise ValueError(f"Expected mono 24 kHz MP3 at {clip}")
            expected.add(clip)
    extra = set(directory.glob("*.mp3")) - expected
    if extra:
        raise ValueError(f"Unexpected recordings: {sorted(extra)[:5]}")
    print(f"{len(expected)} recorded words and {len(words['french'])} on-demand French words")


if __name__ == "__main__":
    main()
