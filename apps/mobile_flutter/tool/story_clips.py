"""Rebuild the short French scene introductions from the course narrator.

Run from apps/mobile_flutter with Python 3 and ffmpeg. Times are the pauses
after the situation, before the original list of tasks. Keep the original
mission recordings intact for the longer lessons.
"""
import json
from pathlib import Path
import subprocess


SCENES = ("greet_and_introduce", "cafe_order_drink", "market_ask_price", "ask_directions", "take_taxi", "meet_neighbour")
ENDS = {
    "russian": (8.43, 6.982, 7.05, 7.876, 9.653),
    "lingala": (9.604, 7.763, 8.98, 7.137, 9.995),
    "swahili": (9.081, 9.056, 9.52, 7.96, 8.584),
    "arabic-moroccan": (7.909, 8.22, 7.29, 7.498, 8.708),
    "chinese-simplified": (8.237, 6.295, 8.74, 6.391, 9.739),
    "spanish-latin-american": (9.94, 8.613, 8.92, 7.578, 8.448, 9.688),
    "spanish-spain": (8.6, 9.53, 10.12, 8.559, 9.923, 9.102),
}


def main():
    out = Path("assets/sounds/story")
    out.mkdir(exist_ok=True, parents=True)
    for track, times in ENDS.items():
        lessons = json.loads(Path(f"assets/content/chapters/{track}.json").read_text())
        notes = {m["blueprintKey"]: m["sceneNotes"]["fr"]
                 for c in lessons["chapters"] for m in c["missions"]}
        clips = json.loads(Path(f"assets/content/narration/fr/{track}.json").read_text())["clips"]
        # Only the Spanish neighbour scenes contain a second set of instructions.
        scenes = [scene for scene in SCENES if " : " in notes[scene]]
        assert len(times) == len(scenes)
        for scene, end in zip(scenes, times):
            note = notes[scene]
            subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error",
                            "-i", clips[note], "-t", str(end), "-map_metadata", "-1",
                            "-c:a", "copy", str(out / f"{track}-{scene}.mp3")], check=True)


if __name__ == "__main__":
    main()
