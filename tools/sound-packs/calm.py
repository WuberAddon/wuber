#!/usr/bin/env python3
"""Draws the sound pack "Calm" from nothing: no samples, no recordings, only the numbers below (Python standard library).

One family: soft mallet notes in D major. Rising = good news, falling = something went wrong, a repeated
figure = you have to click. Usage: python calm.py <out folder> [name ...]   writes <name>.wav (48 kHz, stereo).
"""
import array, math, random, sys, wave
from pathlib import Path

RATE = 48000
STEP = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def hz(note):
    """'F#5' -> 739.99"""
    return 440.0 * 2 ** ((STEP[note[0]] + ("#" in note) + 12 * (int(note[-1]) - 4)) / 12)


# partials of one note: (times the pitch, how loud, seconds until it is 60 dB down)
VOICES = {
    "mallet": [(1, 1.0, 0.95), (2.0, 0.20, 0.55), (3.01, 0.07, 0.30), (4.16, 0.09, 0.14), (0.5, 0.16, 0.20)],
    "bell": [(1, 1.0, 1.90), (2.0, 0.30, 1.20), (2.76, 0.12, 0.70), (4.07, 0.08, 0.40), (0.5, 0.14, 0.60)],
    "tap": [(1, 1.0, 0.32), (2.0, 0.16, 0.18), (4.16, 0.12, 0.07), (0.5, 0.22, 0.12)],
    "low": [(1, 1.0, 0.75), (2.0, 0.34, 0.40), (3.0, 0.13, 0.22), (0.5, 0.30, 0.45)],
    "coin": [(1, 0.55, 0.42), (1.51, 0.40, 0.34), (2.31, 0.22, 0.20)],
    "bass": [(1, 1.0, 0.85), (2.0, 0.55, 0.60), (3.0, 0.24, 0.35), (4.0, 0.08, 0.20)],
}

# name: (level in dB against the set, [(starts at s, note, voice, strength), ...])
SOUNDS = {
    # selling
    "chat_request": (-3, [(0, "F#5", "mallet", .7), (.10, "B5", "mallet", .8)]),
    "ride_request": (2, [(t + d, n, v, s) for t in (0, .62) for d, n, v, s in (
        (0, "D5", "mallet", .55), (0, "A5", "mallet", .9), (.13, "D6", "mallet", .9), (.26, "F#6", "mallet", .65))]),
    "rider_joined": (-3, [(0, "D5", "tap", .8), (.08, "A5", "mallet", .7)]),
    "payment_ready": (1, [(0, "A5", "tap", .9), (.09, "A5", "tap", .8), (.20, "E6", "mallet", .8)]),
    "paid": (0, [(0, "F#5", "mallet", .8), (.11, "D6", "mallet", .95), (.11, "D7", "coin", .16), (.17, "F#7", "coin", .12)]),
    "tip": (0, [(0, "F#5", "mallet", .75), (.10, "A5", "mallet", .8), (.20, "D6", "mallet", .95), (.32, "F#6", "mallet", .6),
                (.20, "D7", "coin", .16), (.27, "F#7", "coin", .13), (.34, "A7", "coin", .09)]),
    "big_tip": (1, [(i * .085, n, "mallet", .75) for i, n in enumerate(("D5", "F#5", "A5", "D6", "F#6"))]
                + [(.46, "D5", "bell", .45), (.46, "A5", "bell", .5), (.46, "D6", "bell", .6), (.52, "D7", "coin", .14), (.60, "A7", "coin", .10)]),
    "went_online": (-1, [(0, "D5", "mallet", .6), (.11, "F#5", "mallet", .7), (.22, "A5", "mallet", .9)]),
    "went_offline": (-2, [(0, "A5", "mallet", .7), (.11, "F#5", "mallet", .6), (.22, "D5", "mallet", .8)]),
    # needs a look
    "portal_call": (3, [(t + d, n, "mallet", s) for t in (0, .34, .68) for d, n, s in ((0, "A5", .85), (.10, "E6", .95))]),
    "no_payment": (1, [(0, "A4", "low", .9), (.20, "F4", "low", 1.0), (.20, "C5", "low", .35)]),
    "summon_failed": (-1, [(0, "F5", "mallet", .75), (.14, "D5", "mallet", .85), (.14, "A#4", "low", .30)]),
    "shards_low": (-1, [(0, "E5", "tap", .8), (.16, "E5", "tap", .75), (.32, "B4", "low", .8)]),
    "no_answer": (-3, [(0, "A4", "tap", .9), (.28, "A4", "tap", .55)]),
    "paused": (-2, [(0, "D6", "mallet", .55), (.13, "A5", "mallet", .65), (.26, "D5", "mallet", .75), (.39, "A4", "low", .5)]),
    "advert_time": (-3, [(0, "A5", "bell", .8), (0, "D5", "bell", .35)]),
    # it starts at 4:20, and the beat says so: four notes, two notes, nothing; lazy swing, B minor of the set
    "wuber_hour": (0, [(0, "B4", "mallet", .75), (.23, "D5", "mallet", .7), (.37, "E5", "mallet", .75), (.60, "F#5", "mallet", .9),
                       (.97, "A5", "mallet", .8), (1.20, "F#5", "bell", .75), (1.20, "D5", "bell", .35),
                       (0, "B2", "bass", .8), (.60, "B2", "bass", .5), (.97, "D3", "bass", .8)]),
    # riding
    "driver_accepted": (0, [(0, "A5", "mallet", .75), (.12, "F#5", "mallet", .6), (.24, "D6", "mallet", .95)]),
    "summon_ready": (3, [(t + d, n, "mallet", s) for t in (0, .50, 1.0) for d, n, s in ((0, "A5", .8), (0, "D6", .9), (.15, "F#6", .85))]),
    "arrived": (0, [(0, "A5", "mallet", .7), (.14, "D6", "mallet", .8), (.30, "D5", "bell", .5), (.30, "F#5", "bell", .5), (.30, "A5", "bell", .5)]),
}


def draw(notes):
    ends = [t + max(p[2] for p in VOICES[v]) for t, _, v, _ in notes]
    n = int((max(ends) * .72 + .16) * RATE)
    dry = array.array("d", bytes(8 * n))
    for start, note, voice, strength in notes:
        f0, at = hz(note), int(start * RATE)
        for times, loud, sec in VOICES[voice]:
            f = f0 * times
            if f > 15000:
                continue
            loud *= strength / (1 + (f / 5200) ** 2)  # soft on top
            w, k = 2 * math.pi * f / RATE, 10 ** (-3 / (sec * RATE))
            c, s = math.cos(w) * k, math.sin(w) * k
            x, y = 0.0, loud
            for i in range(at, min(n, at + int(sec * 1.15 * RATE))):
                dry[i] += x
                x, y = x * c + y * s, y * c - x * s
        # a felt touch at the start: 6 ms of soft noise
        rnd, last = random.Random(note + voice), 0.0
        for i in range(at, min(n, at + 288)):
            last += (rnd.uniform(-1, 1) - last) * .22
            dry[i] += last * .10 * strength * (1 - (i - at) / 288)
    # the first 2 ms of the whole sound come in from silence: no click
    for i in range(96):
        dry[i] *= i / 96
    return dry


def room(dry, taps):
    """A small, quiet room: four combs and an allpass."""
    n, out = len(dry), array.array("d", bytes(8 * len(dry)))
    for d in taps:
        buf, p, low = [0.0] * d, 0, 0.0
        for i in range(n):
            v = buf[p]
            low += (v - low) * .45
            buf[p] = dry[i] + low * .70
            p = p + 1 if p + 1 < d else 0
            out[i] += v * .25
    d = 241
    buf, p = [0.0] * d, 0
    for i in range(n):
        v = buf[p]
        x = out[i]
        buf[p] = x + v * .5
        out[i] = v - x * .5
        p = p + 1 if p + 1 < d else 0
    return out


def loudness(left, right):
    """The loudest 0.3 s, in dB (what the ear compares between short sounds)."""
    n, w = len(left), int(.3 * RATE)
    total = best = sum(left[i] ** 2 + right[i] ** 2 for i in range(min(w, n)))
    for i in range(w, n):
        total += left[i] ** 2 + right[i] ** 2 - left[i - w] ** 2 - right[i - w] ** 2
        best = max(best, total)
    return 10 * math.log10(max(best, 1e-12) / (2 * w))


def finish(dry, level, wet=.17, target=-19.0):
    """The room around it, the loudness of the set, a soft end: 16 bit stereo. level: dB against the set."""
    a, b = room(dry, (1427, 1621, 1801, 2027)), room(dry, (1481, 1583, 1867, 1973))
    left = [d + wet * r for d, r in zip(dry, a)]
    right = [d + wet * r for d, r in zip(dry, b)]
    gain = 10 ** ((target + level - loudness(left, right)) / 20)
    peak = max(max(map(abs, left)), max(map(abs, right))) * gain
    if peak > .84:
        gain *= .84 / peak
    n, fade = len(left), int(.12 * RATE)
    pcm = array.array("h", bytes(4 * n))
    for i in range(n):
        g = gain * (min(1.0, (n - i) / fade) ** 2 if n - i < fade else 1.0) * 32767
        pcm[2 * i], pcm[2 * i + 1] = int(left[i] * g), int(right[i] * g)
    return pcm


def make(name):
    level, notes = SOUNDS[name]
    return finish(draw(notes), level)


def write_all(names, make):
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or names:
        pcm = make(name)
        with wave.open(str(out / (name + ".wav")), "wb") as f:
            f.setnchannels(2)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes(pcm.tobytes())
        print(f"{name:16} {len(pcm) / 2 / RATE:.2f} s")


if __name__ == "__main__":
    write_all(SOUNDS, make)
