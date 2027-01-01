# Egna explosionsljud: tryckstöt, mullrande svans, splitter och ett ekande brak -> ingen licensfråga.
# Kräver numpy (Blenders python, se tools/generate_engines.py):  python3 tools/generate_boom.py assets/sfx
import sys, wave
import numpy as np
R = 44100
rng = np.random.default_rng(5)


def low(x, hz):
    s = np.fft.rfft(x)
    return np.fft.irfft(s / (1 + (np.fft.rfftfreq(len(x), 1 / R) / hz) ** 4), len(x))


for k, (f0, tail) in enumerate(((95, 1.5), (80, 1.9)), 1):
    n = int((tail + .7) * R)
    t = np.arange(n) / R
    f = 30 + (f0 - 30) * np.exp(-t * 9)
    d = np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * 3.4) * 1.3                 # trycket
    z = rng.standard_normal(n)
    d += low(z, 5200) * np.exp(-t * 26) * 1.1                                         # smällen
    d += low(z, 650) * 2.6 * np.exp(-t * 4.2)                                         # elden
    d += low(rng.standard_normal(n), 150) * 5.0 * np.exp(-t / tail * 2.6) * np.minimum(1, t * 7)  # mullret
    for at in rng.uniform(.25, tail, 26):                                             # plåtbitar som landar
        i, m = int(at * R), int(.12 * R)
        q = np.arange(min(m, n - i)) / R
        fr = rng.uniform(900, 4200)
        d[i:i + len(q)] += sum(np.sin(2 * np.pi * fr * h * q) for h in (1, 1.47, 2.3)) * np.exp(-q * rng.uniform(35, 90)) * .05 * np.exp(-at)
    d = np.tanh(d * 1.5) * np.minimum(1, t * 900) * np.minimum(1, (t[-1] - t) * 4)
    d = d / np.abs(d).max() * .95
    with wave.open(f"{sys.argv[1]}/boom_{k}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((d * 32767).astype("<i2").tobytes())
