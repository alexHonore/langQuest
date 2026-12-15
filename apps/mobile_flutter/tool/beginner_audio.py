"""Rebuild the short practice clips with ffmpeg, from the Flutter project root."""

import subprocess
from pathlib import Path

# Source takes are content-addressed. Timings are in milliseconds and apply
# only to the listed take. Listen again if a new take replaces it.
# output stem -> (source, start, end, fade out)
CUTS = {
    "arabic-moroccan-order": ("ary-puck-b5b3e8c83a828709.mp3", 1150, 1760, 7),
    "arabic-moroccan-word": ("ary-puck-b5b3e8c83a828709.mp3", 1341, 1760, 7),
    "chinese-simplified-order": ("chinese-mandarin-puck-498833fd9886d422.mp3", 837, 1530, 7),
    "chinese-simplified-price": ("chinese-mandarin-puck-a2259c11f5bb27ae.mp3", 1386, 1830, 22),
    "chinese-simplified-thanks": ("chinese-mandarin-puck-4f39a3ff1bbacf48.mp3", 1017, 1540, 12),
    "chinese-simplified-word": ("chinese-mandarin-puck-498833fd9886d422.mp3", 967, 1530, 7),
    "lingala-please": ("lingala-puck-f236e19db3f53069.mp3", 823, 1380, 7),
    "lingala-order": ("lingala-puck-f236e19db3f53069.mp3", 461, 1380, 7),
    "lingala-price": ("lingala-puck-9ceae8e7655a3abd.mp3", 790, 1250, 32),
    "lingala-thanks": ("lingala-puck-274b78f17e7f368b.mp3", 271, 811, 28),
    # The next /s/ starts at about 833 ms in this take.
    "lingala-word": ("lingala-puck-f236e19db3f53069.mp3", 461, 831, 14),
    "russian-please": ("russian-puck-3ca2206cc27ad0cd.mp3", 1551, 2220, 7),
    "russian-order": ("russian-puck-3ca2206cc27ad0cd.mp3", 1081, 2220, 7),
    # Keep the final vowel of « Сколько » up to the /s/ of « стоят ».
    "russian-price": ("russian-puck-899c55968b24210a.mp3", 230, 632, 14),
    "russian-tea-order": ("russian-puck-889f36014273316b.mp3", 1243, 2090, 7),
    "russian-tea-word": ("russian-puck-889f36014273316b.mp3", 1243, 1508, 7),
    "russian-thanks": ("russian-puck-7ef7b70ce6733c84.mp3", 240, 1030, 12),
    "russian-word": ("russian-puck-3ca2206cc27ad0cd.mp3", 1081, 1573, 8),
    "spanish-latin-american-hello": ("spanish-latin-american-puck-66b162e99c5f0744.mp3", 371, 764, 20),
    "spanish-latin-american-please": ("spanish-latin-american-puck-f7aa8c2396b0cf79.mp3", 1350, 1960, 7),
    "spanish-latin-american-order": ("spanish-latin-american-puck-f7aa8c2396b0cf79.mp3", 813, 1960, 7),
    "spanish-latin-american-price": ("spanish-latin-american-puck-e270022bf2129605.mp3", 290, 898, 30),
    "spanish-latin-american-word": ("spanish-latin-american-puck-f7aa8c2396b0cf79.mp3", 813, 1320, 7),
    "spanish-spain-hello": ("es-es-puck-a31eea93dbb607a8.mp3", 387, 757, 21),
    "spanish-spain-price": ("es-es-puck-884567e2f542f9ba.mp3", 292, 934, 23),
    "spanish-spain-word": ("es-es-puck-1807e1346817e902.mp3", 360, 771, 16),
    "swahili-hello": ("swahili-puck-ead1223f0d450a56.mp3", 253, 800, 12),
    "swahili-please": ("swahili-puck-faa02efa03968e4c.mp3", 912, 1530, 7),
    "swahili-order": ("swahili-puck-faa02efa03968e4c.mp3", 681, 1530, 7),
    "swahili-price": ("swahili-puck-12b0d21395b17996.mp3", 968, 1420, 8),
    "swahili-thanks": ("swahili-puck-5259f6cf4abad5a2.mp3", 425, 1265, 12),
    "swahili-word": ("swahili-puck-faa02efa03968e4c.mp3", 681, 928, 9),
}


def main():
    target = Path("assets/sounds/beginner")
    target.mkdir(exist_ok=True, parents=True)
    for name, (source, start, end, fade) in CUTS.items():
        filters = (
            f"atrim=start={start/1000}:end={end/1000},asetpts=PTS-STARTPTS,"
            f"afade=t=in:d=0.004,afade=t=out:st={(end-start-fade)/1000}:d={fade/1000},"
            "adelay=90:all=1,apad=pad_dur=0.25"
        )
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error", "-i", Path("assets/audio/lines") / source,
            "-af", filters, "-ac", "1", "-ar", "24000", "-b:a", "96k", target / f"{name}.mp3"
        ], check=True)


if __name__ == "__main__":
    main()
