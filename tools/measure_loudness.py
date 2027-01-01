#!/usr/bin/env python3
"""Print the volume correction that gives every sound the same loudness.

Usage: measure_loudness.py   (from any folder; needs ffmpeg)
Music aims for -24 LUFS and effects for -22 LUFS. Copy the last column to the sound's
volume_db in its cue set, playlist, audio config or catalog entry. The levels of the
whole game are set in the Audio panel instead (default_bus_layout.tres).
"""
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGETS = {"music": -24.0, "sfx": -22.0}
PEAK_LIMIT = -3.0


def measure(path):
    # dualmono: the game plays mono sounds from both speakers, which is 3 dB louder.
    # Repeating short effects gives the meter the three seconds it needs.
    length = ["-stream_loop", "-1", "-t", "6"] if path.parent.name == "sfx" else []
    log = subprocess.run(["ffmpeg", "-nostats", *length, "-i", str(path), "-af",
                          "silenceremove=start_periods=1:start_threshold=-60dB,ebur128=peak=sample:dualmono=true",
                          "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    loudness = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])
    peak = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", log)[-1])
    trim = min(TARGETS[path.parent.name] - loudness, PEAK_LIMIT - peak)
    return path.relative_to(ROOT), loudness, peak, round(trim * 2) / 2


if __name__ == "__main__":
    files = sorted(p for pattern in ("modes/**/audio/*/*", "modes/**/soundbank/*") for p in ROOT.glob(pattern) if p.suffix in (".wav", ".ogg"))
    with ThreadPoolExecutor(8) as pool:
        for path, loudness, peak, trim in pool.map(measure, files):
            print(f"{str(path):62} {loudness:6.1f} LUFS  peak {peak:6.1f}  volume_db {trim:+.1f}")
