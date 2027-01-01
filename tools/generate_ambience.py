# egengenererat regn och däckslir -> ingen licensfråga. python3 tools/generate_ambience.py assets/sfx
import math, random, struct, sys, wave
R = 22050
def loop(x, fade):  # korstona slutet in i början så att skarven inte hörs
    n = len(x) - fade
    return [x[i] if i >= fade else x[i] * math.sqrt(i / fade) + x[n + i] * math.sqrt(1 - i / fade) for i in range(n)]
def save(name, x, top):
    m = max(map(abs, x))
    with wave.open(sys.argv[1] + '/' + name, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(b''.join(struct.pack('<h', int(v / m * top * 32767)) for v in x))
def rain(sec=9.0):
    r = random.Random(4); F = R; n = int(R * sec) + F; lo = hi = w1 = w2 = 0.0; out = [0.0] * n
    for i in range(n):
        v = r.uniform(-1, 1)
        lo += (v - lo) * .55; hi += (lo - hi) * .12
        w1 += (r.uniform(-1, 1) - w1) * .02; w2 += (w1 - w2) * .02
        gust = .6 + .4 * math.sin(2 * math.pi * i / R / sec * 2)
        out[i] = (lo - hi) * .5 + w2 * 5.5 * gust
    for _ in range(int(sec * 70)):  # enskilda droppar på plåt och asfalt
        s = r.randrange(n - 900); f = r.uniform(900, 4200); a = r.uniform(.08, .5) ** 2 * 2
        for k in range(600):
            out[s + k] += a * math.sin(6.283 * f * k / R) * math.exp(-k / 70)
    return loop(out, F)
def skid(sec=2.5):
    r = random.Random(9); F = R // 2; n = int(R * sec) + F; out = []; y = [[0, 0] for _ in range(3)]; hp = 0.0
    for i in range(n):
        v = r.uniform(-1, 1); s = 0.0
        for k, (f, q, g) in enumerate(((640, .985, 1.0), (980, .982, .7), (2300, .93, .5))):
            f *= 1 + .03 * math.sin(i / R * 31 + k)
            o = 2 * q * math.cos(6.283 * f / R) * y[k][0] - q * q * y[k][1] + v * (1 - q)
            y[k][1] = y[k][0]; y[k][0] = o; s += o * g
        hp += (v - hp) * .3
        out.append(s * (1 + .35 * math.sin(i / R * 210)) + (v - hp) * .12)  # vattenbrus ovanpå
    return loop(out, F)
save('rain_loop.wav', rain(), .7); save('skid_loop.wav', skid(), .8)
