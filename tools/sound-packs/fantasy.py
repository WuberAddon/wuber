#!/usr/bin/env python3
"""Draws the sound pack "Fantasy" from nothing: no samples, no recordings, no known tune (Python standard library).

An inn, a market and a summoner at work: lute, horn, harp and drum, a purse, an anvil, an hourglass, an owl.
Good news is in D with a bright third, trouble without it. The names, the loudness and the length are those of the pack
"Calm" (calm.py), so one can stand for the other.
Usage: python fantasy.py <out folder> [name ...]   writes <name>.wav (48 kHz, stereo).
"""
import array, math, random

from calm import RATE, SOUNDS, finish, hz, loudness, write_all
from varied import TAU, Tape, trimmed


def heard(d):
    """The loudness without the deepest bass, which the ear hardly takes for loud."""
    a = x = 0.0
    thin, c = array.array("d", bytes(8 * max(len(d), int(.3 * RATE)))), math.exp(-TAU * 140 / RATE)
    for i, v in enumerate(d):
        a, x = c * (a + v - x), v
        thin[i] = a
    return loudness(thin, thin)


class Scene(Tape):
    """The tape of the pack "Varied" with the instruments and things of this one."""

    def part(self, t, level, draw):
        """Draws something by itself and lays it here at t, as loud as level says: dB against the main part (0)."""
        sub = Scene()
        sub.rnd = random.Random(int(t * 1000) + 11)
        draw(sub)
        d = sub.d
        end = max(i for i in range(0, len(d), 8) if d[i] or d[min(i + 5, len(d) - 1)]) + 8
        at, gain = int(t * RATE), 10 ** ((level - 20 - heard(d[:end])) / 20)
        for i in range(min(end, len(self.d) - at)):
            self.d[at + i] += d[i] * gain

    def through(self, t, source, peaks, loud):
        """A rough source heard through a body: peaks = (Hz, how wide, how much)."""
        out = [0.0] * len(source)
        for f, wide, much in peaks:
            r = math.exp(-math.pi * wide / RATE)
            a, b, y1, y2 = 2 * r * math.cos(TAU * f / RATE), r * r, 0.0, 0.0
            for i, v in enumerate(source):
                y = v * (1 - r) + a * y1 - b * y2
                y1, y2 = y, y1
                out[i] += y * much
        top, at = max(map(abs, out)) or 1.0, int(t * RATE)
        for i in range(min(len(out), len(self.d) - at)):
            self.d[at + i] += out[i] / top * loud

    # instruments

    def lute(self, t, note, loud=.8, sec=.8):
        """Two gut strings side by side, plucked near the bridge."""
        f = hz(note)
        self.string(t, f * .9992, loud * .6, sec, .62)
        self.string(t + .004, f * 1.0011, loud * .5, sec * .9, .55)
        self.noise(t, loud * .25, .012, 1700, width=.9, attack=.0005)

    def strum(self, t, notes, loud=.7, sec=1.3, apart=.024):
        for i, note in enumerate(notes):
            self.lute(t + i * apart, note, loud, sec)

    def harp(self, t, note, loud=.7, sec=1.3):
        self.string(t, hz(note), loud, sec, .38)

    def horn(self, t, note, loud=.8, length=.3, release=.13):
        """A hunting horn: the louder it is blown the brighter it gets, and it slides into the note."""
        d, at, f, p = self.d, int(t * RATE), hz(note), 0.0
        for i in range(min(len(d) - at, int((length + release) * RATE))):
            s = i / RATE
            e = min(1, s / .045) * (1 if s < length else max(0.0, 1 - (s - length) / release))
            p += TAU * f * (1 - .035 * math.exp(-s / .028) + .0025 * math.sin(TAU * 5 * s)) / RATE
            dark, v, l = .30 + .42 * e * e, 0.0, 1.0
            for k in range(1, 11):
                v += l * math.sin(k * p + .4 * k)
                l *= dark if k > 2 else .86
            d[at + i] += loud * .34 * e * v
        self.noise(t, loud * .3, length * .6, f * 3, width=.7, attack=.02)

    def drum(self, t, loud=1.0, f=92, sec=.34):
        """A skin over a wooden frame."""
        self.tone(t, f * 1.35, loud, sec, to=f, glide=.05, attack=.001)
        self.tone(t, f * 1.59 * 1.2, loud * .35, sec * .5, to=f * 1.59, glide=.05, attack=.001)
        self.noise(t, loud * 1.1, .045, 620, width=1.0, attack=.0006)

    def choir(self, t, notes, length, attack=.14, release=.28):
        for note in notes:
            self.bowed(t, hz(note), .5, length, attack, release, 3.2)
            self.bowed(t, hz(note) * 1.004, .3, length, attack * 1.3, release, 2.6)

    def bell(self, t, note, loud=.8, sec=1.5):
        """A cast bell: hum, strike note, and the minor third that makes it a bell."""
        self.modes(t, hz(note), loud, sec, ((.5, .45, 1.25), (1, 1, 1), (1.19, .55, .8), (1.5, .30, .55), (2, .65, .6), (2.51, .25, .35), (3.01, .22, .25), (4.1, .16, .16)))
        self.noise(t, loud * .3, .012, 2600, attack=.0004)

    def pipe(self, t, note, length, loud=.6):
        self.flute(t, hz(note), loud, length)

    # things

    def knock(self, t, loud=.9):
        self.modes(t, 215, loud, .11, ((1, 1, 1), (1.83, .7, .7), (3.1, .4, .4), (4.7, .2, .25)))
        self.noise(t, loud * 1.2, .02, 900, width=1.0, attack=.0004)

    def creak(self, t, length, slow, fast, loud=.7):
        """Old hinges: a row of little slips, heard through a door."""
        n, source, s = int((length + .05) * RATE), None, 0.0
        source = [0.0] * n
        while s < length:
            source[int(s * RATE)] = self.rnd.uniform(.6, 1) * math.sin(math.pi * min(1, .12 + .88 * s / length)) ** .5
            s += self.rnd.uniform(.88, 1.12) / (slow + (fast - slow) * math.sin(math.pi * .75 * s / length))
        self.through(t, source, ((430, 90, .7), (910, 120, 1), (1480, 160, .8), (2350, 260, .4)), loud)

    def anvil(self, t, loud=.8, f=1180):
        self.modes(t, f, loud, .75, ((1, .8, 1), (1.47, .6, .8), (2.09, .7, .55), (2.56, .4, .5), (3.39, .35, .3), (4.62, .2, .2)))
        self.noise(t, loud * .8, .008, 4200, width=.9, attack=.0003)

    def purse(self, t, n, length, loud=.4):
        """A leather purse full of coins lands in a hand."""
        self.thud(t, loud * 1.1, 130, .12)
        for i in range(n):
            s = length * (i / n) ** 1.3 + self.rnd.uniform(0, .018)
            self.coin(t + s, self.rnd.choice((2350, 2750, 3050, 3480, 3950, 4300)) * self.rnd.uniform(.98, 1.02), loud * self.rnd.uniform(.45, 1) * (1 - .6 * i / n))

    def sparks(self, t, length, n, low, high, loud=.4):
        """Magic: small glass notes that climb or fall from low to high (Hz)."""
        for i in range(n):
            x = i / (n - 1)
            self.glass(t + length * x + self.rnd.uniform(0, .012), low * (high / low) ** x * self.rnd.uniform(.97, 1.03), loud * self.rnd.uniform(.6, 1), .38)

    def flame(self, t, loud=1.0):
        self.noise(t, loud * 2, .34, 240, 1500, .16, .8, .07)
        for _ in range(9):
            self.noise(t + self.rnd.uniform(.08, .75), loud * self.rnd.uniform(.4, 1.3), .012, self.rnd.uniform(900, 3200), width=.8, attack=.0004)

    def growl(self, t, length, f, to, loud=.8):
        n, p, shake, source = int(length * RATE), 0.0, 0.0, []
        for i in range(n):
            x = i / n
            shake += (self.rnd.uniform(-1, 1) - shake) * .01
            p += (f + (to - f) * x) * (1 + 1.1 * shake) / RATE
            e = min(1, x / .10) * min(1, (1 - x) / .45)
            source.append(e * (2 * (p % 1) - 1 + .45 * self.rnd.uniform(-1, 1)) * (.62 + .38 * math.sin(TAU * p * .5)))
        self.through(t, source, ((240, 90, 1), (520, 130, .9), (1050, 220, .45), (2300, 420, .18)), loud)

    def hoot(self, t, length, f=372, loud=.7):
        self.tone(t, f * .90, loud, .10, to=f, glide=.05, attack=.03, vib=.004, hold=length)
        self.tone(t, f * 1.80, loud * .10, .08, to=f * 2, glide=.05, attack=.03, hold=length)
        self.noise(t, loud * .5, length + .06, f * 1.1, width=.35, attack=.03)

    def hoof(self, t, loud=.8, f=470):
        self.modes(t, f, loud, .07, ((1, 1, 1), (2.2, .5, .7), (3.9, .25, .4)))
        self.thud(t, loud * .55, 120, .08)


DRAW = {}


def sound(wet=.24, press=0.0):
    """wet: how much of the room is heard; press: how far single peaks are pressed down, so that the rest can be louder."""
    def keep(draw):
        DRAW[draw.__name__] = (wet, press, draw)
        return draw
    return keep


# selling

@sound(.18)
def chat_request(x):  # somebody knocks, a lute looks up
    x.part(0, 0, lambda p: (p.knock(0), p.knock(.15, .75)))
    x.part(.33, -1, lambda p: (p.lute(0, "A4"), p.lute(.09, "D5")))


@sound(.32)
def ride_request(x):  # a hunting horn calls, twice
    x.part(0, 0, lambda p: (p.horn(0, "D4", .8, .13), p.horn(.20, "A4", .9, .42)))
    x.part(.98, 0, lambda p: (p.horn(0, "A4", .8, .13), p.horn(.20, "D5", .9, .48)))
    for t in (.20, 1.18):
        x.part(t, -7, lambda p: p.drum(0))


@sound()
def rider_joined(x):  # the door of the inn, and the little bell on it
    x.part(0, -3, lambda p: p.creak(0, .34, 38, 95))
    x.part(.38, -2, lambda p: p.thud(0, 1.0, 140, .16))
    x.part(.42, 0, lambda p: (p.glass(0, hz("A6"), .5, .6), p.glass(.07, hz("D7"), .4, .5)))


@sound()
def payment_ready(x):  # the smith strikes twice: a deal
    x.part(0, -2, lambda p: p.anvil(0))
    x.part(.18, 0, lambda p: p.anvil(0, .9, 1323))
    x.part(.18, -5, lambda p: p.lute(0, "D5"))


@sound(.20)
def paid(x):  # a purse in the hand, two notes of the lute
    x.part(0, 0, lambda p: p.purse(0, 8, .30))
    x.part(.05, -1, lambda p: (p.lute(0, "D4"), p.lute(.09, "A4")))


@sound(.20)
def tip(x):  # a heavier purse and a merry run
    x.part(0, -1, lambda p: p.purse(0, 13, .46))
    x.part(.04, 0, lambda p: [p.lute(i * .085, n, .6 + .06 * i, .9) for i, n in enumerate(("D4", "F#4", "A4", "B4", "D5"))])


@sound(.34, 1.4)
def big_tip(x):  # a chest is opened: gold, horns, harp
    x.part(0, -5, lambda p: p.creak(0, .30, 30, 80))
    x.part(.34, -3, lambda p: p.thud(0, 1.0, 110, .2))
    x.part(.36, -4, lambda p: p.purse(0, 26, 1.05))
    x.part(.42, 0, lambda p: [p.horn(t, n, .7, l) for t, l, notes in ((0, .12, ("D4", "A4")), (.20, .12, ("E4", "B4")), (.40, .62, ("F#4", "A4", "D5"))) for n in notes])
    x.part(.42, -3, lambda p: [p.harp(i * .05, n, .5) for i, n in enumerate(("D4", "E4", "F#4", "A4", "B4", "D5", "E5", "F#5", "A5", "D6"))])


@sound()
def went_online(x):  # the torch is lit, the lute plays: open
    x.part(0, -1, lambda p: p.flame(0))
    x.part(.34, 0, lambda p: p.strum(0, ("D3", "A3", "D4", "F#4", "A4")))


@sound()
def went_offline(x):  # last notes, and the candle is blown out
    x.part(0, 0, lambda p: [p.lute(i * .13, n, .7 - .08 * i, .8) for i, n in enumerate(("A4", "F#4", "D4"))])
    x.part(.50, -4, lambda p: p.noise(0, 2, .26, 1500, 380, .14, .9, .05))


# needs a look

@sound(.36, 2.4)
def portal_call(x):  # drums, and the spell climbs; twice
    for t in (0, .96):
        x.part(t, -1, lambda p: (p.drum(0), p.drum(.13, .7, 104), p.drum(.42, 1, 84)))
        x.part(t, -5, lambda p: p.noise(0, 1.5, .34, 300, 3400, .42, .28, .24))
        x.part(t + .04, 0, lambda p: p.sparks(0, .42, 9, 440, 1760))
        x.part(t, -5, lambda p: p.choir(0, ("D3", "A3", "D4"), .46, .20, .22))


@sound(.26)
def no_payment(x):  # the demon has seen it
    x.part(0, 0, lambda p: p.growl(0, .85, 74, 52))
    x.part(0, -4, lambda p: p.drum(0, 1, 78, .42))
    x.part(.46, -2, lambda p: p.drum(0, 1, 66, .55))


@sound(.30)
def summon_failed(x):  # the spell crumbles
    x.part(0, 0, lambda p: p.sparks(0, .40, 9, 1900, 360))
    x.part(0, -3, lambda p: p.noise(0, 2, .42, 3600, 260, .40, .45))
    x.part(.46, -2, lambda p: p.thud(0, 1, 95, .24))


@sound(.22)
def shards_low(x):  # a cork, and nothing in the bottle
    x.part(0, -2, lambda p: (p.drop(0, 420, .9), p.click(0, .5, 1500)))
    x.part(.15, 0, lambda p: [(p.tone(t, f * 1.03, .7, .12, to=f, glide=.12, attack=.04, hold=l), p.noise(t, 1.1, l + .1, f * 1.5, width=.22, attack=.04)) for t, f, l in ((0, 311.1, .14), (.32, 246.9, .26))])


@sound(.34)
def no_answer(x):  # an owl at night
    x.part(0, 0, lambda p: (p.hoot(0, .16), p.hoot(.44, .07, 380), p.hoot(.60, .30, 366)))
    x.part(0, -15, lambda p: [p.noise(b + i * .021, 1, .012, 4700, width=.15, attack=.002) for b in (.10, .42, .74, 1.06) for i in range(4)])


@sound(.24)
def paused(x):  # sand in the glass, one low bell
    x.part(0, -5, lambda p: (p.noise(0, 1, 1.5, 5200, 4300, 1.0, .9, .10), [p.click(p.rnd.uniform(.02, 1.2), p.rnd.uniform(.2, .7), p.rnd.uniform(3200, 6200)) for _ in range(46)]))
    x.part(.08, 0, lambda p: p.bell(0, "A3", .8, 1.1))


@sound(.38)
def advert_time(x):  # the bell on the market square
    x.part(0, -1, lambda p: p.bell(0, "D4"))
    x.part(.60, 0, lambda p: p.bell(0, "D4", .9, 1.4))


@sound(.24)
def wuber_hour(x):  # a dance at the inn: 4 notes, 2 notes, then the drum alone and a chord
    step = .132
    tune = ((0, "A4"), (2, "D5"), (3, "E5"), (5, "F#5"), (6, "G5"), (8, "E5"))
    x.part(0, 0, lambda p: ([p.lute(s * step, n, .75, .6) for s, n in tune], p.strum(12 * step, ("D4", "A4", "D5", "F#5"), .6, 1.0, .014)))
    x.part(0, -5, lambda p: ([p.pipe(s * step, n[0] + n[1:-1] + str(int(n[-1]) + 1), .09) for s, n in tune], p.pipe(12 * step, "D6", .26)))
    x.part(0, -6, lambda p: [p.lute(s * step, n, .8, .7) for s, n in ((0, "D3"), (3, "A3"), (6, "G3"), (12, "D3"))])
    x.part(0, -3, lambda p: [p.drum(s * step, l, f, .22) for s, l, f in ((0, 1, 92), (2, .4, 150), (3, .7, 110), (5, .4, 150), (6, 1, 92), (8, .4, 150), (9, .8, 110), (10, .6, 130), (11, .8, 150), (12, 1.1, 84))])


# riding

@sound(.20)
def driver_accepted(x):  # hooves come nearer, the lute says yes
    x.part(0, -1, lambda p: [p.hoof(t, l, f) for t, l, f in ((0, .45, 430), (.09, .55, 480), (.19, .7, 400), (.35, .65, 430), (.44, .75, 480), (.54, 1, 400))])
    x.part(.70, 0, lambda p: (p.lute(0, "A4"), p.lute(.10, "D5", .85, 1.0), p.lute(.20, "F#5", .8, 1.0)))


@sound(.40, 2.4)
def summon_ready(x):  # voices from the other side, twice
    for t in (0, 1.0):
        x.part(t, 0, lambda p: p.choir(0, ("D4", "A4", "D5"), .50, .09, .24))
        x.part(t, -2, lambda p: (p.glass(0, hz("D6"), .5, .8), p.glass(.16, hz("A6"), .5, .7), p.glass(.32, hz("D7"), .35, .6)))
        x.part(t, -4, lambda p: (p.drum(0, 1, 80), p.drum(.32, .7, 96)))


@sound(.30)
def arrived(x):  # through the gate, and a harp
    x.part(0, -3, lambda p: p.noise(0, 2, .22, 3400, 420, .16, .5, .03))
    x.part(.13, -2, lambda p: (p.drop(0, 300, .9), p.thud(.02, .6, 110, .14)))
    x.part(.30, 0, lambda p: [p.harp(i * .045, n, .6, 1.5) for i, n in enumerate(("D3", "A3", "D4", "F#4", "A4", "D5"))])
    x.part(.58, -7, lambda p: p.pipe(0, "A5", .30))


def make(name):
    wet, press, draw = DRAW[name]
    scene = Scene()
    draw(scene)
    dry = trimmed(scene.d)
    if press:
        top = max(map(abs, dry))
        dry = array.array("d", (math.tanh(press * v / top) for v in dry))
    return finish(dry, SOUNDS[name][0] + min(4, loudness(dry, dry) - heard(dry)), wet)


if __name__ == "__main__":
    write_all(DRAW, make)
