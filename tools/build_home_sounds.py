#!/usr/bin/env python3
"""Sounds of pets and things at home: python tools/build_home_sounds.py <raw folder with s_*.mp3>
Cut, faded and levelled with the functions of build_audio.py; see there."""
import sys
from pathlib import Path
import numpy as np
from build_audio import SR, finish, level, load, trim

OUT = Path(__file__).resolve().parent.parent / "client/assets/audio"
# name: (from, to) in seconds of the take, fade out, loudest 50 ms in dBFS
CUTS = {"bark": (0, 1.45, .06, -20), "meow": (0, 1.2, .12, -22), "pant": (.5, 2.1, .15, -27), "dook": (0, 1.45, .1, -23), "crunch": (.35, 2.9, .2, -27), "kibble": (.25, 1.4, .15, -26), "ball": (.2, .6, .08, -24),
        "cork": (0, 1.5, .3, -22), "water_can": (.05, 2, .3, -29), "pick": (.2, 1, .1, -23), "doorbell": (0, 1.75, .3, -24), "punch": (.05, 1.0, .15, -21), "sewing": (.2, 1.9, .15, -27)}

raw = Path(sys.argv[1])
for name, (a, b, fade, loud) in CUTS.items():
    m = load(raw / f"s_{name}.mp3").mean(1)[int(a * SR):int(b * SR)]; finish(trim(m), name, OUT, fade, loud)
# The aquarium goes on: its end is laid over its beginning.
m = load(raw / "s_aquarium.mp3").mean(1); n = int(.6 * SR); r = np.linspace(0, 1, n); y = m[:-n].copy(); y[:n] = y[:n] * np.sqrt(r) + m[-n:] * np.sqrt(1 - r); level(y[:, None], -33, OUT / "amb_aquarium.ogg", 2)
