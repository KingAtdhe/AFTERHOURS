#!/usr/bin/env python3
"""Three short piano phrases for the piano at home, synthesised: struck strings with
slightly sharp overtones, two or three strings a note, a felt knock and a small room.
python tools/make_piano.py"""
import subprocess, numpy as np
SR = 44100; rng = np.random.default_rng(5)

def note(midi, length, force):
    f = 440 * 2 ** ((midi - 69) / 12); n = int(SR * (length + 1.6)); t = np.arange(n) / SR; y = np.zeros((n, 2)); stiff = 1.2e-4 * 2 ** ((midi - 60) / 9)
    for k in range(1, 26):
        fk = f * k * np.sqrt(1 + stiff * k * k)
        if fk > 11000: break
        loud = np.sin(np.pi * k / 7.3 + .25) ** 2 * k ** -1.15 * np.exp(-k * (.34 - .22 * force)) + .002; fall = (.62 + .06 * k) * 2 ** ((midi - 60) / 26)
        for d, side in ((-.35, .35), (.05, .5), (.4, .65)):
            w = np.sin(2 * np.pi * fk * 2 ** (d / 1200 * 2) * t + rng.uniform(0, 6.28)) * loud * (.72 * np.exp(-fall * t * 2.3) + .28 * np.exp(-fall * t * .55)); y += w[:, None] * [1 - side, side]
    knock = rng.normal(size=n) * np.exp(-t * 90); knock = np.convolve(knock, np.ones(40) / 40, "same"); y += knock[:, None] * .10 * force
    y *= np.minimum(t / .0025, 1)[:, None] * np.where(t < length, 1, np.exp(-(t - length) * 7))[:, None]
    return y * (.35 + .65 * force) * (1 + .25 * np.cos((midi - 60) / 20))

def phrase(events, beat, path):
    out = np.zeros((int(SR * (max(a + b for a, b, *_ in events) * beat + 2.6)), 2))
    for at, long, midi, force in events:
        y = note(midi, long * beat, force + rng.uniform(-.04, .04)); a = int(SR * max(at * beat + rng.uniform(-.006, .01), 0)); out[a:a + len(y)] += y[:len(out) - a]
    wet = np.zeros_like(out)
    for delay, gain in ((.0131, .22), (.0217, .19), (.0353, .16), (.0531, .12), (.0797, .09), (.113, .06), (.167, .035)):
        d = int(SR * delay); wet[d:] += out[:-d, ::-1] * gain
    out += wet; out *= np.minimum(np.arange(len(out))[::-1] / (SR * .8), 1)[:, None]; out *= .5 / np.abs(out).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", path], input=out.astype(np.float32).tobytes(), check=True); print(path, round(len(out) / SR, 1), "s")

def chords(plan, tune):
    ev = []
    for at, low, notes in plan:
        ev.append((at, 3.6, low, .42)); ev += [(at + .5 * (i + 1), 2.6 - .4 * i, m, .30) for i, m in enumerate(notes)]
    return ev + [(a, b, m, .62) for a, b, m in tune]

# In the key of the home music (F major), 80 beats a minute like it.
phrase(chords([(0, 41, (53, 57, 60, 64)), (4, 38, (53, 57, 60, 65))], [(0, 1.5, 72), (1.5, .5, 74), (2, 1, 76), (3, 1, 72), (4, 1.5, 69), (5.5, .5, 72), (6, 2, 74)]), .75, "client/assets/audio/piano_1.ogg")
phrase(chords([(0, 46, (53, 58, 62, 65)), (4, 41, (53, 57, 60, 65))], [(0, .5, 77), (.5, .5, 76), (1, 1, 74), (2, .5, 72), (2.5, 1.5, 74), (4, .5, 72), (4.5, .5, 69), (5, 1, 67), (6, 2, 69)]), .75, "client/assets/audio/piano_2.ogg")
phrase(chords([(0, 43, (55, 58, 62, 65)), (4, 48, (52, 58, 60, 64)), (8, 41, (53, 57, 60, 64))], [(0, 1, 70), (1, 1, 74), (2, 1.5, 77), (3.5, .5, 76), (4, 1, 74), (5, 1, 72), (6, 2, 70), (8, 3, 69)]), .75, "client/assets/audio/piano_3.ogg")
