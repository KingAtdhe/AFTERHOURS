#!/usr/bin/env python3
"""Turn raw generated takes into the game's looping music, ambience and effects.

python tools/build_audio.py <raw folder> [output folder]
Raw files are named m_* (music), a_* (ambience) and s_* (effects). Music is cut
to a whole number of bars: every downbeat is scored on how well the bars before
and after the join match, then the last half beat is crossfaded into the audio
that leads up to the start, so the loop has no click and no missing beat. Only what is in the
raw folder is made, so a new set does not need the old takes. Small
interface tones are synthesised here so that they form one family.
"""
import subprocess, sys
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfiltfilt

SR = 44100
MUSIC = {  # name: (tempo, bars to try, loudness)
    "downtown": (108, (32, 28), -18.5), "night": (92, (24,), -19.5), "coast": (100, (28, 24), -18.5),
    "club": (120, (32, 40), -17), "home": (80, (20,), -20), "menu": (112, (28, 24), -18),
    "village": (90, (24,), -19.5), "fair": (116, (32, 28), -18.5), "park": (84, (20,), -19.5), "glasshouse": (88, (24, 20), -20)}
AMBIENCE = {"city": -30, "waves": -26, "cafe": -29, "night": -32, "crowd": -28, "fountain": -26,
    "winter": -31, "fair": -29, "park": -29, "glasshouse": -30, "fire": -28, "skate": -27}
RMS = -20     # loudest 50 ms of every effect, dBFS
LEVEL = {"cloth": -26, "door": -25, "cheer": -21, "espresso": -26, "step_stone": -27, "step_wood": -27, "step_sand": -29, "clap": -22, "camera": -22, "step_snow": -28, "step_grass": -30, "firework": -21, "bell": -21, "bark": -23, "win": -23, "oar": -25}

def load(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(f), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)
def write(x, path, quality):
    x = np.clip(x, -1, 1).astype(np.float32); ch = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(quality), str(path)], input=x.tobytes(), check=True)
def lufs(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(path), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float(out.rsplit("I:", 1)[1].split("LUFS")[0])
def band(x, lo, hi):
    return sosfiltfilt(butter(4, [lo, hi], "bandpass", fs=SR, output="sos"), x, axis=0)
def flux(m, hop=220, n=1024):
    k = (len(m) - n) // hop; w = np.hanning(n); s = np.log1p(30 * np.abs(np.fft.rfft(np.lib.stride_tricks.sliding_window_view(m, n)[::hop][:k] * w, axis=1)))
    return np.maximum(np.diff(s, axis=0), 0).sum(1)
def feature(m):  # 0.1 s log spectra in semitone bands, for comparing passages
    n, hop = 8192, SR // 10; f = np.fft.rfftfreq(n, 1 / SR); note = np.round(12 * np.log2(np.maximum(f, 1) / 55)).astype(int); keep = (note >= 0) & (note < 84)
    m = np.pad(m, (n // 2, n)); frames = np.lib.stride_tricks.sliding_window_view(m, n)[::hop]; s = np.abs(np.fft.rfft(frames * np.hanning(n), axis=1)); out = np.zeros((len(s), 84))
    for k in range(84): out[:, k] = s[:, keep & (note == k)].sum(1)
    return np.log1p(out)

def loop(x, bpm, bars):
    m = x.mean(1); beat = 60 / bpm; fl = flux(m); t = (np.arange(len(fl)) * 220 + 512) / SR
    phase = -np.angle(np.sum(fl * np.exp(-2j * np.pi * t / beat))) % (2 * np.pi); low = flux(band(m, 40, 150))
    comb = lambda p: np.interp(np.arange(p, t[-1], beat), t, low).sum(); offs = np.arange(0, beat, .004); first = offs[np.argmax([comb(o) for o in offs])]
    F = feature(m); chroma = np.abs(np.diff(F[:, :48], axis=0)).sum(1); ft = (np.arange(len(chroma)) + .5) / 10
    down = max(range(4), key=lambda k: np.interp(np.arange(first + k * beat, t[-1] - 1, 4 * beat), ft, chroma).mean())  # harmony changes on the one
    best = None
    for count in bars:
        span = count * 4 * beat
        for s in np.arange(first + down * beat + 4 * beat, len(m) / SR - span - 1.2, 4 * beat):
            a, b = (int(round((s + d) * 10)) for d in (0, span)); w = 25
            if a < w or b + w > len(F): continue
            u, v = F[a - w:a + w], F[b - w:b + w]; body = F[a:b].sum(1); level = body[:80].mean() / body[-80:].mean()
            score = np.abs(u - v).mean() / u.mean() + .5 * abs(np.log(level)) - .02 * (count == bars[0])
            if best is None or score < best[0]: best = (score, s, span, count)
    score, s, span, count = best; i, L = int(round((s - .012) * SR)), int(round(span * SR)); fade = int(beat * .5 * SR)
    y = x[i:i + L].copy(); r = np.linspace(0, 1, fade)[:, None]
    y[-fade:] = y[-fade:] * np.cos(r * np.pi / 2) ** 2 + x[i - fade:i] * np.sin(r * np.pi / 2) ** 2  # the lead-up is the same music, so amplitudes add
    print(f"   start {s:.3f} s, {count} bars, {span:.2f} s, mismatch {score:.3f}, beat phase {phase / 2 / np.pi:.2f}"); return y

def join(y):
    """Largest sample step at the join against the ordinary steps around it."""
    z = np.concatenate([y[-SR // 5:], y[:SR // 5]]); d = np.abs(np.diff(z, axis=0)).max(1); return d[SR // 5 - 3:SR // 5 + 3].max() / np.percentile(d, 99)
def level(y, target, path, quality):
    y = y * .5; write(y, path, quality)
    y = y * 10 ** ((target - lufs(path)) / 20); peak = np.abs(y).max()
    if peak > .89: y = np.tanh(y / .89 * 1.0) * .89 if peak < 1.3 else y * .89 / peak
    write(y, path, quality); print(f"   {lufs(path):.1f} LUFS, peak {20 * np.log10(np.abs(y).max()):.1f} dB, join step {join(y):.2f}, {Path(path).stat().st_size // 1024} KB")

def ambience(x):  # crossfade 1.5 s even though the take was asked to loop
    f = int(1.5 * SR); y = x[:-f].copy(); r = np.linspace(0, 1, f)[:, None]; y[:f] = x[:f] * np.sin(r * np.pi / 2) + x[-f:] * np.cos(r * np.pi / 2); return y

def trim(m, pre=.004, floor=.03):
    e = np.abs(m); hot = np.flatnonzero(e > floor * e.max()); a = max(0, hot[0] - int(pre * SR)); return m[a:min(len(m), hot[-1] + int(.03 * SR))]
def finish(m, name, out, tail=.03, target=None):
    f = min(int(tail * SR), len(m) // 3); m = m.copy(); m[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2; m[:40] *= np.linspace(0, 1, 40)
    n = min(int(.05 * SR), len(m)); r = np.sqrt(np.convolve(m ** 2, np.ones(n) / n, "same").max()); m = m * 10 ** ((target or LEVEL.get(name.rstrip("_0123456789"), RMS)) / 20) / (r + 1e-9)
    if np.abs(m).max() > .8: m = np.tanh(m / np.abs(m).max() * 1.3) * .8 / np.tanh(1.3)
    write(m, out / f"{name}.ogg", 4); print(f"   {name} {len(m) / SR:.2f} s peak {np.abs(m).max():.2f}")
def hits(m, count, length, gap=.2):
    """The clearest separate hits of a take."""
    n = int(.012 * SR); e = np.sqrt(np.convolve(m ** 2, np.ones(n) / n, "same")); found = []; work = e.copy()
    while len(found) < count + 3 and work.max() > .12 * e.max():
        p = int(work.argmax()); found.append(p); work[max(0, p - int(gap * SR)):p + int(gap * SR)] = 0
    found = sorted(sorted(found, key=lambda p: -e[p])[:count]); cuts = []
    for p in found:
        a = p
        while a > 0 and p - a < .12 * SR and e[a] > .08 * e[p]: a -= 1
        cuts.append(m[a:a + int(length * SR)])
    return cuts

def tone(notes, length, soft=.004):
    """Rounded mallet: (start, Hz, gain, decay)."""
    t = np.arange(int(length * SR)) / SR; y = np.zeros(len(t))
    for at, hz, gain, decay in notes:
        u = np.maximum(t - at, 0); on = (t >= at) * np.minimum(u / soft, 1)
        y += gain * on * (np.sin(2 * np.pi * hz * u) * np.exp(-u / decay) + .32 * np.sin(2 * np.pi * hz * 2.01 * u) * np.exp(-u / decay * 1.8) + .11 * np.sin(2 * np.pi * hz * 3.93 * u) * np.exp(-u / decay * 4))
    return y
UI = {"tap": ([(0, 740, 1, .028)], .12, -29), "confirm": ([(0, 587.3, .8, .06), (.075, 880, 1, .10)], .42, -25), "cancel": ([(0, 659.3, .9, .05), (.07, 493.9, .8, .08)], .32, -27),
      "error": ([(0, 311.1, 1, .07), (.12, 293.7, 1, .11)], .45, -24), "message": ([(0, 987.8, .7, .09), (.09, 1318.5, 1, .16)], .6, -25)}

def main(raw, out):
    raw, out = Path(raw), Path(out); out.mkdir(parents=True, exist_ok=True)
    here = lambda name: (raw / f"{name}.mp3").exists()
    for name, (bpm, bars, loud) in MUSIC.items():
        if not here(f"m_{name}"): continue
        print("music", name); level(loop(load(raw / f"m_{name}.mp3"), bpm, bars), loud, out / f"music_{name}.ogg", 3)
    for name, loud in AMBIENCE.items():
        if not here(f"a_{name}"): continue
        print("ambience", name); y = ambience(load(raw / f"a_{name}.mp3")); level(y.mean(1)[:, None] if name in ("fountain", "fire", "skate") else y, loud, out / f"amb_{name}.ogg", 2)
    print("effects")
    for name in ("stone", "wood", "sand", "snow", "grass"):
        if not here(f"s_{name}"): continue
        for i, m in enumerate(hits(load(raw / f"s_{name}.mp3").mean(1), 4, .26 if name in ("stone", "wood") else .34)): finish(m, f"step_{name}_{i + 1}", out, .12)
    for i, m in enumerate([] if not here("s_clap") else hits(load(raw / "s_clap.mp3").mean(1), 3, .2)): finish(m, f"clap_{i + 1}", out, .1)
    for name in ("coin", "levelup", "purchase", "camera", "door", "espresso", "cloth", "cheer", "firework", "bell", "bark", "win", "oar"):
        if here(f"s_{name}"): finish(trim(load(raw / f"s_{name}.mp3").mean(1)), name, out, .25 if name in ("levelup", "cheer", "espresso", "door", "firework") else 1.2 if name == "bell" else .08)
    if here("a_glasshouse"):   # the bell flowers: eight notes of a scale without half steps, played on glass
        for i, step in enumerate((0, 2, 4, 7, 9, 12, 14, 16)):
            hz = 311.13 * 2 ** (step / 12); finish(tone([(0, hz, 1, .55), (.002, hz * 2.756, .22, .16), (.004, hz * .5, .25, .7)], 1.9, .006), f"note_{i + 1}", out, .5, -24)
    if not here("s_stone"): return
    for name, (notes, length, loud) in UI.items(): finish(tone(notes, length), name, out, .05, loud)

if __name__ == "__main__": main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else Path(__file__).parent.parent / "client/assets/audio")
