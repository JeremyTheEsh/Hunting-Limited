"""Sounds for 1.8, made from nothing but arithmetic: the doe bleat can, rattling antlers, raking leaves, the blind's zip, a ratchet strap and the
e-bike. Plain Python, no downloads, nothing to credit. Run it from the project folder: python tools/makers/sounds6.py"""
import math, random, struct, wave

SR = 44100
TAU = 2 * math.pi


def save(name, x, peak):
    m = max(1e-9, max(abs(v) for v in x))
    k = peak / m
    with wave.open(f"snd/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in x))


def ring(x, at, f, dec, amp, ph=0.0):
    """one struck note, dying away"""
    i0 = int(at * SR); n = min(len(x) - i0, int(dec * 7 * SR))
    c = math.exp(-1.0 / (dec * SR)); a = amp
    w = TAU * f / SR
    for i in range(max(0, n)):
        x[i0 + i] += a * math.sin(w * i + ph); a *= c


def puff(x, r, at, secs, amp, lo, hi, shape=None):
    """a burst of noise between two pitches (one-pole filters)"""
    i0 = int(at * SR); n = min(len(x) - i0, int(secs * SR))
    a = 1 - math.exp(-TAU * hi / SR); b = 1 - math.exp(-TAU * lo / SR); p = q = p2 = 0.0
    for i in range(max(0, n)):
        u = i / max(1, n); e = shape(u) if shape else math.sin(math.pi * u) ** 0.7
        p += a * (r.uniform(-1, 1) - p); p2 += a * (p - p2); q += b * (p2 - q)
        x[i0 + i] += amp * e * (p2 - q)


def res(x, f, bw):
    """a throat or a box: one resonance"""
    R = math.exp(-math.pi * bw / SR); c1 = 2 * R * math.cos(TAU * f / SR); c2 = -R * R; g = 1 - R
    y1 = y2 = 0.0; out = []
    for v in x:
        y = g * v + c1 * y1 + c2 * y2; y2 = y1; y1 = y; out.append(y)
    return out


def bleat(seed):
    """the can: a reed in a little box, turned over. A nasal "maaah" that wavers and falls off at the end"""
    r = random.Random(seed); secs = r.uniform(0.78, 1.0); n = int(secs * SR); src = []; ph = 0.0; f0 = r.uniform(395, 440); trem = r.uniform(17, 22); drift = 0.0
    for i in range(n):
        u = i / n; drift += r.gauss(0, 1) * 0.0006 - drift * 0.0004
        f = f0 * (0.90 + 0.14 * math.sin(math.pi * min(1, u * 1.35)) - 0.16 * max(0, u - 0.72) / 0.28) * (1 + 0.012 * math.sin(TAU * trem * i / SR) + drift * 0.05)
        ph += f / SR; p = ph % 1.0
        v = (1 - 2 * p) if p > 0.12 else (p / 0.12 * 2 - 1)            # a buzzing reed
        src.append(v * (1 - 0.30 * (0.5 + 0.5 * math.sin(TAU * trem * i / SR))) + r.uniform(-1, 1) * 0.10)
    a = res(src, 820, 170); b = res(src, 1750, 260); c = res(src, 2950, 420); out = []
    for i in range(n):
        t = i / SR; u = i / n; e = min(1, t / 0.045) * min(1, (secs - t) / 0.16) * (0.75 + 0.25 * math.sin(math.pi * u))
        out.append((a[i] * 1.0 + b[i] * 1.5 + c[i] * 0.9 + src[i] * 0.03) * e)
    return out


def rattle(seed):
    """two antlers meeting, then ground and twisted together, the way two bucks would"""
    r = random.Random(seed); secs = 3.0; x = [0.0] * int((secs + 0.25) * SR)
    def clack(at, amp):
        body = r.uniform(0.86, 1.18)
        for f, d, a in [(640, .016, .55), (1130, .013, 1.0), (1790, .010, .8), (2680, .007, .65), (3900, .005, .40), (5600, .003, .22)]:
            ring(x, at, f * body * r.uniform(0.95, 1.05), d * r.uniform(0.7, 1.3), amp * a * r.uniform(0.5, 1.0), r.uniform(0, TAU))
        puff(x, r, at, 0.006, amp * 2.2, 900, 9000, lambda u: (1 - u) ** 2)
    t = 0.04
    clack(t, 1.0); clack(t + 0.021, 0.7)
    while t < secs - 0.25:                       # a rush of them, a grind, a breath, and again
        for _ in range(r.randint(3, 7)):
            t += r.uniform(0.045, 0.15)
            if t < secs - 0.12:
                clack(t, r.uniform(0.35, 1.0))
                if r.random() < 0.4: clack(t + r.uniform(0.012, 0.03), r.uniform(0.2, 0.5))
        g = t + 0.03; end = min(secs - 0.1, g + r.uniform(0.18, 0.5))
        while g < end: clack(g, r.uniform(0.05, 0.20)); g += r.uniform(0.010, 0.032)
        t = end + r.uniform(0.02, 0.22)
    return x


def rake(seed):
    """a stick dragged hard through leaves and into the dirt"""
    r = random.Random(seed); secs = 0.62; x = [0.0] * int((secs + 0.1) * SR)
    puff(x, r, 0.0, secs, 0.8, 300, 2600, lambda u: math.sin(math.pi * u ** 0.7) ** 1.2)
    puff(x, r, 0.03, secs * 0.9, 0.9, 1800, 9000, lambda u: math.sin(math.pi * u) ** 1.5 * 0.8)
    for _ in range(90):                          # leaves crackling
        at = r.triangular(0.02, secs, secs * 0.45); puff(x, r, at, r.uniform(0.002, 0.007), r.uniform(0.4, 2.4), 1500, 11000, lambda u: (1 - u) ** 2)
    return x


def ratchet(seed):
    r = random.Random(seed); n = r.randint(5, 7); x = [0.0] * int((n * 0.085 + 0.3) * SR); t = 0.01
    for i in range(n):
        for f, d, a in [(1900, .010, .7), (3300, .008, .9), (5200, .005, .6), (760, .014, .5)]: ring(x, t, f * r.uniform(0.96, 1.04), d, a * r.uniform(0.6, 1.0), r.uniform(0, 6))
        puff(x, r, t, 0.004, 1.5, 1500, 9000); t += r.uniform(0.060, 0.090)
    return x


def zipper(seed):
    r = random.Random(seed); secs = 0.95; x = [0.0] * int((secs + 0.05) * SR); t = 0.0
    while t < secs:                              # teeth, faster in the middle of the pull
        u = t / secs; rate = 150 + 260 * math.sin(math.pi * u); a = 0.25 + 0.75 * math.sin(math.pi * u)
        ring(x, t, 2600 * r.uniform(0.9, 1.1), .0012, 0.5 * a); ring(x, t, 4700 * r.uniform(0.9, 1.1), .0009, 0.5 * a); t += 1 / rate
    puff(x, r, 0.0, secs, 0.55, 900, 7000)
    return x


def loop(make, secs, fade=0.25):
    """a stretch that runs into its own beginning without a seam"""
    n = int(secs * SR); k = int(fade * SR); x = make(n + k); return [x[i] * math.sqrt(i / k) + x[n + i] * math.sqrt(1 - i / k) if i < k else x[i] for i in range(n)]


def motor(n):
    """a hub motor: a soft whine with its gears under it. Whole numbers of turns, so the loop meets itself"""
    return [0.55 * math.sin(TAU * 210 * i / SR) + 0.30 * math.sin(TAU * 420 * i / SR + 0.6) + 0.22 * math.sin(TAU * 630 * i / SR + 1.7) * (1 + 0.3 * math.sin(TAU * 6 * i / SR)) + 0.14 * math.sin(TAU * 1260 * i / SR) + 0.06 * math.sin(TAU * 1890 * i / SR + 2.0) for i in range(n)]


def tyres(n):
    """knobbly tyres over leaves and grit"""
    r = random.Random(5); x = [0.0] * n; puff(x, r, 0, n / SR, 0.9, 120, 1500, lambda u: 1.0); puff(x, r, 0, n / SR, 0.35, 1500, 7000, lambda u: 1.0)
    for _ in range(int(n / SR * 46)): puff(x, r, r.uniform(0, n / SR - 0.02), r.uniform(0.002, 0.008), r.uniform(0.3, 1.8), 1200, 9000, lambda u: (1 - u) ** 2)
    return x


def stand(seed):
    """the kickstand going down: a spring, and a clunk"""
    r = random.Random(seed); x = [0.0] * int(0.45 * SR)
    for f, d, a in [(520, .03, .4), (1480, .05, .25), (2350, .04, .2)]: ring(x, 0.02, f, d, a)
    for f, d, a in [(240, .03, 1.0), (610, .025, .8), (1320, .018, .5), (2900, .01, .3)]: ring(x, 0.14, f, d, a)
    puff(x, r, 0.14, 0.01, 1.2, 200, 5000)
    return x


if __name__ == "__main__":
    for i in range(3): save(f"bleat{i}", bleat(40 + i), 0.72)
    for i in range(3): save(f"rattle{i}", rattle(70 + i), 0.85)
    for i in range(3): save(f"rake{i}", rake(10 + i), 0.7)
    for i in range(2): save(f"ratchet{i}", ratchet(20 + i), 0.6)
    save("zip0", zipper(3), 0.5)
    save("bike_hum", loop(motor, 2.0), 0.5)
    save("bike_roll", loop(tyres, 3.0), 0.6)
    save("bike_stand", stand(8), 0.6)
