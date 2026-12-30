"""The instruments, the tune and the noises that the sound scripts share. Needs numpy."""
import wave
import numpy as np

SR = 48000
rng = np.random.default_rng(7)
T = lambda d: np.arange(int(SR * d)) / SR
hz = lambda m: 440 * 2 ** ((m - 69) / 12)

def put(bus, t, s, g=1.0, pan=0.0):
    i = int(t * SR); s = s[:max(0, len(bus) - i)]
    bus[i:i + len(s), 0] += s * g * np.sqrt((1 - pan) / 2) * 1.41
    bus[i:i + len(s), 1] += s * g * np.sqrt((1 + pan) / 2) * 1.41

def fade(s, a=0.004, r=0.03):
    s = s.copy(); n, m = max(1, int(a * SR)), min(len(s), max(1, int(r * SR)))
    s[:n] *= np.linspace(0, 1, n); s[-m:] *= np.linspace(1, 0, m); return s

def band(s, lo, hi):
    F = np.fft.rfft(s); f = np.fft.rfftfreq(len(s), 1 / SR)
    return np.fft.irfft(F / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4), len(s))

noise = lambda d: rng.standard_normal(int(SR * d))
glide = lambda f: 2 * np.pi * np.cumsum(f) / SR

# instruments
def pluck(m, d=0.7):
    t, f = T(d), hz(m); return fade(sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (5 + 3.5 * k)) / k ** 1.3 for k in range(1, 7)))
def bell(m, d=1.8):
    t, f = T(d), hz(m); return fade(np.sin(2 * np.pi * f * t) * np.exp(-t * 2.6) + 0.3 * np.sin(2 * np.pi * f * 3.01 * t) * np.exp(-t * 6) + 0.12 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 11))
def bass(m, d=0.42):
    t, f = T(d), hz(m); return fade(np.tanh(1.6 * (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t))) * np.exp(-t * 5), 0.006)
kick = lambda: fade(np.sin(glide(48 + 90 * np.exp(-T(0.2) * 35))) * np.exp(-T(0.2) * 17))
shaker = lambda: fade(band(noise(0.06), 5000, 12000) * np.exp(-T(0.06) * 60))
snap = lambda: fade(band(noise(0.12), 1200, 5000) * np.exp(-T(0.12) * 38))

# music: a bar is 2.1 s
BEAT = 0.525
CH = [(48, [60, 64, 67]), (45, [57, 60, 64]), (41, [57, 60, 65]), (43, [59, 62, 67])]
TUNE = [[76, None, 79, 76, None, 72, 74, None], [72, None, 76, 72, None, 69, 72, None], [77, None, 81, 77, None, 76, 74, 72], [74, None, 79, None, 83, None, 79, None]]
def groove(bus, start, end, first=0, lift=0):
    b = 0
    while start + b * BEAT < end - 0.05:
        t0 = start + b * BEAT; root, ch = CH[(first + b // 4) % 4]; full = b >= 4 or first
        if b % 2 == 0: put(bus, t0, bass(root - 12 + (7 if b % 4 == 2 else 0) + 12), 0.34); put(bus, t0, kick(), 0.4 if full else 0.0)
        elif full: put(bus, t0, snap(), 0.16)
        for h in range(2):
            t = t0 + h * BEAT / 2
            if t >= end - 0.05: break
            put(bus, t, shaker(), 0.07 if h == 0 else 0.13, 0.3)
            if h == 1:
                for i, n in enumerate(ch): put(bus, t + i * 0.008, pluck(n, 0.3), 0.085, -0.35)
            n = TUNE[(first + b // 4) % 4][(b % 4) * 2 + h]
            if n: put(bus, t, pluck(n + lift), 0.2, 0.12)
        b += 1

# effects
def voice(d, pitch, vowels, breath=0.03):
    """An animal voice: a buzzy tone sent through moving mouth shapes."""
    t = T(d); x = t / d
    f = np.interp(x, *zip(*pitch)) * (1 + 0.012 * np.sin(2 * np.pi * 6.5 * t))
    p, out = glide(f), np.zeros_like(t)
    F = [np.interp(x, [v[0] for v in vowels], [v[k] for v in vowels]) for k in (1, 2, 3)]
    for k in range(1, 26):
        g = sum(a / (1 + ((f * k - c) / w) ** 2) for c, w, a in zip(F, (170, 230, 330), (1, 0.75, 0.35)))
        out += np.sin(p * k + k) * g * (f * k < 15000) / k ** 0.35
    out += breath * band(noise(d), 1500, 7000)[:len(out)] * 4
    env = np.interp(x, [0, 0.1, 0.35, 0.7, 1], [0, 0.75, 1, 0.65, 0]); out *= env
    return out / np.abs(out).max()
MOUTH = [(0, 350, 2300, 3300), (0.3, 900, 1900, 3200), (0.6, 850, 1400, 3000), (1, 400, 850, 2700)]   # m-ee-aa-ow
meow = lambda d, b: voice(d, [(0, b * 0.8), (0.25, b * 1.25), (0.5, b * 1.18), (1, b * 0.72)], MOUTH)
def tap(): return fade(band(noise(0.05), 700, 4500) * np.exp(-T(0.05) * 110)) * 0.5 + fade(np.sin(glide(230 + 260 * np.exp(-T(0.05) * 90))) * np.exp(-T(0.05) * 70)) * 0.8
def step(): return fade(band(noise(0.04), 250, 1500) * np.exp(-T(0.04) * 100))
def whoosh(d, lo, hi): return fade(band(noise(d), lo, hi) * np.sin(np.pi * T(d) / d) ** 2, 0.02, 0.05)
def pop(f): return fade(np.sin(glide(f * (0.6 + 0.9 * (1 - np.exp(-T(0.11) * 40))))) * np.exp(-T(0.11) * 26))
def slide(a, b, d, wob=0): t = T(d); return fade(np.sin(glide(np.interp(t, [0, d], [a, b]) * (1 + wob * np.sin(2 * np.pi * 9 * t)))), 0.02, 0.08)

def save(path, x):
    x = np.clip(x, -1, 1)
    with wave.open(path, "wb") as o:
        o.setnchannels(x.ndim); o.setsampwidth(2); o.setframerate(SR); o.writeframes((x * 32000).astype("<i2").tobytes())
