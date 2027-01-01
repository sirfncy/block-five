# egengenererad åska -> ingen licensfråga. python3 tools/generate_thunder.py assets/sfx
import math, random, struct, sys, wave
R = 22050
def thunder(seed, close):
    rnd = random.Random(seed); n = int(R * 6.5)
    rolls = [(0.0, 1.0, 0.5)] + [(rnd.uniform(.3, 3.6), rnd.uniform(.3, .85), rnd.uniform(.4, 1.3)) for _ in range(7)]
    a = b = c = hp = 0.0; out = []
    for i in range(n):
        t = i / R
        env = sum(v * min(1, (t - s) / .05) * math.exp(-(t - s) / d) for s, v, d in rolls if t > s)
        w = rnd.uniform(-1, 1)
        k = .018 + .05 * math.exp(-t / .5) * close           # mullret mörknar med tiden
        a += (w - a) * k; b += (a - b) * k * 1.6
        c += (w - c) * .35
        crack = (c * (rnd.random() < .5 + .5 * math.exp(-t * 9))) * math.exp(-t / .16) * .22 * close
        x = math.tanh((b * 9 * env + crack) * 1.5)
        hp += (x - hp) * .004
        out.append((x - hp) * min(1, (n - i) / (R * 1.5)))
    m = max(map(abs, out))
    return [x / m * .92 for x in out]
for name, d in (('thunder_1.wav', thunder(3, 1.0)), ('thunder_2.wav', thunder(11, .35))):
    with wave.open(sys.argv[1] + '/' + name, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(b''.join(struct.pack('<h', int(x * 32767)) for x in d))
