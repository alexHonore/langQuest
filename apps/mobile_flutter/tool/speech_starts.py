"""Index only the quiet lead-in of known speech assets, without transcoding them.

Run from apps/mobile_flutter after replacing MP3s: python3 tool/speech_starts.py
Requires numpy and soundfile. The Flutter audio tests independently check the
offsets against the decoded clips, including very soft opening consonants.
"""

import hashlib
import json
from pathlib import Path

import numpy as np
import soundfile as sf


def offset(path):
    # Retain quiet attacks and allow for differences in decoder priming.
    # Protect both brief peaks (-50.5 dBFS) and sustained soft sounds
    # (-60 dBFS in a 5 ms window). Keep 45 ms before the earlier one.
    with sf.SoundFile(path) as clip:
        samples = clip.read(clip.samplerate, dtype="float32", always_2d=True)
        active = np.flatnonzero((np.abs(samples) > 0.003).any(axis=1))
        if not len(active):
            return 0
        n = round(clip.samplerate * 0.005)
        blocks = samples[:len(samples) // n * n].reshape(-1, n, clip.channels)
        soft = np.flatnonzero(((blocks**2).mean(axis=1) > 0.001**2).any(axis=1))
        first = min(int(active[0]), int(soft[0]) * n) if len(soft) else int(active[0])
        quiet = first * 1000 // clip.samplerate
        return min(450, max(0, quiet - 45))


def main():
    starts = {}
    for directory in ("audio/lines", "audio/narration", "sounds/words", "sounds/accents", "sounds/beginner", "sounds/story"):
        for path in (Path("assets") / directory).rglob("*.mp3"):
            start = offset(path)
            if start < 20:
                continue
            # Match the file across the public bucket, local assets and web.
            key = hashlib.sha256(path.name.encode()).hexdigest()[:16]
            if key in starts:
                raise ValueError(f"Duplicate speech key: {path}")
            starts[key] = start
    Path("assets/audio/starts.json").write_text(json.dumps(starts, sort_keys=True, indent=1) + "\n")
    print(f"Indexed {len(starts)} speech starts")


if __name__ == "__main__":
    main()
