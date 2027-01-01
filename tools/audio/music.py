"""The Willowmere songbook: original tunes, written out note by note and played by synth.py.

    python3 tools/audio/music.py OUTDIR [name ...]

Tunes are strings: "D5:1.5" is a D for a beat and a half, r is a rest, | ends a bar.
"""
import os
import re
import sys
import numpy as np
import synth as S
from synth import SR

STEP = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
KIND = {"": (0, 4, 7), "m": (0, 3, 7), "maj7": (0, 4, 7, 11), "m7": (0, 3, 7, 10), "7": (0, 4, 7, 10), "6": (0, 4, 7, 9), "sus4": (0, 5, 7),
        "7sus": (0, 5, 7, 10), "add9": (0, 4, 7, 14), "maj9": (0, 4, 11, 14), "m9": (0, 3, 10, 14)}


def pc(n):
    return STEP[n[0]] + n.count("#") - n[1:].count("b")


def midi(n):
    m = re.match(r"([A-G][#b]?)(\d)", n)
    return 12 * (int(m[2]) + 1) + pc(m[1])


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def tune(s):
    """[(start beat, midi or None, beats)], and check that every bar adds up."""
    out, at = [], 0.0
    bars = s.split("|")
    size = None
    for i, b in enumerate(bars):
        t0 = at
        for tok in b.split():
            n, d = tok.split(":")
            out.append((at, None if n == "r" else midi(n), float(d)))
            at += float(d)
        size = size or at - t0
        assert abs(at - t0 - size) < 1e-6, "bar %d of %r has %g beats" % (i + 1, s[:40], at - t0)
    return out, at


class Chord:
    def __init__(self, name):
        name, _, low = name.partition("/")
        m = re.match(r"([A-G][#b]?)(.*)", name)
        self.root = pc(m[1]) % 12
        self.low = pc(low) % 12 if low else self.root
        self.pcs = [(self.root + k) % 12 for k in KIND[m[2]]]

    def voice(self, mid=60):
        """The notes, folded into the octave round mid, low to high."""
        return sorted(p + 12 * round((mid - p) / 12) for p in self.pcs)

    def bass(self, lo=33):
        return lo + (self.low - lo) % 12


class Song:
    def __init__(self, bpm, beats=4, swing=.5, seed=1, key=0):
        self.spb, self.beats, self.swing, self.key = 60 / bpm, beats, swing, key
        self.r = np.random.default_rng(seed)
        self.notes = []          # (seconds, samples, pan, send)
        self.end = 0.0

    def when(self, beat):
        """Off-beats come a touch late when the song swings."""
        b = np.floor(beat)
        f = beat - b
        f = f * 2 * self.swing if f <= .5 else self.swing + (f - .5) * 2 * (1 - self.swing)
        return (b + f) * self.spb

    def put(self, beat, y, pan=0.0, loose=.008):
        t = max(self.when(beat) + self.r.normal(0, loose), 0)
        self.notes.append((t, y, pan))
        self.end = max(self.end, t + len(y) / SR)

    def play(self, inst, m, beat, beats, v, pan=0.0, legato=.95, loose=.008):
        d = self.when(beat + beats) - self.when(beat)
        self.put(beat, inst(hz(m + self.key), d * legato, float(np.clip(v * self.r.normal(1, .06), .05, 1))), pan, loose)

    # ---------------------------------------- parts
    def lead(self, inst, t, at, v=.6, pan=0.0, octave=0, legato=.96):
        for b, m, d in tune(t)[0]:
            if m is not None:
                # lean on the first beat of the bar and on high notes
                w = v * (1.08 if b % self.beats == 0 else 1.0) * (1 + (m - 74) * .006)
                self.play(inst, m + 12 * octave, at + b, d, w, pan, legato)

    def under(self, inst, t, chords, at, v=.35, pan=.25, gap=3):
        """A second voice: the chord note at least a third below the tune, on its longer notes."""
        ch = self.spread(chords)
        for b, m, d in tune(t)[0]:
            if m is None or d < 1:
                continue
            c = ch(b)
            k = m - gap
            while k % 12 not in c.pcs:
                k -= 1
            self.play(inst, k, at + b, d, v, pan)

    def spread(self, chords):
        bars = [[Chord(c) for c in b.split(",")] for b in chords.split()]
        return lambda b: bars[int(b // self.beats) % len(bars)][int((b % self.beats) / self.beats * len(bars[int(b // self.beats) % len(bars)]))]

    def bars(self, chords):
        return len(chords.split())

    def pattern(self, inst, chords, at, pat, v=.4, mid=60, pan=-.2, hold=1.0, legato=1.0):
        """pat: one bar of (beat, which chord notes, loudness)."""
        ch = self.spread(chords)
        for bar in range(self.bars(chords)):
            for b, which, w in pat:
                vo = ch(bar * self.beats + b).voice(mid)
                vo = vo + [n + 12 for n in vo]
                for j, k in enumerate(which):
                    self.play(inst, vo[k], at + bar * self.beats + b + j * .02, hold, v * w, pan, legato)

    def pad(self, inst, chords, at, v=.3, mid=60, pan=0.0):
        ch = self.spread(chords)
        for bar in range(self.bars(chords)):
            n = len(chords.split()[bar].split(","))
            for h in range(n):
                b = bar * self.beats + h * self.beats / n
                vo = ch(b).voice(mid)
                for j, m in enumerate(vo):
                    self.play(inst, m, at + b, self.beats / n, v, pan + (j / max(len(vo) - 1, 1) - .5) * .7, 1.0, .02)

    def low(self, chords, at, pat, v=.6, inst=S.bass):
        """pat: (beat, 0 root / 1 fifth / 2 octave, beats, loudness)"""
        ch = self.spread(chords)
        for bar in range(self.bars(chords)):
            for b, w, d, l in pat:
                c = ch(bar * self.beats + b)
                n = c.bass()
                f = n + (7 if (c.root + 7) % 12 in c.pcs and c.low == c.root else 12)
                self.play(inst, [n, f, n + 12][w], at + bar * self.beats + b, d, v * l, 0, .92)

    def beat(self, bars, at, pat):
        for bar in range(bars):
            for f, b, v, pan in pat:
                self.put(at + bar * self.beats + b, f(v * self.r.normal(1, .1)), pan, .006)

    def mix(self, wet=.2, hall=1.9, level=-21.0):
        x = np.zeros((int(SR * (self.end + .5)), 2))
        for t, y, pan in self.notes:
            i = int(t * SR)
            a = (np.clip(pan, -1, 1) + 1) * np.pi / 4
            x[i:i + len(y), 0] += y * np.cos(a)
            x[i:i + len(y), 1] += y * np.sin(a)
        x = S.reverb(x, hall, wet)
        for c in (0, 1):
            x[:, c] = S.band(x[:, c], 38, 13500)
        x *= 10 ** ((level - S.loud(x)) / 20)
        # catch the odd peak softly
        x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .38 * np.tanh((np.abs(x) - .6) / .38)), x)
        n = int(SR * 1.8)
        x[-n:] *= np.linspace(1, 0, n)[:, None] ** 1.5
        return x


E8 = [0, .5, 1, 1.5, 2, 2.5, 3, 3.5]
ARP = [(b, (k,), 1.0 if b in (0, 2) else .75) for b, k in zip(E8, (0, 2, 3, 4, 5, 4, 3, 2))]
ROLL3 = [(b, (k,), 1.0 if b == 0 else .75) for b, k in zip((0, .5, 1, 1.5, 2, 2.5), (0, 2, 3, 4, 3, 2))]
STRUM = [(0, (0, 1, 2), 1.0), (1, (0, 1, 2, 3), .8), (1.5, (3, 2, 1), .55), (2.5, (3, 2, 1), .6), (3, (0, 1, 2, 3), .85), (3.5, (3, 2), .5)]
WALTZ = [(1, (0, 1, 2), .8), (2, (0, 1, 2), .7)]
ROOT5 = [(0, 0, 1.8, 1), (2, 1, 1.8, .85)]

# ================================================================ the Willowmere tune
WA = "D5:1 B4:.5 D5:.5 G5:1.5 F#5:.5 | E5:1 D5:1 B4:2 | C5:1 E5:.5 D5:.5 C5:1 A4:1 | B4:.5 A4:.5 F#4:1 A4:2 | D5:1 B4:.5 D5:.5 G5:1.5 A5:.5 | B5:1 A5:.5 G5:.5 E5:2 | C5:.5 E5:.5 G5:1 F#5:.5 E5:.5 D5:1 | G5:3 r:1"
WAc = "G Em7 Cadd9 D G Em7 Am7,D7 G"
WB = "E5:1.5 G5:.5 C6:1 B5:.5 A5:.5 | G5:1 D5:1 B4:2 | C5:1.5 D5:.5 E5:1 G5:1 | D5:3 r:1 | E5:1.5 G5:.5 C6:1 B5:.5 C6:.5 | D6:1 B5:1 F#5:2 | G5:1 E5:1 G5:1 A5:1 | A5:2 F#5:1 D5:1"
WBc = "C G/B Am7 G C Bm7 Em7 D"


def title():
    s = Song(84, seed=2)
    s.pattern(S.guitar, "G Cadd9 G D", 0, ARP, .42, 55, -.25, 1.6)
    s.pad(S.strings, "G Cadd9 G D", 0, .22)
    a = 16
    s.lead(S.piano, WA, a, .62, .1)
    s.pattern(S.guitar, WAc, a, ARP, .40, 55, -.3, 1.6)
    s.low(WAc, a, ROOT5, .42)
    a += 32
    s.lead(S.flute, WA, a, .50, .15)
    s.under(S.clarinet, WA, WAc, a, .24, -.2)
    s.pattern(S.guitar, WAc, a, ARP, .40, 55, -.3, 1.6)
    s.pad(S.strings, WAc, a, .30)
    s.low(WAc, a, ROOT5, .5)
    a += 32
    s.lead(S.piano, WB, a, .62, .05)
    s.pattern(S.guitar, WBc, a, ARP, .38, 55, -.3, 1.6)
    s.pad(S.strings, WBc, a, .40)
    s.low(WBc, a, ROOT5, .5)
    s.beat(8, a, [(S.shaker, b, .5 if b % 1 else .3, .4) for b in E8])
    a += 32
    s.lead(S.flute, WA, a, .52, .15)
    s.lead(S.piano, WA, a, .34, 0, -1)
    s.under(S.strings, WA, WAc, a, .55, .1, 5)
    s.pattern(S.guitar, WAc, a, ARP, .42, 55, -.3, 1.6)
    s.pad(S.strings, WAc, a, .34)
    s.low(WAc, a, ROOT5, .52)
    s.beat(8, a, [(S.shaker, b, .5 if b % 1 else .3, .4) for b in E8])
    a += 32
    s.pattern(S.guitar, "Cadd9 G", a, ARP, .36, 55, -.25, 1.8)
    s.lead(S.musicbox, "E5:1 G5:1 D5:2 | G5:1 B5:1 D6:2", a, .34, .2)
    for k in (43, 50, 55, 59, 62):
        s.play(S.guitar, k, a + 8 + (k - 43) * .012, 5, .42, -.1)
    return s.mix(.24)


def spring():
    A = "G4:.5 C5:.5 E5:1 D5:.5 E5:.5 C5:1 | A4:.5 C5:.5 F5:1 E5:.5 C5:.5 A4:1 | G4:.5 C5:.5 E5:.5 G5:.5 E5:1 C5:1 | D5:1.5 E5:.5 D5:1 r:1 | G4:.5 C5:.5 E5:1 D5:.5 E5:.5 G5:1 | A5:1 G5:.5 F5:.5 E5:.5 F5:.5 A5:1 | G5:.5 F5:.5 D5:1 B4:.5 D5:.5 F5:1 | E5:1 C5:2 r:1"
    Ac = "C F C G C F G7 C"
    B = "E5:1.5 C5:.5 A4:1 C5:1 | B4:1.5 G4:.5 E5:2 | F5:1 E5:.5 D5:.5 C5:1 A4:1 | G4:2 r:.5 G4:.5 A4:.5 B4:.5 | C5:1.5 D5:.5 E5:1 A5:1 | F#5:1.5 E5:.5 D5:2 | A5:1 G5:.5 F5:.5 E5:1 C5:1 | D5:2 B4:1 G4:1"
    Bc = "Am Em F C Am D7 F G"
    s = Song(104, swing=.55, seed=4)
    perc = [(S.shaker, b, .55 if b % 1 else .3, .4) for b in E8] + [(lambda v: S.block(v, 1050), 1, .22, -.4), (lambda v: S.block(v, 790), 2.5, .2, -.4), (S.kick, 0, .22, 0), (S.kick, 2, .16, 0)]
    s.pattern(S.uke, "C F C G", 0, STRUM, .34, 65, -.3, .7)
    a = 16
    for lead, v, o in ((S.marimba, .75, 0), (S.flute, .46, 0)):
        s.lead(lead, A, a, v, .15, o)
        s.pattern(S.uke, Ac, a, STRUM, .34, 65, -.3, .7)
        s.low(Ac, a, ROOT5, .5)
        s.beat(8, a, perc)
        a += 32
    s.lead(S.clarinet, B, a, .46, .1)
    s.pattern(S.kalimba, Bc, a, ARP, .26, 67, -.3)
    s.pad(S.strings, Bc, a, .32)
    s.low(Bc, a, ROOT5, .5)
    s.beat(8, a, perc[:8])
    a += 32
    s.lead(S.flute, A, a, .46, .15)
    s.lead(S.marimba, A, a, .42, -.1, -1)
    s.under(S.clarinet, A, Ac, a, .24, -.15)
    s.pattern(S.uke, Ac, a, STRUM, .34, 65, -.3, .7)
    s.pad(S.strings, Ac, a, .24)
    s.low(Ac, a, ROOT5, .52)
    s.beat(8, a, perc)
    a += 32
    s.pattern(S.uke, "F G C", a, STRUM[:4], .32, 65, -.3, .8)
    s.lead(S.marimba, "A4:.5 C5:.5 F5:1 A5:2 | G5:.5 F5:.5 D5:1 B4:2 | C5:1 G5:1 C6:2", a, .6, .15)
    s.low("F G C", a, ROOT5, .45)
    return s.mix(.17, 1.4)


def summer():
    A = "F#5:1.5 E5:.5 D5:1 A4:1 | B4:.5 D5:.5 F#5:1 E5:.5 D5:.5 B4:1 | G4:.5 B4:.5 D5:1 E5:.5 D5:.5 B4:1 | C#5:1 E5:1 A4:2 | F#5:1.5 E5:.5 D5:1 A5:1 | B5:1 A5:.5 F#5:.5 D5:2 | E5:.5 D5:.5 B4:1 C#5:.5 E5:.5 C#5:1 | D5:3 r:1"
    Ac = "D Bm7 G A7 D Bm7 G,A7 D"
    B = "B5:1 A5:.5 G5:.5 D5:2 | A5:1 F#5:.5 E5:.5 D5:2 | G5:1 F#5:.5 E5:.5 B4:1 E5:1 | C#5:3 r:1 | B5:1 A5:.5 G5:.5 B5:1 D6:1 | A5:1.5 F#5:.5 D5:2 | E5:.5 F#5:.5 G#5:1 B5:1 G#5:1 | A5:2 G5:1 E5:1"
    Bc = "G D/F# Em7 A G D/F# E7 A7"
    s = Song(90, swing=.62, seed=6)
    walk = [(0, 0, .95, 1), (1, 1, .95, .7), (2, 2, .95, .85), (3, 1, .95, .7)]
    perc = [(S.brush, 1, .7, .3), (S.brush, 3, .75, .3), (S.kick, 0, .24, 0), (S.kick, 2, .2, 0)] + [(S.shaker, b, .34, -.4) for b in (.5, 1.5, 2.5, 3.5)]
    s.pattern(S.guitar, "D G D A7", 0, STRUM, .30, 58, -.3, .9)
    s.low("D G D A7", 0, ROOT5, .5)
    a = 16
    s.lead(S.whistle, A, a, .50, .15)
    s.pattern(S.guitar, Ac, a, STRUM, .30, 58, -.3, .9)
    s.low(Ac, a, ROOT5, .52)
    s.beat(8, a, perc[2:])
    a += 32
    s.lead(S.accordion, A, a, .42, .15)
    s.under(S.accordion, A, Ac, a, .24, -.1)
    s.pattern(S.guitar, Ac, a, STRUM, .30, 58, -.3, .9)
    s.low(Ac, a, walk, .52)
    s.beat(8, a, perc)
    a += 32
    s.lead(S.piano, B, a, .62, .1)
    s.pattern(S.guitar, Bc, a, ARP, .34, 57, -.3, 1.4)
    s.pad(S.strings, Bc, a, .28)
    s.low(Bc, a, walk, .5)
    s.beat(8, a, perc)
    a += 32
    s.lead(S.whistle, A, a, .44, .2)
    s.lead(S.accordion, A, a, .28, -.1, -1)
    s.pattern(S.guitar, Ac, a, STRUM, .32, 58, -.3, .9)
    s.low(Ac, a, walk, .54)
    s.beat(8, a, perc)
    a += 32
    s.pattern(S.guitar, "G A7 D", a, STRUM[:3], .3, 58, -.3, 1.2)
    s.lead(S.piano, "B4:.5 D5:.5 G5:1 B5:2 | A5:1 G5:1 E5:2 | D5:4", a, .5, .1)
    s.low("G A7 D", a, ROOT5, .48)
    return s.mix(.17, 1.4)


def autumn():
    A = "A4:1 C5:1 E5:1 | F5:2 E5:1 | D5:.5 E5:.5 G5:1 E5:1 | D5:3 | C5:1 D5:1 E5:1 | A5:2 G5:.5 F5:.5 | D5:1 G5:1 B4:1 | C5:2 B4:1"
    Ac = "Am F C G Am F G Am"
    A2 = "A4:1 C5:1 E5:1 | F5:2 E5:1 | G5:1.5 E5:.5 C5:1 | D5:3 | A5:1 G5:.5 F5:.5 C5:1 | B4:1 D5:1 G5:1 | E5:2 C5:1 | A4:3"
    A2c = "Am F C G F G Am Am"
    B = "C5:1 F5:1 A5:1 | G5:2 E5:1 | D5:1 G5:1 B5:1 | C6:2 B5:.5 A5:.5 | A5:1 F5:1 C5:1 | E5:2 G5:1 | F5:1 E5:1 D5:1 | E5:2 G#4:1"
    Bc = "F C G Am F C Dm E7"
    s = Song(98, 3, seed=8)
    one = [(0, 0, 2.6, 1)]
    s.pattern(S.guitar, "Am F C G", 0, ROLL3, .42, 57, -.25, 1.6)
    a = 12
    s.lead(S.clarinet, A, a, .52, .12)
    s.lead(S.clarinet, A2, a + 24, .52, .12)
    for c, o in ((Ac, 0), (A2c, 24)):
        s.pattern(S.guitar, c, a + o, ROLL3, .42, 57, -.3, 1.6)
        s.low(c, a + o, one, .46)
    a += 48
    s.lead(S.piano, B, a, .6, .1)
    s.pattern(S.guitar, Bc, a, ROLL3, .36, 57, -.3, 1.6)
    s.pad(S.strings, Bc, a, .42)
    s.low(Bc, a, one, .5)
    a += 24
    s.lead(S.accordion, A, a, .36, .15)
    s.lead(S.clarinet, A2, a + 24, .5, .12)
    s.under(S.strings, A2, A2c, a + 24, .5, -.2)
    for c, o in ((Ac, 0), (A2c, 24)):
        s.pattern(S.guitar, c, a + o, WALTZ, .32, 60, -.3, .9)
        s.pad(S.strings, c, a + o, .30, 57)
        s.low(c, a + o, one, .52)
        s.beat(8, a + o, [(S.brush, 1, .35, .3), (S.brush, 2, .3, .3)])
    a += 48
    s.lead(S.piano, B, a, .58, .1)
    s.lead(S.flute, B, a, .26, -.2)
    s.pattern(S.guitar, Bc, a, ROLL3, .36, 57, -.3, 1.6)
    s.pad(S.strings, Bc, a, .42)
    s.low(Bc, a, one, .5)
    a += 24
    s.lead(S.clarinet, A2, a, .46, .12)
    s.pattern(S.guitar, A2c, a, ROLL3, .38, 57, -.3, 1.6)
    s.low(A2c, a, one, .44)
    a += 24
    for k in (45, 52, 57, 60, 64):
        s.play(S.guitar, k, a + (k - 45) * .015, 5, .4, -.1)
    return s.mix(.25, 2.1)


def winter():
    A = "A5:1.5 G5:.5 C5:1 F5:1 | E5:2 G5:2 | F5:1 E5:.5 D5:.5 A4:1 D5:1 | E5:3 r:1 | D5:1 F5:1 A5:1 C6:1 | A5:2 F5:2 | G5:1 F5:.5 D5:.5 Bb4:1 D5:1 | C5:3 r:1"
    Ac = "Fmaj7 C/E Dm7 C Bbmaj7 F/A Gm7 C"
    B = "F5:1 A5:1 D6:1.5 C6:.5 | Bb5:1 A5:1 F5:2 | A5:1 C6:1 F5:1.5 G5:.5 | E5:3 r:1 | F5:1 A5:1 D6:1 E6:1 | F6:1 D6:1 Bb5:2 | D6:1 Bb5:1 G5:1 F5:1 | E5:2 G5:2"
    Bc = "Dm Bbmaj7 F C Dm Bbmaj7 Gm7 C7"
    s = Song(76, seed=10)
    slow = [(0, 0, 3.6, 1)]
    half = [(0, (0,), 1), (1, (2,), .7), (2, (4,), .8), (3, (3,), .65)]
    s.pattern(S.piano, "Fmaj7 C/E Fmaj7 C", 0, half, .36, 58, -.2, 2)
    a = 16
    s.lead(S.musicbox, A, a, .46, .15)
    s.pattern(S.piano, Ac, a, half, .34, 58, -.2, 2)
    s.pad(S.strings, Ac, a, .26)
    a += 32
    s.lead(S.piano, B, a, .56, .05)
    s.lead(S.musicbox, B, a, .16, .3, 1)
    s.pad(S.strings, Bc, a, .44)
    s.pattern(S.piano, Bc, a, half, .28, 55, -.2, 2)
    s.low(Bc, a, slow, .42)
    s.beat(8, a, [(S.triangle, 0, .18, .5)])
    a += 32
    s.lead(S.flute, A, a, .42, .1)
    s.lead(S.musicbox, A, a, .26, .3)
    s.pattern(S.piano, Ac, a, half, .34, 58, -.2, 2)
    s.pad(S.strings, Ac, a, .40)
    s.low(Ac, a, slow, .42)
    s.beat(8, a, [(S.triangle, 0, .16, .5)] + [(S.shaker, b, .22, -.5) for b in (0, 1, 2, 3)])
    a += 32
    s.lead(S.musicbox, "A5:1 C6:1 F6:2 | E6:4 | F5:4", a, .36, .15)
    s.pad(S.strings, "Bbmaj7 C F", a, .34)
    s.pattern(S.piano, "Bbmaj7 C F", a, half, .28, 58, -.2, 2)
    return s.mix(.32, 2.6)


def evening():
    """The Willowmere tune again, slow, as the lamps come on."""
    s = Song(62, seed=12, key=-4)
    slow = [(0, 0, 3.6, 1)]
    comp = [(0, (0, 1, 2), 1.0), (2.5, (1, 2), .6)]
    c0 = "Cmaj9 G/B Am9 D7sus"
    s.pattern(S.rhodes, c0, 0, comp, .34, 60, -.15, 2.4)
    a = 16
    Ac = "Gmaj7 Em9 Cmaj9 D7sus Gmaj7 Em9 Am7,D7 Gmaj7"
    s.lead(S.kalimba, WA, a, .44, .2)
    s.pattern(S.rhodes, Ac, a, comp, .34, 60, -.15, 2.4)
    s.low(Ac, a, slow, .42)
    a += 32
    Bc = "Cmaj9 G/B Am9 G Cmaj9 Bm7 Em9 D7sus"
    s.lead(S.flute, WB, a, .38, .12)
    s.pattern(S.rhodes, Bc, a, comp, .32, 60, -.15, 2.4)
    s.pad(S.strings, Bc, a, .32)
    s.low(Bc, a, slow, .44)
    a += 32
    s.lead(S.piano, WA, a, .44, .1)
    s.pattern(S.rhodes, Ac, a, comp, .30, 60, -.15, 2.4)
    s.pad(S.strings, Ac, a, .30)
    s.low(Ac, a, slow, .42)
    a += 32
    s.pattern(S.rhodes, "Cmaj9 Gmaj7", a, comp[:1], .32, 60, -.1, 4)
    s.lead(S.kalimba, "E5:1 G5:1 B5:2 | D6:4", a, .34, .2)
    return s.mix(.30, 2.6, -23)


def rainy():
    A = "G5:1 F5:.5 D5:.5 Bb4:2 | r:.5 Eb5:.5 D5:.5 C5:.5 G4:2 | r:.5 C5:.5 Eb5:.5 G5:.5 Bb5:1 G5:1 | F5:3 r:1 | G5:1 F5:.5 D5:.5 Bb4:1 F5:1 | Eb5:1 D5:.5 C5:.5 G5:2 | Ab5:1 G5:.5 Eb5:.5 C5:1 Eb5:1 | D5:1 C5:1 Bb4:2"
    Ac = "Ebmaj9 Cm9 Abmaj9 Bb7sus Ebmaj9 Cm9 Fm7 Bb7sus"
    B = "C6:1.5 Bb5:.5 G5:2 | Bb5:1.5 F5:.5 D5:2 | Ab5:1 G5:.5 F5:.5 C5:1 Eb5:1 | D5:3 r:1 | C6:1.5 Bb5:.5 G5:1 Eb5:1 | D5:1 F5:1 Bb5:2 | Ab5:1 F5:1 Eb5:1 C5:1 | D5:2 F5:2"
    Bc = "Abmaj7 Gm7 Fm7 Ebmaj7 Abmaj7 Gm7 Fm7 Bb7"
    s = Song(74, swing=.61, seed=14)
    comp = [(0, (0, 1, 2, 3), 1.0), (1.5, (1, 2, 3), .55), (2.5, (0, 1, 2), .7)]
    lo = [(0, 0, 1.4, 1), (1.5, 0, .5, .55), (2, 1, 1.4, .8), (3.5, 2, .5, .5)]
    dr = [(S.kick, 0, .34, 0), (S.kick, 2.5, .24, 0), (S.brush, 1, .8, .15), (S.brush, 3, .85, .15)] + [(S.shaker, b, .30 if b % 1 else .2, .4) for b in E8]
    s.pattern(S.rhodes, "Ebmaj9 Cm9 Abmaj9 Bb7sus", 0, comp, .32, 61, -.2, 1.3)
    a = 16
    for lead, v, drums in ((S.piano, .52, dr[:4]), (S.kalimba, .48, dr)):
        s.lead(lead, A, a, v, .15)
        s.pattern(S.rhodes, Ac, a, comp, .32, 61, -.2, 1.3)
        s.low(Ac, a, lo, .50)
        s.beat(8, a, drums)
        a += 32
    s.lead(S.clarinet, B, a, .42, .1)
    s.pattern(S.guitar, Bc, a, ARP, .30, 58, -.3, 1.2)
    s.pattern(S.rhodes, Bc, a, comp[:1], .26, 61, .1, 3)
    s.low(Bc, a, lo, .50)
    s.beat(8, a, dr)
    a += 32
    s.lead(S.piano, A, a, .52, .15)
    s.pattern(S.rhodes, Ac, a, comp, .32, 61, -.2, 1.3)
    s.low(Ac, a, lo, .50)
    s.beat(8, a, dr)
    a += 32
    s.pattern(S.rhodes, "Abmaj9 Ebmaj9", a, comp[:1], .32, 61, -.1, 4)
    s.lead(S.kalimba, "C5:1 Eb5:1 G5:2 | Bb5:4", a, .4, .2)
    return s.mix(.2, 1.7, -22)


def home():
    A = "B4:1 D5:1 G5:1 | F#5:2 D5:1 | E5:1 G5:1 B5:1 | G5:2 E5:1 | D5:1.5 E5:.5 D5:1 | C5:1 E5:1 A4:1 | F#4:1 A4:1 C5:1 | B4:3"
    Ac = "G D/F# Em C G/B Am7 D7 G"
    B = "E5:1 G5:1 C6:1 | B5:2 G5:1 | A5:1 G5:1 E5:1 | G5:3 | E5:1 G5:1 C6:1 | D6:2 B5:1 | A5:1 G5:1 E5:1 | F#5:2 A5:1"
    Bc = "C G Am Em C G A7 D7"
    s = Song(88, 3, seed=16)
    left = [(0, (0,), 1), (1, (2,), .7), (2, (3,), .7)]
    s.pattern(S.piano, "G C G D7", 0, left, .36, 52, -.15, 1.8)
    a = 12
    s.lead(S.piano, A, a, .56, .1)
    s.pattern(S.piano, Ac, a, left, .34, 52, -.15, 1.8)
    a += 24
    s.lead(S.musicbox, A, a, .36, .2)
    s.pattern(S.guitar, Ac, a, ROLL3, .36, 57, -.25, 1.5)
    s.low(Ac, a, [(0, 0, 2.6, 1)], .36)
    a += 24
    s.lead(S.piano, B, a, .58, .1)
    s.pattern(S.piano, Bc, a, left, .34, 52, -.15, 1.8)
    s.pad(S.strings, Bc, a, .32)
    s.low(Bc, a, [(0, 0, 2.6, 1)], .38)
    a += 24
    s.lead(S.clarinet, A, a, .40, .12)
    s.pattern(S.guitar, Ac, a, ROLL3, .36, 57, -.25, 1.5)
    s.pad(S.strings, Ac, a, .26)
    s.low(Ac, a, [(0, 0, 2.6, 1)], .38)
    a += 24
    s.lead(S.piano, B, a, .54, .1)
    s.lead(S.musicbox, B, a, .15, .3)
    s.pattern(S.guitar, Bc, a, ROLL3, .34, 57, -.25, 1.5)
    s.pad(S.strings, Bc, a, .34)
    s.low(Bc, a, [(0, 0, 2.6, 1)], .38)
    a += 24
    s.lead(S.piano, A, a, .50, .1)
    s.pattern(S.piano, Ac, a, left, .32, 52, -.15, 1.8)
    a += 24
    for k in (43, 50, 55, 59, 62, 67):
        s.play(S.piano, k, a + (k - 43) * .02, 4, .34, 0)
    return s.mix(.22, 1.7, -22)


def fair():
    A = "E5:.5 F5:.5 G5:1 G5:.5 A5:.5 G5:1 | E5:.5 F5:.5 G5:1 C6:1 G5:1 | F5:.5 E5:.5 D5:1 G5:.5 F5:.5 D5:1 | E5:1 C5:1 E5:1 r:1 | E5:.5 F5:.5 G5:1 G5:.5 A5:.5 G5:1 | A5:1 C6:1 A5:1 F5:1 | G5:.5 F5:.5 D5:1 B4:.5 D5:.5 F5:1 | E5:1 C5:2 r:1"
    Ac = "C C G7 C C F G7 C"
    B = "A5:1.5 G5:.5 F5:1 A5:1 | G5:1.5 E5:.5 C5:2 | D5:.5 E5:.5 F5:1 D5:1 B4:1 | C5:1 E5:1 G5:2 | A5:1.5 C6:.5 A5:1 F5:1 | G5:1 E5:1 C6:2 | D6:.5 C6:.5 A5:1 F#5:1 A5:1 | G5:2 F5:1 D5:1"
    Bc = "F C G7 C F C D7 G7"
    s = Song(126, swing=.53, seed=18)
    pah = [(1, (0, 1, 2), .8), (3, (0, 1, 2), .85)]
    oom = [(0, 0, .8, 1), (2, 1, .8, .9)]
    dr = [(S.kick, 0, .30, 0), (S.kick, 2, .28, 0), (S.brush, 1, .7, .3), (S.brush, 3, .75, .3)] + [(S.shaker, b, .3, -.4) for b in (.5, 1.5, 2.5, 3.5)]
    s.pattern(S.guitar, "C G7 C C", 0, pah, .36, 60, -.3, .5)
    s.low("C G7 C C", 0, oom, .55)
    s.beat(4, 0, dr[:4])
    a = 16
    for t, c, lead, v in ((A, Ac, S.accordion, .44), (A, Ac, S.flute, .46), (B, Bc, S.clarinet, .48), (A, Ac, S.accordion, .44), (B, Bc, S.flute, .46), (A, Ac, S.accordion, .46)):
        s.lead(lead, t, a, v, .12, 0, .85)
        if lead is S.accordion:
            s.under(S.accordion, t, c, a, .22, -.15)
        s.pattern(S.guitar, c, a, pah, .36, 60, -.3, .5)
        if t is B:
            s.pattern(S.marimba, c, a, ARP, .26, 67, .35)
        s.low(c, a, oom, .55)
        s.beat(8, a, dr)
        a += 32
    s.lead(S.accordion, "G5:1 E5:1 G5:1 B4:1 | C5:1 r:1 C6:.5 r:1.5", a, .46, .1, 0, .8)
    s.pattern(S.guitar, "G7 C", a, pah[:1], .36, 60, -.3, .5)
    s.low("G7 C", a, oom[:1], .55)
    return s.mix(.15, 1.2)


def festival():
    """Dancing in the square: a reel at 120, so a beat is half a second (festival.gd dances to it)."""
    A = "D5:.5 E5:.5 F#5:.5 A5:.5 F#5:.5 E5:.5 D5:1 | E5:.5 F#5:.5 G5:.5 B5:.5 A5:1 F#5:1 | G5:.5 F#5:.5 E5:.5 G5:.5 F#5:.5 E5:.5 D5:.5 F#5:.5 | E5:1 C#5:1 A4:2 | D5:.5 E5:.5 F#5:.5 A5:.5 F#5:.5 E5:.5 D5:1 | B5:.5 A5:.5 G5:.5 B5:.5 A5:1 D6:1 | C#6:.5 B5:.5 A5:.5 G5:.5 F#5:.5 E5:.5 C#5:.5 E5:.5 | D5:1 F#5:1 D5:1 r:1"
    Ac = "D A G A D G A D"
    B = "B5:1 B5:.5 C#6:.5 D6:1 B5:1 | A5:1 F#5:.5 A5:.5 D5:2 | G5:.5 A5:.5 B5:.5 G5:.5 F#5:.5 G5:.5 A5:.5 F#5:.5 | E5:1 A5:1 E5:2 | B5:1 B5:.5 C#6:.5 D6:1 F#6:1 | E6:.5 D6:.5 C#6:.5 B5:.5 A5:1 F#5:1 | G5:.5 B5:.5 A5:.5 G5:.5 F#5:.5 A5:.5 G5:.5 E5:.5 | D5:1 A4:1 D5:1 r:1"
    Bc = "G D G A G A A D"
    s = Song(120, swing=.5, seed=77)
    pah = [(1, (0, 1, 2), .7), (1.5, (0, 1, 2), .35), (3, (0, 1, 2), .75), (3.5, (0, 1, 2), .35)]
    oom = [(0, 0, .8, 1), (2, 1, .8, .9)]
    dr = [(S.kick, 0, .36, 0), (S.kick, 2, .33, 0), (S.brush, 1, .8, .3), (S.brush, 3, .85, .3)] + [(S.shaker, b * .5, .34 if b % 2 else .2, -.4) for b in range(8)]
    s.beat(2, 0, dr)
    s.pattern(S.guitar, "D A", 0, pah, .36, 60, -.3, .5)
    a = 8
    for t, c, lead, v in ((A, Ac, S.flute, .48), (A, Ac, S.accordion, .44), (B, Bc, S.clarinet, .46), (A, Ac, S.flute, .5), (B, Bc, S.accordion, .44), (A, Ac, S.accordion, .46)):
        s.lead(lead, t, a, v, .12, 0, .8)
        if lead is S.accordion:
            s.under(S.accordion, t, c, a, .22, -.15)
        if t is B:
            s.pattern(S.marimba, c, a, ARP, .24, 67, .35)
        s.pattern(S.guitar, c, a, pah, .36, 60, -.3, .5)
        s.low(c, a, oom, .56)
        s.beat(8, a, dr)
        a += 32
    return s.mix(.15, 1.2)


def village():
    """Willowmere village: a stroll round the square, whistled, with a squeezebox by the fountain."""
    A = "B4:1 D5:1 D5:.5 E5:.5 D5:1 | B4:1 G4:1 A4:2 | C5:1 E5:1 E5:.5 F#5:.5 E5:1 | D5:3 B4:1 | G5:1 F#5:.5 E5:.5 D5:1 B4:1 | C5:1 E5:1 D5:1 B4:1 | A4:1 B4:.5 C5:.5 B4:1 A4:1 | G4:3 r:1"
    Ac = "G Em C G G C D7 G"
    B_ = "E5:1.5 F#5:.5 G5:1 E5:1 | D5:1 B4:1 G4:2 | E5:1.5 F#5:.5 G5:1 B5:1 | A5:3 r:1 | G5:1 E5:.5 C5:.5 E5:1 G5:1 | F#5:1 D5:.5 B4:.5 D5:2 | C5:1 E5:1 D5:1 C5:1 | B4:1 A4:1 D5:2"
    Bc = "C G C D7 C Bm7 Am7 D7"
    s = Song(104, swing=.58, seed=41)
    pah = [(1, (0, 1, 2), .7), (3, (0, 1, 2), .75)]
    oom = [(0, 0, .9, 1), (2, 1, .9, .85)]
    dr = [(S.brush, 1, .45, .3), (S.brush, 3, .5, .3), (S.shaker, .5, .16, -.4), (S.shaker, 2.5, .16, -.4)]
    s.pattern(S.guitar, "G D7", 0, pah, .34, 60, -.3, .5)
    s.low("G D7", 0, oom, .46)
    a = 8
    for t, c, lead, v in ((A, Ac, S.clarinet, .46), (A, Ac, S.accordion, .38), (B_, Bc, S.flute, .44), (A, Ac, S.clarinet, .44), (B_, Bc, S.accordion, .38), (A, Ac, S.flute, .44)):
        s.lead(lead, t, a, v, .12, 0, .88)
        s.pattern(S.guitar, c, a, pah, .34, 60, -.3, .5)
        if t is B_:
            s.pattern(S.marimba, c, a, ARP, .2, 67, .35)
            s.pad(S.strings, c, a, .2)
        s.low(c, a, oom, .48)
        s.beat(8, a, dr)
        a += 32
    s.lead(S.musicbox, "G5:1 D5:1 B4:1 D5:1 | G5:4", a, .34, .1)
    s.pattern(S.guitar, "D7 G", a, pah[:1], .34, 60, -.3, .5)
    s.low("D7 G", a, oom[:1], .48)
    return s.mix(.18, 1.4, -21)


def inn():
    """An evening at the Brambly Inn: a jig, with everybody's boots going."""
    A = "D5:.5 E5:.5 F#5:.5 A5:1 F#5:.5 | E5:.5 F#5:.5 G5:.5 B5:1 G5:.5 | F#5:.5 E5:.5 D5:.5 F#5:1 A5:.5 | E5:1.5 E5:1 r:.5 | D5:.5 E5:.5 F#5:.5 A5:1 F#5:.5 | G5:.5 A5:.5 B5:.5 A5:1 F#5:.5 | G5:.5 F#5:.5 E5:.5 C#5:.5 D5:.5 E5:.5 | D5:1.5 D5:1 r:.5"
    Ac = "D G D A7 D G A7 D"
    B_ = "B5:1 G5:.5 B5:1 G5:.5 | A5:1 F#5:.5 D5:1.5 | G5:1 E5:.5 G5:1 E5:.5 | A5:1.5 C#5:1.5 | B5:1 G5:.5 B5:1 D6:.5 | A5:1 F#5:.5 A5:1.5 | G5:.5 F#5:.5 E5:.5 A5:.5 G5:.5 E5:.5 | D5:1.5 D5:1.5"
    Bc = "G D Em A7 G D A7 D"
    s = Song(168, 3, seed=42)
    pah = [(1, (0, 1, 2), .7), (2.5, (0, 1, 2), .7)]
    oom = [(0, 0, .7, 1), (1.5, 1, .7, .85)]
    dr = [(S.kick, 0, .3, 0), (S.kick, 1.5, .24, 0), (S.brush, 1, .4, .3), (S.brush, 2.5, .45, .3)]
    s.pattern(S.guitar, "D A7 D A7", 0, pah, .34, 60, -.3, .4)
    s.low("D A7 D A7", 0, oom, .5)
    s.beat(4, 0, dr)
    a = 12
    for k, (t, c, lead, v) in enumerate(((A, Ac, S.accordion, .42), (A, Ac, S.flute, .44), (B_, Bc, S.accordion, .42), (B_, Bc, S.clarinet, .44)) * 2 + ((A, Ac, S.accordion, .44),)):
        s.lead(lead, t, a, v, .12, 0, .8)
        if k > 3 and lead is S.accordion:
            s.lead(S.flute, t, a, .2, -.2, 0, .8)
        s.pattern(S.guitar, c, a, pah, .34, 60, -.3, .4)
        s.low(c, a, oom, .52)
        s.beat(8, a, dr)
        a += 24
    s.lead(S.accordion, "A5:1 C#5:.5 E5:1 A4:.5 | D5:3", a, .44, .1, 0, .8)
    s.pattern(S.guitar, "A7 D", a, pah[:1], .34, 60, -.3, .4)
    s.low("A7 D", a, oom[:1], .52)
    return s.mix(.16, 1.2, -21)


def pumpkin():
    """Pumpkin Night: a tiptoeing waltz that is only pretending to be frightening."""
    A_ = "A4:1 C5:1 E5:1 | D#5:1 E5:2 | F5:1 E5:1 D5:1 | E5:3 | D5:1 F5:1 A5:1 | G#5:1 A5:2 | B4:1 D5:1 C5:.5 B4:.5 | A4:2 r:1"
    Ac = "Am E7 Dm Am Dm Am E7 Am"
    B_ = "C5:1 E5:1 G5:1 | C6:2 B5:1 | A5:1 F5:1 C5:1 | F5:3 | D5:1 F5:1 A5:1 | C6:1 A5:1 E5:1 | B4:1 D5:1 G#5:1 | B5:2 r:1"
    Bc = "C C F F Dm Am E7 E7"
    s = Song(116, 3, seed=31)
    oom = [(0, 0, .8, 1)]
    tip = [(S.block, 1, .22, .3), (S.block, 2, .16, -.3)]
    s.low("Am E7 Am E7", 0, oom, .5)
    s.pattern(S.marimba, "Am E7 Am E7", 0, WALTZ, .30, 57, -.2, .4)
    a = 12
    for k, (lead, v) in enumerate(((S.clarinet, .46), (S.musicbox, .42), (S.accordion, .34))):
        s.lead(lead, A_, a, v, .15, legato=.72)
        s.pattern(S.marimba, Ac, a, WALTZ, .30, 57, -.25, .4)
        s.low(Ac, a, oom, .5)
        if k:
            s.beat(8, a, tip)
        a += 24
        if k < 2:
            s.lead(S.flute if k == 0 else S.clarinet, B_, a, .42, -.1)
            s.pattern(S.guitar, Bc, a, ROLL3, .32, 57, .3, 1.2)
            s.low(Bc, a, oom, .5)
            s.beat(8, a, tip)
            a += 24
    s.lead(S.clarinet, A_, a, .46, .15, legato=.72)
    s.under(S.musicbox, A_, Ac, a, .24, -.3)
    s.pattern(S.marimba, Ac, a, WALTZ, .30, 57, -.25, .4)
    s.low(Ac, a, oom, .5)
    s.beat(8, a, tip)
    a += 24
    s.lead(S.musicbox, "E5:1 G#5:1 B5:1 | A5:3", a, .36, 0)
    s.pattern(S.marimba, "E7 Am", a, [(0, (0, 1, 2), 1)], .3, 57, -.2, 1.5)
    return s.mix(.22, 1.8, -22)


def cove():
    """Shell Cove: an easy sway with a ukulele's lilt, for walking along the edge of the water."""
    A = "A4:1 C5:.5 D5:.5 F5:1.5 D5:.5 | C5:1 A4:.5 C5:.5 D5:2 | Bb4:1 D5:.5 F5:.5 A5:1.5 G5:.5 | G5:3 r:1 | A5:1 G5:.5 F5:.5 D5:1.5 F5:.5 | C5:1 D5:.5 F5:.5 A4:2 | Bb4:1 A4:.5 G4:.5 C5:1 E5:1 | F5:3 r:1"
    Ac = "F Dm Bbmaj7 C F Am7 Gm7 F"
    B_ = "D5:1.5 E5:.5 F5:1 A5:1 | G5:1 E5:1 C5:2 | D5:1.5 E5:.5 F5:1 C6:1 | Bb5:1 A5:1 G5:2 | A5:1.5 F5:.5 D5:1 F5:1 | E5:1 C5:1 G5:2 | F5:1 D5:1 Bb4:1 D5:1 | C5:3 r:1"
    Bc = "Dm Am7 Bbmaj7 C Dm Am7 Gm7 C7"
    s = Song(92, swing=.56, seed=51)
    sway = [(0, (0, 1, 2), .6), (1.5, (0, 1, 2), .8), (2.5, (0, 1, 2), .6), (3.5, (0, 1, 2), .7)]
    oom = [(0, 0, 1.3, 1), (2.5, 1, 1.2, .8)]
    dr = [(S.shaker, 0, .14, -.4), (S.shaker, 1, .20, -.4), (S.shaker, 2, .14, -.4), (S.shaker, 3, .20, -.4), (S.block, 1.5, .14, .4), (S.block, 3, .11, .4)]
    s.pattern(S.guitar, "F Dm Bbmaj7 C7", 0, sway, .34, 62, -.25, .5)
    s.low("F Dm Bbmaj7 C7", 0, oom, .42)
    a = 16
    for k, (t, c, lead, v) in enumerate(((A, Ac, S.flute, .44), (A, Ac, S.marimba, .46), (B_, Bc, S.clarinet, .42), (A, Ac, S.flute, .44), (B_, Bc, S.accordion, .34), (A, Ac, S.clarinet, .44))):
        s.lead(lead, t, a, v, .12, 0, .92)
        s.pattern(S.guitar, c, a, sway, .34, 62, -.25, .5)
        if t is B_:
            s.pad(S.strings, c, a, .22)
            s.pattern(S.marimba, c, a, ARP, .16, 65, .4)
        s.low(c, a, oom, .44)
        if k:
            s.beat(8, a, dr)
        a += 32
    s.lead(S.musicbox, "C5:1 F5:1 A5:1 C6:1 | F5:4", a, .32, .1)
    s.pattern(S.guitar, "Bbmaj7 F", a, sway[:1], .34, 62, -.25, 1.5)
    s.low("Bbmaj7 F", a, oom[:1], .44)
    return s.mix(.24, 2.0, -22)


def mine():
    """Down the old mine: slow drops of bells in a big dark room, and something glittering."""
    A = "E5:2 B5:1 A5:1 | F#5:3 r:1 | G5:2 D5:1 E5:1 | B4:3 r:1 | C5:1 E5:1 G5:1 B5:1 | A5:3 F#5:1 | G5:1 F#5:1 E5:1 D5:1 | E5:3 r:1"
    Ac = "Em9 Bm7 Cmaj7 G Am7 D Cmaj7 Em"
    B_ = "G5:2 B5:2 | A5:1 F#5:1 D5:2 | E5:2 G5:2 | F#5:3 r:1 | C5:1 E5:1 A5:2 | B5:1 A5:1 F#5:2 | E5:2 D5:1 B4:1 | E5:3 r:1"
    Bc = "Cmaj9 D Em7 Bm7 Am7 D Cmaj7 Em"
    s = Song(66, seed=52)
    drip = [(0, (0,), .9), (1, (2,), .55), (1.5, (1,), .6), (2.5, (2,), .6), (3.5, (1,), .45)]
    slow = [(0, 0, 3.4, 1)]
    s.pattern(S.marimba, "Em9 Cmaj7", 0, drip, .24, 64, -.35, 1.2)
    s.pad(S.strings, "Em9 Cmaj7", 0, .22)
    s.low("Em9 Cmaj7", 0, slow, .34)
    a = 8
    for k, (t, c, lead, v) in enumerate(((A, Ac, S.musicbox, .40), (B_, Bc, S.flute, .36), (A, Ac, S.clarinet, .34), (A, Ac, S.musicbox, .40))):
        s.lead(lead, t, a, v, .1)
        s.pattern(S.marimba, c, a, drip, .22, 64, -.35, 1.2)
        s.pad(S.strings, c, a, .26)
        s.low(c, a, slow, .36)
        if k >= 2:
            s.under(S.musicbox, t, c, a, .12, .4)
        a += 32
    s.lead(S.musicbox, "B5:2 G5:2 | E5:4", a, .34, .1)
    s.pad(S.strings, "Cmaj7 Em", a, .22)
    return s.mix(.42, 3.4, -23)


SONGS = dict(festival=festival, cove=cove, mine=mine, title=title, spring=spring, summer=summer, autumn=autumn, winter=winter, evening=evening, rain=rainy, home=home, fair=fair, pumpkin=pumpkin, village=village, inn=inn)


# ================================================================ little flourishes
def jingle(notes, inst, spb=.12, wet=.2, v=.6, level=-20):
    s = Song(60 / spb, seed=3)
    for b, m, d in notes:
        s.play(inst, midi(m), b, d, v, 0, 1, .002)
    x = s.mix(wet, 1.2, level)
    return x


def _cheers():
    """A birthday song of our own: once round the cake, and everybody in on the last line."""
    t = "G4:1 C5:1 E5:1 | G5:2 E5:1 | F5:1 D5:1 F5:1 | E5:3 | A5:1 A5:1 G5:.5 F5:.5 | G5:1 E5:1 C5:1 | D5:1 E5:1 D5:1 | C5:3"
    c = "C C G7 C F C G7 C"
    s = Song(152, 3, seed=6)
    s.lead(S.accordion, t, 0, .44, .1, 0, .85)
    s.lead(S.musicbox, t, 0, .26, -.2, 12, .9)
    s.pattern(S.guitar, c, 0, WALTZ, .36, 60, -.3, .5)
    s.low(c, 0, [(0, 0, .8, 1)], .5)
    for i, m in enumerate(("C6", "E6", "G6")):
        s.play(S.bell, midi(m), 21 + i * .5, 3, .2, .2 - .2 * i, 1, .002)
    return s.mix(.2, 1.4, -20)


JINGLES = dict(
    cheers=lambda: _cheers(),
    level=lambda: _level(),
    morning=lambda: jingle([(0, "D5", 2), (2, "B4", 1), (3, "D5", 1), (4, "G5", 6), (4.1, "B4", 6), (4.2, "D5", 6)], S.kalimba, .17),
    sleep=lambda: jingle([(0, "G5", 3), (3, "E5", 3), (6, "D5", 3), (9, "B4", 8), (9.2, "G4", 8)], S.musicbox, .20, .35, .5, -23),
    built=lambda: jingle([(0, "C5", 1), (1, "E5", 1), (2, "G5", 1), (3, "C6", 5), (3, "E5", 5), (3, "G5", 5)], S.marimba, .11),
    letter=lambda: jingle([(0, "E5", 1), (1, "A5", 1), (2, "C#6", 4)], S.kalimba, .09, .2, .5, -22),
    friend=lambda: jingle([(0, "G5", 1), (1, "B5", 1), (2, "D6", 3)], S.musicbox, .10, .25, .5, -23),
)


def _level():
    s = Song(500, seed=3)
    for b, m, d in [(0, "G4", 1), (1, "B4", 1), (2, "D5", 1), (3, "G5", 7), (3, "B4", 7), (3, "D5", 7)]:
        s.play(S.marimba, midi(m), b, d, .7, -.1, 1, .002)
        s.play(S.musicbox, midi(m) + 12, b, d, .3, .2, 1, .002)
    for i, m in enumerate(("D6", "G6", "B6")):
        s.play(S.bell, midi(m), 5 + i, 4, .16, .3 - .2 * i, 1, .002)
    return s.mix(.28, 1.5, -20)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k in sys.argv[2:] or list(SONGS) + list(JINGLES):
        x = (SONGS.get(k) or JINGLES[k])()
        song = k in SONGS
        S.write(os.path.join(out, ("music_%s.ogg" if song else "%s.ogg") % k), x, q=3 if song else 4)
        print("%-9s %5.1fs  loud %.1f  peak %.2f" % (k, len(x) / SR, S.loud(x), np.abs(x).max()), flush=True)
