"""Synthesizes Fizzarium's own sound effects and ambience loops (CC0, made here).

Run: python3 tools/make_sounds.py   (needs numpy). Writes assets/audio/*.wav.
Kept in the repo so sounds can be re-tuned by editing numbers, not by hunting
for new files. Kenney sounds (CC0) sit beside these; see CREDITS.md.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)  # fixed seed: same files every run


def t(sec):
    return np.arange(int(RATE * sec)) / RATE


def env(n, attack=0.005, decay=0.2):
    """Fast attack, exponential decay."""
    x = np.arange(n) / RATE
    a = np.clip(x / attack, 0, 1)
    return a * np.exp(-x / decay)


def lowpass(x, cutoff):
    """One-pole low-pass: cheap and smooth, good for water."""
    k = 1 - np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def bell(freq, sec, decay):
    """Soft bell: a few inharmonic partials, each fading at its own rate."""
    x = t(sec)
    out = np.zeros_like(x)
    for ratio, amp, dk in ((1, 1, 1), (2.01, 0.45, 0.6), (3.03, 0.2, 0.4), (4.2, 0.1, 0.25)):
        out += amp * np.sin(2 * np.pi * freq * ratio * x) * np.exp(-x / (decay * dk))
    return out * np.clip(x / 0.004, 0, 1)


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def loop_fade(x, fade_sec=0.5):
    """Crossfade the end into the start so the loop has no click."""
    n = int(RATE * fade_sec)
    ramp = np.linspace(0, 1, n)
    head = x[:n].copy()
    x = x[n:].copy()
    x[-n:] = x[-n:] * (1 - ramp) + head * ramp
    return x


# Trick shot: the "bing bong". A high bell, then a lower one a fifth down.
bing = bell(1318.5, 0.9, 0.35)
bong = bell(880.0, 1.4, 0.5)
gap = int(RATE * 0.13)
trick = np.zeros(gap + len(bong))
trick[:len(bing)] += bing
trick[gap:] += bong * 0.9
save("trick_chime", trick)

# Zzz eats: a soft underwater gulp (sine sliding down, low-passed noise puff).
x = t(0.22)
freq = 420 * np.exp(-x * 9) + 120
gulp = np.sin(2 * np.pi * np.cumsum(freq) / RATE) * env(len(x), 0.004, 0.07)
gulp += lowpass(rng.normal(0, 1, len(x)), 900) * env(len(x), 0.002, 0.03) * 2
save("gulp", gulp, 0.7)

# Bubble blip (bubble wand, ambient bubbles): a quick upward chirp.
x = t(0.12)
freq = 500 + 1600 * x / 0.12
blip = np.sin(2 * np.pi * np.cumsum(freq) / RATE) * env(len(x), 0.002, 0.035)
save("bubble", blip, 0.5)

# Flick: a short watery swish (band of noise sweeping down).
x = t(0.25)
noise = rng.normal(0, 1, len(x))
swish = lowpass(noise, 2500) - lowpass(noise, 500)
swish *= np.sin(np.pi * np.clip(x / 0.25, 0, 1)) ** 2
save("swish", swish, 0.5)

# Rain loop: soft broadband hiss plus scattered droplets, 8 s, seamless.
x = t(8.5)
hiss = lowpass(rng.normal(0, 1, len(x)), 3000) - lowpass(rng.normal(0, 1, len(x)), 300) * 0.5
hiss *= 0.25
for _ in range(260):
    start = rng.integers(0, len(x) - 4000)
    f = rng.uniform(1800, 4200)
    d = t(0.03)
    hiss[start:start + len(d)] += np.sin(2 * np.pi * f * d) * env(len(d), 0.001, 0.008) * rng.uniform(0.1, 0.4)
save("rain_loop", loop_fade(hiss), 0.6)

# Day ambience: deep, calm underwater hum with slow swells (peaceful vibe
# for slow growers). Two detuned low tones plus rumbling filtered noise.
x = t(12.5)
swell = 0.6 + 0.4 * np.sin(2 * np.pi * x / 12.5) ** 2
hum = (np.sin(2 * np.pi * 55 * x) + 0.6 * np.sin(2 * np.pi * 82.6 * x)) * 0.15
rumble = lowpass(rng.normal(0, 1, len(x)), 220) * 1.2
save("water_loop", loop_fade((hum + rumble) * swell), 0.5)

print("wrote", sorted(os.listdir(OUT)))
