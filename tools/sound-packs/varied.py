#!/usr/bin/env python3
"""Draws the sound pack "Varied" from nothing: no samples, no recordings, only the formulas below (Python standard library).

Every situation has an instrument or a thing of its own: a car door, a cash register, a harp, a telephone line, a clock.
The names, the loudness and the length are those of the pack "Calm" (calm.py), so one can stand for the other.
Usage: python varied.py <out folder> [name ...]   writes <name>.wav (48 kHz, stereo).
"""
import array, math, random

from calm import RATE, finish, hz, write_all

TAU = 2 * math.pi


class Tape:
    """Five seconds of silence to draw on. Every t is a start in s, loud a peak, sec the time until it is 60 dB down."""

    def __init__(self):
        self.d = array.array("d", bytes(8 * 5 * RATE))
        self.rnd = random.Random(7)

    def tone(self, t, f, loud, sec, to=None, glide=.1, attack=.002, trem=0.0, vib=0.0, hold=0.0):
        """A sine; to: the pitch it glides to within glide s; hold: s at full level before it fades."""
        d, at, k = self.d, int(t * RATE), 10 ** (-3 / (sec * RATE))
        rise, held, p, e = max(1, int(attack * RATE)), int(hold * RATE), 0.0, loud
        for i in range(min(len(d) - at, int((hold + sec * 1.1) * RATE))):
            s = i / RATE
            g = f if to is None else to + (f - to) * math.exp(-4 * s / glide)
            if vib:
                g *= 1 + vib * math.sin(TAU * 5.3 * s) * min(1, s / .15)
            p += TAU * g / RATE
            v = e * math.sin(p) * (1 - trem * .5 * (1 + math.sin(TAU * 5.6 * s)))
            if i < rise:
                v *= i / rise
            if i >= held:
                e *= k
            d[at + i] += v

    def modes(self, t, f, loud, sec, table, trem=0.0):
        """Something struck: its own overtones, (times the pitch, how loud, how long against the first)."""
        for times, l, s in table:
            if f * times < 14000:
                self.tone(t, f * times, loud * l, sec * s, trem=trem, attack=.0008)

    def noise(self, t, loud, sec, f, to=None, glide=.2, width=.6, attack=.002):
        """Noise through one resonance at f that moves to to; width: small rings, large hisses."""
        d, at, k = self.d, int(t * RATE), 10 ** (-3 / (sec * RATE))
        rise, low, band, e, r = max(1, int(attack * RATE)), 0.0, 0.0, loud, self.rnd
        for i in range(min(len(d) - at, int(sec * 1.1 * RATE) + rise)):
            g = f if to is None else to + (f - to) * math.exp(-4 * i / RATE / glide)
            c = 2 * math.sin(math.pi * min(g, 9000) / RATE)
            low += c * band
            band += c * (r.uniform(-1, 1) - low - width * band)
            if i >= rise:
                e *= k
            d[at + i] += band * width * e * min(1, i / rise)

    def string(self, t, f, loud, sec, bright=.5):
        """A plucked string: noise running round a loop as long as one swing of it."""
        d, at, r = self.d, int(t * RATE), self.rnd
        size = RATE / f - .5
        n = int(size)
        part, loop, last = 1 - (size - n), [], 0.0  # (between the oldest value and the one after it)
        for _ in range(n + 1):
            last += (r.uniform(-1, 1) - last) * bright
            loop.append(last)
        mean = sum(loop) / len(loop)
        top = max(abs(v - mean) for v in loop)
        loop = [(v - mean) / top for v in loop]
        keep, p, old = 10 ** (-3 / (sec * f)), 0, 0.0
        for i in range(min(len(d) - at, int(sec * 1.1 * RATE))):
            a = loop[p]
            b = loop[p + 1 if p < n else 0]
            v = a + (b - a) * part
            d[at + i] += v * loud * min(1, i / 48)
            loop[p] = (v + old) * .5 * keep
            old = v
            p = p + 1 if p < n else 0

    def bowed(self, t, f, loud, length, attack=.06, release=.14, bright=6):
        """Low strings or a soft choir: a few overtones, two players a hair apart."""
        d, at, n = self.d, int(t * RATE), int((length + release) * RATE)
        for apart in (-.0016, .0016):
            for k in range(1, 9):
                w, l = TAU * f * k * (1 + apart) / RATE, loud * .5 / k * math.exp(-((k - 1) / bright) ** 2)
                for i in range(min(len(d) - at, n)):
                    s = i / RATE
                    e = min(1, s / attack) if s < length else 1 - (s - length) / release
                    d[at + i] += l * e * e * math.sin(w * i + k)

    def keys(self, t, f, loud, sec, trem=.25):
        """An electric piano: one sine bends another, more at the start."""
        d, at, k = self.d, int(t * RATE), 10 ** (-3 / (sec * RATE))
        w, e = TAU * f / RATE, loud
        for i in range(min(len(d) - at, int(sec * 1.1 * RATE))):
            s = i / RATE
            bend = 1.5 * math.exp(-7 * s) * math.sin(w * i) + .22 * math.exp(-30 * s) * math.sin(w * 14 * i)
            d[at + i] += e * math.sin(w * i + bend) * min(1, i / 60) * (1 - trem * .5 * (1 - math.cos(TAU * 4.8 * s)))
            e *= k

    def flute(self, t, f, loud, length):
        for times, l in ((1, 1), (2, .22), (3, .07)):
            self.tone(t, f * times, loud * l, .22, attack=.05, vib=.006, hold=length)
        self.noise(t, loud * .16, length + .1, f * 2, width=.5, attack=.03)

    # things
    def drop(self, t, f, loud):
        self.tone(t, f * .55, loud, .16, to=f * 1.35, glide=.09)
        self.tone(t, f * 1.1, loud * .18, .09, to=f * 2.7, glide=.09)

    def wood(self, t, f, loud):
        self.modes(t, f, loud, .10, ((1, 1, 1), (2.71, .45, .6), (5.1, .18, .35)))
        self.noise(t, loud * .5, .02, f * 3)

    def marimba(self, t, f, loud):
        self.modes(t, f, loud, .55, ((1, 1, 1), (3.93, .22, .30), (9.2, .06, .12)))

    def vibes(self, t, f, loud, sec=1.7):
        self.modes(t, f, loud, sec, ((1, 1, 1), (4.0, .16, .45), (10.1, .03, .12)), trem=.35)

    def glass(self, t, f, loud, sec=.9):
        self.modes(t, f, loud, sec, ((1, 1, 1), (1.004, .5, 1), (2.32, .38, .55), (4.25, .20, .30), (6.63, .08, .15)))

    def coin(self, t, f, loud):
        self.modes(t, f, loud, .28, ((1, .7, 1), (1.47, .6, .8), (2.09, .35, .6), (2.9, .15, .4)))
        self.noise(t, loud * .25, .015, 6500)

    def thud(self, t, loud, f=120, sec=.22):
        self.tone(t, f, loud, sec, to=f * .42, glide=.07)
        self.noise(t, loud * .55, .07, 260, width=1.2)

    def click(self, t, loud, f=2600):
        self.noise(t, loud, .025, f, width=.35, attack=.0005)

    def coins(self, t, times, loud):
        for i, at in enumerate(times):
            self.coin(t + at, (2750, 3480, 2320, 3950, 3010, 2600, 3620)[i % 7], loud * (1 - .07 * i))


DRAW = {}


def sound(level, wet=.17):
    """level: dB against the set, as in calm.py. wet: how much of the room is heard."""
    def keep(draw):
        DRAW[draw.__name__] = (level, wet, draw)
        return draw
    return keep


# selling

@sound(-3)
def chat_request(x):  # two bubbles, like a message
    x.drop(0, 620, .8)
    x.drop(.14, 830, .9)


@sound(2)
def ride_request(x):  # an electric piano rings like a telephone, twice
    for t in (0, .86):
        for at, note, loud in ((0, "D4", .45), (0, "A4", .6), (.13, "D5", .7), (.26, "F#5", .8), (.39, "B5", .75), (.52, "A5", .7)):
            x.keys(t + at, hz(note), loud, .75)


@sound(-3)
def rider_joined(x):  # a car door shuts, then the belt sign
    x.click(0, .5, 1900)
    x.thud(.03, 1.0)
    x.click(.09, .4, 3100)
    for f, loud in ((987.8, .34), (1318.5, .22)):
        x.tone(.40, f, loud, .55, attack=.004)


@sound(1)
def payment_ready(x):  # the drawer of a cash register: a lever, a bell
    x.click(0, .8, 1500)
    x.click(.05, .6, 2300)
    x.thud(.05, .35, 190, .10)
    x.modes(.13, hz("F#6"), .8, .95, ((1, 1, 1), (2.76, .35, .5), (5.4, .12, .25), (.5, .2, .5)))


@sound(0)
def paid(x):  # coins into a palm, over two warm strings
    x.coins(0, (0, .055, .12, .20, .31), .42)
    x.string(.04, hz("D4"), .85, 1.0, .35)
    x.string(.07, hz("A4"), .75, .9, .35)


@sound(0)
def tip(x):  # a harp runs up into the coins
    for i, note in enumerate(("D4", "A4", "D5", "F#5", "A5")):
        x.string(i * .075, hz(note), .6 + .06 * i, 1.0, .5)
    x.coins(.36, (0, .06, .13, .23), .34)


@sound(1, .28)
def big_tip(x):  # the whole harp, a chord, glass and coins
    for i, note in enumerate(("D4", "E4", "F#4", "A4", "B4", "D5", "E5", "F#5", "A5", "B5", "D6")):
        x.string(i * .05, hz(note), .42 + .02 * i, 1.0, .55)
    for i, note in enumerate(("D3", "A3", "F#4", "A4", "D5")):
        x.string(.62 + i * .018, hz(note), .65, 1.6, .45)
    x.glass(.66, hz("D6"), .22, 1.2)
    x.glass(.78, hz("A6"), .14, 1.0)
    x.coins(.72, (0, .07, .13, .22, .30, .41, .55), .22)


@sound(-1, .25)
def went_online(x):  # something starts up and lights
    x.noise(0, .8, .45, 220, 2600, .5, .7, .28)
    x.tone(0, hz("D3"), .55, .35, to=hz("D4"), glide=.35, attack=.12, hold=.22)
    for at, note, loud in ((.42, "D5", .55), (.42, "A5", .5), (.50, "F#6", .35)):
        x.vibes(at, hz(note), loud, 1.1)


@sound(-2, .25)
def went_offline(x):  # and goes out again
    x.vibes(0, hz("A5"), .5, .6)
    x.vibes(0, hz("D5"), .5, .6)
    x.tone(.10, hz("D4"), .6, .40, to=hz("D3") * .94, glide=.45, attack=.05, hold=.24)
    x.noise(.10, .7, .45, 2200, 180, .45, .7, .05)
    x.thud(.58, .55, 105)


# needs a look

@sound(3, .35)
def portal_call(x):  # wind turns, a choir opens, sparks on top; twice
    for t in (0, .98):
        x.noise(t, 1.5, .42, 260, 3200, .55, .30, .30)
        for note, loud in (("A3", .5), ("E4", .5), ("A4", .42)):
            x.bowed(t + .08, hz(note), loud, .52, .20, .22, 3)
        for i, note in enumerate(("A5", "E6", "A6")):
            x.glass(t + .30 + i * .08, hz(note), .42 - .07 * i, .55)


@sound(1)
def no_payment(x):  # two low strings, the second one lower, on a drum
    x.thud(0, .5, 100, .3)
    x.bowed(0, hz("D4"), .8, .22)
    x.bowed(0, hz("D3"), .7, .22)
    x.thud(.34, .7, 85, .4)
    x.bowed(.34, hz("A#3"), .9, .52, release=.25)
    x.bowed(.34, hz("D3"), .55, .52, release=.25)


@sound(-1, .22)
def summon_failed(x):  # the portal's wind runs out
    x.tone(0, 1050, .55, .45, to=190, glide=.50, vib=.03, hold=.12)
    x.tone(0, 1580, .22, .35, to=300, glide=.45, vib=.03, hold=.08)
    x.noise(0, .9, .55, 3600, 240, .5, .45)
    x.thud(.50, .5, 95, .25)


@sound(-1)
def shards_low(x):  # crystal on crystal, the last one is cracked
    x.glass(0, hz("A6"), .6, .7)
    x.glass(.17, hz("F#6"), .65, .7)
    for f, loud in ((1108.7, .6), (1151, .5), (2710, .3)):
        x.tone(.40, f, loud, .20, attack=.0008)
    x.noise(.40, .5, .09, 4800, 2500, .08, .4)
    x.noise(.46, .25, .06, 5600, width=.4)


@sound(-3, .08)
def no_answer(x):  # a telephone line nobody picks up
    for t, loud in ((0, .8), (.72, .55)):
        x.tone(t, 425, loud, .05, attack=.012, hold=.36)
        x.tone(t, 850, loud * .10, .05, attack=.012, hold=.36)


@sound(-2)
def paused(x):  # a clock that slows down
    for t, f, loud in ((0, 1480, .8), (.25, 1080, .8), (.56, 1480, .65), (.95, 1080, .55)):
        x.wood(t, f, loud)
    x.keys(.95, hz("A3"), .6, .8)


@sound(-3, .42)
def advert_time(x):  # the chime before an announcement at an airport
    for t, note in ((0, "A4"), (.36, "F#5"), (.72, "D5")):
        x.vibes(t, hz(note), .8)
        x.tone(t, hz(note) / 2, .22, .9)


@sound(0)
def wuber_hour(x):  # one slow bar of a late radio: drum, rim, brushes, two chords and an answer
    beat = .70
    for t, loud in ((0, .95), (1.62 * beat, .55), (2 * beat, .85)):
        x.thud(t, loud, 95, .26)
    for t in (beat, 3 * beat):
        x.wood(t, 760, .38)
        x.noise(t, .35, .12, 2100, width=1.1)
    for i in range(4):
        x.noise(i * beat, .16, .05, 8200, width=.7)
        x.noise((i + .62) * beat, .10, .04, 8200, width=.7)
    for t, bass, chord in ((0, "B2", ("D4", "F#4", "A4", "C#5")), (2 * beat, "G2", ("D4", "F#4", "B4", "E5"))):
        x.string(t, hz(bass), 1.0, 1.1, .25)
        for i, note in enumerate(chord):
            x.keys(t + i * .012, hz(note), .30, 1.2, .4)
    for t, note in ((2.62, "F#5"), (3, "A5"), (3.62, "B5")):
        x.string(t * beat, hz(note), .5, .8, .5)


# riding

@sound(0)
def driver_accepted(x):  # the indicator ticks, a guitar says yes
    x.wood(0, 900, .55)
    x.wood(.17, 640, .5)
    for t, note, loud in ((.34, "D4", .7), (.36, "A4", .7), (.48, "D5", .8), (.60, "F#5", .8)):
        x.string(t, hz(note), loud, 1.1, .4)


@sound(3, .30)
def summon_ready(x):  # a flute calls twice over a deep bell
    for t in (0, 1.02):
        x.modes(t, hz("D4"), .5, 1.0, ((1, 1, 1), (2.0, .5, .8), (2.4, .3, .6), (3.0, .2, .4)))
        x.flute(t + .04, hz("D5"), .6, .16)
        x.flute(t + .24, hz("A5"), .8, .16)
        x.flute(t + .44, hz("D6"), .7, .22)


@sound(0, .25)
def arrived(x):  # the lift is there: one bell, then an open guitar chord
    x.modes(0, hz("E6"), .55, 1.0, ((1, 1, 1), (2.0, .25, .6), (.5, .3, .8)))
    for i, note in enumerate(("D3", "A3", "D4", "F#4", "A4", "D5")):
        x.string(.32 + i * .028, hz(note), .6, 1.5, .4)


def trimmed(d):
    """Without the silence at the end; the first 1 ms comes in from nothing: no click."""
    floor = max(map(abs, d)) * .004
    end = max(i for i in range(0, len(d), 16) if abs(d[i]) > floor or abs(d[i + 7]) > floor)
    dry = d[:min(len(d), end + int(.16 * RATE))]
    for i in range(48):
        dry[i] *= i / 48
    return dry


def make(name):
    level, wet, draw = DRAW[name]
    tape = Tape()
    draw(tape)
    return finish(trimmed(tape.d), level, wet)


if __name__ == "__main__":
    write_all(DRAW, make)
