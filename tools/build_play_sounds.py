#!/usr/bin/env python3
"""Cut and level the sounds of the games (client/play) with the tools of build_audio.py.

python tools/build_play_sounds.py <folder with s_*.mp3> [output folder]
"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from build_audio import SR, band, finish, load, trim

# name: (longest in seconds, fade out, loudest 50 ms in dBFS)
CUT = {"punch_1": (.45, .10, -17), "punch_2": (.45, .10, -17), "punch_heavy": (.8, .2, -14), "block": (.45, .1, -20), "mat_fall": (1.2, .3, -17), "bell": (2.2, .8, -21), "crowd_ooh": (2.2, .5, -23),
       "cast": (2.6, .4, -24), "fish_splash": (1.8, .4, -20), "snow_hit": (.6, .15, -19), "snow_pack": (1.2, .2, -24), "whistle": (.9, .15, -22), "piece": (.5, .1, -21), "chest": (3.0, .6, -21), "clink": (1.5, .5, -23), "creak": (1.6, .4, -26), "crowd_cheer": (3.4, .8, -22)}

def strongest(x, seconds):
    """The part with the loudest moment, from just before it starts."""
    n = SR // 200; e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same")); peak = int(e.argmax()); i = peak
    while i > 0 and e[i] > .06 * e[peak] and peak - i < SR: i -= 1
    return x[max(0, i - SR // 250):max(0, i - SR // 250) + int(seconds * SR)]

def swish(length, low, high, seed):
    """Air pushed aside: noise whose colour rises and falls with the speed of the arm."""
    t = np.arange(int(length * SR)) / SR; u = t / length; noise = np.random.default_rng(seed).normal(size=len(t)); y = np.zeros(len(t)); bell = np.exp(-((u - .42) / .17) ** 2)
    for f in np.geomspace(low, high, 7):
        near = np.exp(-(np.log(f / (low + (high - low) * bell)) / .45) ** 2); y += band(noise, f * .8, f * 1.25) * near * bell
    return y

def main(raw, out):
    raw, out = Path(raw), Path(out)
    for name, (length, fade, loud) in CUT.items():
        x = load(raw / f"s_{name}.mp3").mean(1); x = strongest(x, length) if length <= .8 or name == "mat_fall" else trim(x)[:int(length * SR)]
        finish(x, name, out, fade, loud); print(name, f"{len(x) / SR:.2f} s")
    finish(swish(.26, 350, 1700, 1), "whoosh", out, .03, -29); finish(swish(.42, 220, 1100, 2), "whoosh_heavy", out, .05, -25)
    x = trim(load(raw / "s_reel.mp3").mean(1)); n, k = int(1.6 * SR), int(.08 * SR); a = len(x) // 2 - n // 2; y = x[a:a + n].copy(); w = np.linspace(0, 1, k); y[-k:] = y[-k:] * (1 - w) + x[a - k:a] * w; finish(y, "reel", out, .001, -28)

if __name__ == "__main__": main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else Path(__file__).parent.parent / "client/assets/audio")
