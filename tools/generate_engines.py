# Egna ljud: V8 (ojämn tändföljd), dubbla gräsklippare och baksmällar ur avgasrören -> ingen licensfråga.
# Kräver numpy. Blenders egen python har det:
#   /Applications/Blender.app/Contents/Resources/*/python/bin/python3* tools/generate_engines.py assets/sfx
import sys, wave
import numpy as np
R = 44100
rng = np.random.default_rng(8)
out = sys.argv[1]


def save(n, d, peak=.8):
    d = np.asarray(d)
    d = d / np.abs(d).max() * peak
    with wave.open(f"{out}/{n}", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((d * 32767).astype("<i2").tobytes())


def pulse(res, decay, noise, n):
    """Ett tändslag: tryckstöt + rörets egna toner + lite fräs."""
    t = np.arange(n) / R
    a = sum(g * np.sin(2 * np.pi * f * t + p) for f, g, p in res) * np.exp(-t * decay)
    z = np.convolve(rng.standard_normal(n), np.ones(9) / 9, "same") * np.exp(-t * decay * 1.8)
    return (a + noise * z) * np.minimum(1, t * 2500)


def loop(cycles, period, fires, tail=.09, top=800):
    """Lägg slagen i en ring så att skarven inte hörs."""
    N = int(round(cycles * period * R))
    d = np.zeros(N)
    for c in range(cycles):
        for at, gain, res, dec, ns in fires:
            p = pulse(res, dec, ns, int(tail * R)) * gain * rng.uniform(.86, 1.12)
            i = int(((c + at) * period + rng.normal(0, .0006)) * R)
            np.add.at(d, (i + np.arange(len(p))) % N, p)
    d = np.tanh(d * 1.3 / d.std() * .55)
    s = np.fft.rfft(d) # dämpa fräset i diskanten, runt hela ringen så att skarven består
    s[0] = 0
    return np.fft.irfft(s / (1 + (np.fft.rfftfreq(N, 1 / R) / top) ** 2), N)


L = [(62, 1, 0), (124, .6, .4), (215, .35, 1), (480, .12, 0)]
Q = [(71, 1, .2), (138, .55, 0), (260, .3, .7), (560, .1, 0)]
bank = "LRLLRLRR"  # tvåplansaxel: det är den ojämna ordningen som bubblar
save("engine_v8.wav", loop(14, .15, [(k / 8, 1.0 if b == "L" else .82, L if b == "L" else Q, 38, .25) for k, b in enumerate(bank)]))
m1 = [(105, 1, 0), (230, .6, .3), (620, .3, 0), (1300, .12, 0)]
m2 = [(118, 1, 0), (262, .55, .9), (700, .28, 0), (1500, .1, 0)]
save("engine_twin.wav", loop(36, .05, [(0, 1, m1, 70, .5), (.43, .9, m2, 75, .5)], .05, 1100))
for i in (1, 2):
    n = int(.3 * R)
    t = np.arange(n) / R
    d = np.zeros(n)
    for at in [0] + list(np.cumsum(rng.uniform(.035, .075, i))):
        k = int(at * R)
        d[k:] += pulse([(95, 1, 0), (190, .7, 1), (900, .2, 0)], 42, 1.5, n - k) * rng.uniform(.6, 1)
    save(f"backfire_{i}.wav", np.tanh(d * 1.6) * np.exp(-t * 5), .85)
