"""Writes table.sfx.json, the project of every sound of the table, with sfx-skill's building blocks
(https://github.com/owoevan-dev/sfx-skill, MIT). See ../README.md.

    python build.py PATH/TO/sound-effects/scripts
"""
import sys

sys.path.insert(0, sys.argv[1])
from sfxkit import *  # noqa: E402, F403

E, D = 'fsd50k-eval', 'fsd50k-dev'

# ---- The palette ----
# Cards, wood, cloth, fire and water are recordings. Melodies are played on one vibraphone, in the notes A C D E G,
# so that no sound clashes with the music, which stays in A minor and C major.

VIBES = {57: '116352', 60: '116355', 64: '116359', 69: '116364', 72: '116367', 76: '116371', 81: '116376'}
A3, C4, D4, E4, G4, A4, C5, D5, E5, G5, A5, C6, D6, E6 = 57, 60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86, 88


def vibe(start, note, length, gain=0.0, filt=None, pan=None, tremolo=None):
    """A note of the vibraphone, damped after `length`. The instrument is tuned 12 cents high."""
    base = min(VIBES, key=lambda n: abs(n - note))
    return rec(D, VIBES[base], start, length, cents=(note - base) * 100 - 12, gain=gain, filt=filt, pan=pan, tremolo=tremolo,
               env=[[0, 1], [length * 0.25, 0.85, 'cos'], [length, 0]])


def bell(start, note, length, gain=0.0, pan=None):
    """A crystal bell. As recorded it sounds D sharp 4."""
    return rec(D, '326368', start, length, offset=0.33, cents=(note - 63) * 100 - 3, gain=gain, pan=pan,
               env=[[0, 1], [length * 0.3, 0.8, 'cos'], [length, 0]])


def glitter(start, length, gain=0.0, up=True, low=2500, pan=None):
    """A tree of tiny bells, stroked from low to high, or down."""
    env = swell(length, 0.8) if up else [[0, 0], [0.02, 1], [length * 0.5, 0.7, 'cos'], [length, 0]]
    return rec(E, '145578', start, length, offset=19.75 - 0.4 - length if up else 0.4, gain=gain, env=env, filt=hp(low), reverse=up, pan=pan)


def turned(takes, by):
    """The same takes, but another one first, so that two layers of a variant do not play the same one."""
    return takes[by:] + takes[:by]


# Single cards that are flipped, that slide on each other, and that run off a thumb.
FLIP = [take('319154', at, gain=g) for at, g in
        [(7.566, 0), (2.156, 2.6), (11.241, 0.4), (9.492, 4.3), (12.893, 1), (0.525, 7), (16.544, 8.6), (3.791, 9)]]
RUB = [take('319154', at, gain=g) for at, g in [(11.63, 19), (7.97, 21), (14.76, 20), (2.49, 23)]]
TICK = [take('202544', at, gain=g) for at, g in [(7.701, 1.8), (8.85, 0.9), (8.141, 4), (9.106, 5.4), (8.572, 6.9), (7.858, 7.7)]]
KNOCK = [take('148951', at, gain=g) for at, g in [(1.181, 0), (0.507, 2.6), (0.844, 3.4), (1.014, 3.7), (0.168, 4.1), (0.666, 5), (0.322, 6.3)]]
STRIKE = [take('415155', at, gain=g) for at, g in [(10.74, 0), (0.715, 3), (6.01, 3), (16.705, 0)]]
SWING = [take('263595', at, gain=g) for at, g in [(1.05, 0), (0.51, 2), (1.49, 1), (0.0, 2)]]
DROP = [take('387904', at) for at in (0.070, 2.066, 3.488)]
PAPER = hp(260)

DRY = {'style': False}
sounds = []


def add(sid, category, trim, notes, layers, **extra):
    """`trim`: how loud it is against -20 LUFS."""
    sounds.append(sound(sid, category, notes, layers, trim_db=trim - 2, **extra))


# ---- Cards ----

add('draw', 'foley', -11, 'A card slides off the deck and snaps free.', [
    rec(D, RUB, 0.0, 0.24, env=clip(0.24, 0.03, 0.09), filt=hp(500)),
    rec(E, TICK, 0.15, 0.06, gain=-9, filt=PAPER, cents=200),
], variants=6, vary={'pitch_cents': 60, 'time_pct': 6, 'gain_db': 1})

add('slide', 'foley', -11, 'A card is pushed over the cloth.', [
    rec(D, turned(RUB, 1), 0.0, 0.34, env=clip(0.34, 0.06, 0.16), filt=hp(350), cents=-250),
    rec(E, '347546', 0.0, 0.26, offset=0.03, gain=-13, filt=hp(300), env=clip(0.26, 0.02, 0.15)),
], variants=4, vary={'pitch_cents': 70, 'gain_db': 1})

add('place', 'foley', -7, 'A card is put down on velvet with a table under it.', [
    rec(D, FLIP, 0.0, 0.10, env=clip(0.10, 0.001, 0.06), filt=hp(300), gain=4),
    rec(E, '389999', 0.004, 0.17, offset=0.872, gain=-5, filt=lp(1100), env=clip(0.17, 0.002, 0.13)),
    thump(0.003, 150, 78, 0.10, gain=-14),
], variants=8, vary={'pitch_cents': 45, 'gain_db': 1})

add('tap', 'foley', -13, 'A card is turned on its place: its corner lifts and is set down.', [
    rec(E, TICK, 0.0, 0.05, gain=-6, filt=PAPER, cents=150),
    rec(D, turned(RUB, 2), 0.01, 0.11, gain=-8, env=clip(0.11, 0.02, 0.05), filt=hp(700)),
    rec(E, turned(TICK, 3), 0.085, 0.07, filt=PAPER, cents=-120),
], variants=6, vary={'pitch_cents': 60, 'time_pct': 8, 'gain_db': 1})

add('untap', 'foley', -14, 'A card is turned back, lighter and higher than when it was tapped.', [
    rec(E, turned(TICK, 1), 0.0, 0.05, filt=hp(400), cents=250),
    rec(D, turned(RUB, 1), 0.01, 0.09, gain=-9, env=clip(0.09, 0.02, 0.05), filt=hp(900)),
    rec(E, turned(TICK, 4), 0.065, 0.06, gain=-4, filt=hp(400), cents=480),
], variants=6, vary={'pitch_cents': 60, 'time_pct': 8, 'gain_db': 1})

add('shuffle', 'foley', -8, 'Two halves run into each other, fall flat, and the deck is knocked straight.', [
    rec(E, [take('96131', 0.0), take('202544', 2.94, gain=2), take('202544', 0.62)], 0.0, 0.66, env=clip(0.66, 0.02, 0.10), filt=PAPER),
    rec(E, [take('96131', 1.36, gain=6), take('202544', 8.36), take('202544', 6.14, gain=3)], 0.72, 0.42, env=clip(0.42, 0.05, 0.10), filt=PAPER),
    rec(E, '350879', 1.22, 0.24, offset=0.03, gain=-2, filt=hp(160)),
    rec(D, KNOCK, 1.27, 0.06, gain=-12, cents=-500, filt=lp(1500)),
    rec(D, turned(KNOCK, 2), 1.39, 0.06, gain=-9, cents=-650, filt=lp(1500)),
], variants=3, vary={'pitch_cents': 40, 'gain_db': 1})

add('discard', 'foley', -8, 'A card is thrown on the pile.', [
    rec(E, '347546', 0.0, 0.22, offset=0.03, gain=-10, filt=hp(400), env=clip(0.22, 0.03, 0.12)),
    rec(D, turned(FLIP, 3), 0.11, 0.12, env=clip(0.12, 0.001, 0.08), filt=hp(140), cents=-300),
    rec(D, '405320', 0.12, 0.20, offset=0.10, gain=-9, filt=hp(500), env=clip(0.20, 0.01, 0.12)),
], variants=4, vary={'pitch_cents': 60, 'gain_db': 1})

add('flip', 'foley', -7, 'A card is turned over and shows its other face.', [
    rec(D, FLIP, 0.0, 0.09, env=clip(0.09, 0.001, 0.05), filt=PAPER, cents=200, gain=-4),
    rec(E, '347546', 0.03, 0.22, offset=0.03, gain=-12, filt=hp(500), env=clip(0.22, 0.05, 0.1)),
    rec(D, turned(FLIP, 4), 0.19, 0.10, env=clip(0.10, 0.001, 0.06), filt=hp(140)),
    vibe(0.2, G5, 0.7, gain=-15),
], variants=4, vary={'pitch_cents': 15, 'gain_db': 1})

add('token', 'foley', -7, 'A counter of wood and metal is set on the table and glows for a moment.', [
    rec(D, KNOCK, 0.0, 0.07, cents=350, gain=-2),
    rec(D, '235482', 0.0, 0.30, offset=0.396, cents=-350, gain=-13),
    thump(0.002, 170, 90, 0.09, gain=-14),
    vibe(0.05, E5, 0.8, gain=-13),
    vibe(0.12, A5, 0.8, gain=-15),
], variants=4, vary={'pitch_cents': 12, 'gain_db': 1})

add('counters', 'foley', -9, 'Small beads are put on a card.', [
    rec(D, KNOCK, 0.0, 0.05, cents=1500, gain=-2),
    rec(D, turned(KNOCK, 2), 0.075, 0.05, cents=1750, gain=-4),
    rec(D, turned(KNOCK, 4), 0.135, 0.06, cents=1950),
    vibe(0.13, C6, 0.5, gain=-14),
], variants=5, vary={'pitch_cents': 15, 'time_pct': 10, 'gain_db': 1})

add('coin', 'foley', -6, 'A coin is flicked, spins in the air and falls on wood.', [
    rec(D, '235482', 0.0, 0.16, offset=0.396, cents=500, gain=-8, env=clip(0.16, 0.001, 0.1)),
    fm(0.01, 0.72, [[0, 3300], [0.36, 3420], [0.72, 3300]], ratio=2.76, index=0.7, env=[[0, 0.5], [0.36, 0.25], [0.72, 0.6]], gain=-33)
    | {'tremolo': {'rate_hz': 21, 'depth': 0.9}},
    rec(D, '235482', 0.72, 0.8, offset=0.396, filt=hp(220)),
], variants=3, vary={'pitch_cents': 40, 'time_pct': 8})

add('dice', 'impact', -9, 'A die knocks on the table.', [
    rec(D, KNOCK, 0.0, 0.05, cents=700),
    rec(D, FLIP, 0.0, 0.03, gain=-12, filt=hp(1500)),
    thump(0.001, 260, 150, 0.05, gain=-14),
], variants=7, vary={'pitch_cents': 80, 'gain_db': 1.5})

# ---- Spells ----

add('cast', 'magic', -4, 'A spell without a colour, or with several: a struck bowl and a breath of air.', [
    rec(E, '170671', 0.04, 1.5, cents=59, gain=-4, env=[[0, 1], [0.3, 0.7, 'cos'], [1.5, 0]], filt=hp(200)),
    glitter(0.0, 0.45, gain=-6),
    vibe(0.10, A4, 1.2, gain=-7),
    vibe(0.18, E5, 1.2, gain=-8),
    whoosh(0.0, 0.5, 300, 1700, gain=-10),
], variants=1)

add('cast_w', 'magic', -4, 'White: small bells run up into a clear chord.', [
    glitter(0.0, 0.42, gain=-1),
    vibe(0.04, C5, 1.3, gain=-5),
    vibe(0.11, E5, 1.3, gain=-5),
    vibe(0.18, G5, 1.4, gain=-5),
    vibe(0.27, C6, 1.4, gain=-7),
    bell(0.27, C6, 1.3, gain=-13),
    noise(0.0, 0.9, 'pink', env=swell(0.9, 0.4), filt=hp(5000), gain=-27),
], variants=1)

add('cast_u', 'magic', -4, 'Blue: something falls into deep water, and the notes shiver like it.', [
    rec(E, DROP, 0.0, 0.45, gain=-3, cents=-200),
    rec(D, '164594', 0.05, 0.55, offset=0.09, gain=-8, cents=-700, env=clip(0.55, 0.01, 0.3)),
    {'source': {'type': 'drops', 'rate': 260, 'r_min_mm': 2, 'r_max_mm': 9, 'size_slope': 2, 'depth': 4}, 'start': 0.12, 'length': 0.9,
     'env': [[0, 0], [0.1, 1, 'cos'], [0.9, 0]], 'gain_db': -8},
    vibe(0.06, D5, 1.4, gain=-6, tremolo={'rate_hz': 6.5, 'depth': 0.5}),
    vibe(0.16, A4, 1.5, gain=-6, tremolo={'rate_hz': 5.6, 'depth': 0.5}),
    vibe(0.28, E5, 1.4, gain=-9, tremolo={'rate_hz': 7.1, 'depth': 0.5}),
], variants=2, vary={'pitch_cents': 8, 'gain_db': 1})

add('cast_b', 'magic', -3, 'Black: something large breathes in under the table, and a gong answers.', [
    rec(D, '253945', 0.0, 1.1, offset=1.4, cents=-1100, gain=-3, env=swell(1.1, 0.35), filt=lp(1800)),
    rec(E, '245879', 0.0, 0.32, offset=15.2, reverse=True, cents=-900, gain=-4, env=swell(0.32, 0.9)),
    rec(E, '245879', 0.26, 1.7, offset=12.05, cents=-897, gain=0, env=[[0, 0], [0.01, 1], [0.4, 0.7, 'cos'], [1.7, 0]]),
    tone(0.2, 1.3, 55, env=[[0, 0], [0.08, 1, 'cos'], [1.3, 0]], gain=-18, tremolo={'rate_hz': 34, 'depth': 0.5}),
    vibe(0.28, A3, 1.6, gain=-6),
], variants=1)

add('cast_r', 'magic', -3, 'Red: a match as large as a door is struck and the flame flares up.', [
    rec(E, STRIKE, 0.0, 0.45, cents=-350, gain=4, env=clip(0.45, 0.001, 0.25)),
    rec(D, '33943', 0.05, 1.0, offset=3.05, gain=1, cents=150, env=[[0, 0], [0.14, 1], [0.35, 0.7, 'cos'], [1.0, 0]], filt=hp(150)),
    thump(0.03, 130, 44, 0.38, gain=-11),
    rec(D, [take('164471', at) for at in (4.3, 7.4, 1.9)], 0.2, 0.9, gain=-4, env=clip(0.9, 0.02, 0.6), filt=hp(900)),
], variants=4, vary={'pitch_cents': 50, 'gain_db': 1})

add('cast_g', 'magic', -4, 'Green: hollow wood is struck from low to high, with leaves around it.', [
    modal(0.02, 0.6, 220.0, 16, modes=4, hardness=0.5, gain=-3, ratios=[1, 3.98, 9.2, 15]),
    modal(0.10, 0.6, 261.6, 16, modes=4, hardness=0.5, gain=-4, ratios=[1, 3.98, 9.2, 15]),
    modal(0.18, 0.6, 329.6, 16, modes=4, hardness=0.5, gain=-4, ratios=[1, 3.98, 9.2, 15]),
    modal(0.27, 0.8, 440.0, 18, modes=4, hardness=0.55, gain=-3, ratios=[1, 3.98, 9.2, 15]),
    rec(D, KNOCK, 0.02, 0.07, cents=-500, gain=-6),
    rec(D, turned(KNOCK, 3), 0.27, 0.07, cents=-100, gain=-8),
    rec(D, '405320', 0.0, 0.8, offset=0.95, cents=-150, gain=0, env=swell(0.8, 0.45), filt=bp(3200, 0.6)),
    thump(0.02, 110, 62, 0.3, gain=-13),
], variants=2, vary={'pitch_cents': 10, 'gain_db': 1})

add('ability', 'magic', -10, 'A card does something: two soft notes.', [
    vibe(0.0, A4, 0.6, gain=-4),
    vibe(0.08, D5, 0.8, gain=-3),
    rec(D, KNOCK, 0.0, 0.04, cents=900, gain=-18),
], variants=1)

add('trigger', 'magic', -12, 'Something happens by itself: one high note with a spark.', [
    vibe(0.0, A5, 0.7, gain=-3),
    vibe(0.05, E6, 0.5, gain=-11),
    glitter(0.0, 0.25, gain=-13, up=False, low=4000),
], variants=1)

add('counter', 'magic', -3, 'A spell is stopped: it is sucked in, breaks off and falls.', [
    rec(E, '145578', 0.0, 0.26, offset=19.09, reverse=True, gain=-2, env=swell(0.26, 0.93), filt=hp(1500)),
    rec(E, '343098', 0.24, 0.2, offset=0.23, cents=-500, gain=-4, filt=hp(200), env=clip(0.2, 0.001, 0.15)),
    glitter(0.25, 0.8, gain=-4, up=False, low=1500),
    thump(0.25, 170, 50, 0.3, gain=-7),
    vibe(0.26, E5, 0.5, gain=-9),
    vibe(0.36, C5, 0.5, gain=-8),
    vibe(0.47, A4, 1.0, gain=-7),
], variants=1, peak_at=0.26)

add('heal', 'magic', -5, 'Life comes back: a warm chord that opens upward.', [
    vibe(0.0, C5, 1.2, gain=-3),
    vibe(0.10, E5, 1.2, gain=-3),
    vibe(0.20, G5, 1.4, gain=-3),
    bell(0.20, G4, 1.4, gain=-15),
    noise(0.0, 1.0, 'pink', env=swell(1.0, 0.45), filt=bp(6500, 0.7), gain=-20),
], variants=1)

add('loss', 'magic', -6, 'Life goes without a blow: a heartbeat and two notes down.', [
    thump(0.0, 95, 52, 0.18, gain=-2),
    thump(0.17, 85, 48, 0.22, gain=-5),
    vibe(0.0, E4, 0.7, gain=-5, filt=lp(1600)),
    vibe(0.15, C4, 1.1, gain=-4, filt=lp(1600)),
], variants=1)

# ---- Blows ----

add('hit', 'impact', 0, 'A creature is struck.', [
    rec(D, [take('187136', 0.352), take('187136', 0.672, gain=4.8), take('171505', 0.0), take('187136', 0.36, gain=1)], 0.0, 0.26,
        env=clip(0.26, 0.001, 0.18)),
    rec(D, '171505', 0.0, 0.17, gain=-6, cents=200),
    crack(0.0, gain=-14, cutoff=1800, length=0.012),
    thump(0.003, 170, 60, 0.2, gain=-7),
], chain={'saturation': {'drive': 0.25, 'mix': 0.5}}, variants=5, vary={'pitch_cents': 90, 'gain_db': 1.5})

add('big_hit', 'impact', 8, 'A player is struck hard: the table shakes.', [
    rec(D, '187136', 0.0, 0.32, offset=0.352, cents=-350, env=clip(0.32, 0.001, 0.2)),
    rec(D, '24831', 0.0, 1.5, offset=15.2, cents=-800, gain=-1, env=[[0, 1], [0.3, 0.75, 'cos'], [1.5, 0]]),
    rec(D, '74892', 0.02, 1.5, offset=1.49, cents=-200, gain=-5, filt=lp(420), env=[[0, 0], [0.02, 1], [0.5, 0.6, 'cos'], [1.5, 0]]),
    thump(0.0, 140, 38, 0.6, gain=-4),
    crack(0.0, gain=-9, cutoff=1500, length=0.02),
], chain={'saturation': {'drive': 0.35, 'mix': 0.6}}, variants=3, vary={'pitch_cents': 60, 'gain_db': 1})

add('burn', 'impact', 0, 'A spell or an ability strikes: a short flame with weight.', [
    rec(E, turned(STRIKE, 2), 0.0, 0.3, cents=-500, gain=3, env=clip(0.3, 0.001, 0.2)),
    rec(D, '33943', 0.0, 0.5, offset=3.3, gain=0, env=[[0, 0], [0.03, 1], [0.12, 0.7, 'cos'], [0.5, 0]], filt=hp(130)),
    thump(0.0, 160, 48, 0.28, gain=-9),
], variants=4, vary={'pitch_cents': 70, 'gain_db': 1})

add('destroy', 'impact', -3, 'A card is torn, and what is left of it crumbles.', [
    rec(E, [take('343098', 0.17), take('343098', 0.22, gain=0.5), take('343098', 0.14)], 0.0, 0.38, cents=-250, gain=3, filt=hp(230), env=clip(0.38, 0.004, 0.12)),
    rec(D, [take('405320', 0.10), take('405320', 0.98), take('405320', 0.62)], 0.22, 0.6, gain=-1, cents=-300, env=clip(0.6, 0.03, 0.45), filt=hp(250)),
    thump(0.02, 120, 45, 0.35, gain=-13),
], variants=3, vary={'pitch_cents': 80, 'gain_db': 1})

add('exile', 'magic', -6, 'A card leaves this world: it is lifted, glitters and is gone.', [
    rec(E, '347546', 0.0, 0.32, offset=0.03, cents=-400, gain=-8, filt=hp(200)),
    glitter(0.05, 0.75, gain=-5),
    vibe(0.0, E5, 0.6, gain=-10),
    vibe(0.18, A5, 0.6, gain=-10),
    vibe(0.36, E6, 0.9, gain=-11),
], variants=1)

add('attack', 'impact', 1, 'The attack begins: blades leave their sheaths over two beats of a war drum.', [
    rec(D, '24831', 0.0, 0.8, offset=10.45, cents=-900, gain=4, env=[[0, 1], [0.12, 0.8, 'cos'], [0.8, 0]]),
    rec(D, '24831', 0.21, 1.1, offset=15.2, cents=-900, gain=0, env=[[0, 1], [0.2, 0.8, 'cos'], [1.1, 0]]),
    rec(E, SWING, 0.02, 0.24, gain=-6, env=clip(0.24, 0.01, 0.08), filt=hp(180)),
    rec(E, turned(SWING, 2), 0.23, 0.26, gain=-4, cents=200, env=clip(0.26, 0.01, 0.08), filt=hp(180)),
    thump(0.21, 105, 50, 0.4, gain=-4),
], variants=3, vary={'pitch_cents': 40, 'gain_db': 1})

add('block', 'impact', -3, 'Blockers stand in the way: wood on wood, and a foot is planted.', [
    rec(D, KNOCK, 0.0, 0.14, cents=-1200, gain=0),
    rec(D, turned(KNOCK, 3), 0.09, 0.14, cents=-1400, gain=-1),
    rec(D, '187136', 0.09, 0.26, offset=0.352, cents=-100, gain=-7, env=clip(0.26, 0.001, 0.2), filt=lp(2500)),
    thump(0.09, 120, 60, 0.22, gain=-7),
], variants=3, vary={'pitch_cents': 60, 'gain_db': 1})

# ---- The game ----

add('turn', 'magic', -4, 'Your turn: two clear notes up, meant to be noticed.', [
    vibe(0.0, A4, 1.6, gain=-2, pan=-0.25),
    vibe(0.15, E5, 2.0, gain=0, pan=0.25),
    bell(0.15, E5, 1.8, gain=-13),
    glitter(0.0, 0.5, gain=-13, pan=0.2),
], channels=2, variants=1)

add('turn_other', 'magic', -14, 'The turn of somebody else: the same two notes, lower and the other way round.', [
    vibe(0.0, E4, 1.0, gain=-2),
    vibe(0.15, A3, 1.4, gain=-1),
], variants=1)

add('win', 'magic', 1, 'The game is won.', [
    vibe(0.0, C4, 2.6, gain=-4, pan=-0.3),
    vibe(0.12, G4, 2.6, gain=-4, pan=0.3),
    vibe(0.24, C5, 2.6, gain=-3, pan=-0.2),
    vibe(0.36, E5, 2.6, gain=-3, pan=0.2),
    vibe(0.48, G5, 2.6, gain=-3),
    vibe(0.72, C6, 3.2, gain=-1),
    vibe(0.72, C5, 3.2, gain=-6, pan=-0.4),
    vibe(0.72, G5, 3.2, gain=-7, pan=0.4),
    bell(0.72, C6, 2.6, gain=-12),
    glitter(0.0, 0.76, gain=-3, pan=-0.3),
    glitter(0.72, 1.8, gain=-7, up=False, pan=0.3),
    rec(D, '24831', 0.72, 1.6, offset=15.2, cents=-900, gain=-5, env=[[0, 1], [0.3, 0.7, 'cos'], [1.6, 0]]),
], channels=2, variants=1, chain={'room': {'size': 1.3, 'decay': 1.3, 'mix': 0.12}})

add('lose', 'magic', -1, 'The game is lost.', [
    vibe(0.0, E5, 1.2, gain=-4, pan=-0.2),
    vibe(0.28, D5, 1.2, gain=-4, pan=0.2),
    vibe(0.56, C5, 1.4, gain=-3, pan=-0.2),
    vibe(0.95, A4, 2.8, gain=-2),
    vibe(0.95, A3, 2.8, gain=-3, pan=0.3),
    rec(E, '245879', 0.92, 2.8, offset=12.05, cents=-897, gain=-6, env=[[0, 0], [0.02, 1], [0.7, 0.6, 'cos'], [2.8, 0]]),
], channels=2, variants=1, chain={'room': {'size': 1.3, 'decay': 1.3, 'mix': 0.12}})

# ---- Buttons ----

add('click', 'ui', -14, 'A button: a small piece of wood.', [
    rec(D, KNOCK, 0.0, 0.035, cents=1000),
    vibe(0.0, A5, 0.08, gain=-21),
], variants=4, vary={'pitch_cents': 25, 'gain_db': 1}, **DRY)

add('hover', 'ui', -22, 'The pointer comes to a button or a card.', [
    rec(E, TICK, 0.0, 0.03, filt=hp(900), cents=500),
], variants=4, vary={'pitch_cents': 60, 'gain_db': 1}, **DRY)

add('on', 'ui', -14, 'Something is switched on: two pieces of wood, up.', [
    rec(D, KNOCK, 0.0, 0.03, cents=800, gain=-4),
    rec(D, turned(KNOCK, 1), 0.06, 0.035, cents=1300),
    vibe(0.06, C6, 0.16, gain=-16),
], variants=1, **DRY)

add('off', 'ui', -14, 'Something is switched off: the same two, down.', [
    rec(D, KNOCK, 0.0, 0.03, cents=1300, gain=-2),
    rec(D, turned(KNOCK, 1), 0.06, 0.035, cents=800),
    vibe(0.06, G5, 0.16, gain=-16),
], variants=1, **DRY)

# ---- What is around the table ----

add('fire', 'ambience', -16, 'A fire that burns on and on.',
    looped(D, '164471', 12.0, 1.0, (0.4, 9.6), filt=hp(300), gain=4)
    + looped(E, '234856', 12.0, 1.0, (0.3, 7.4), filt=hp(420), gain=-2)
    + [noise(0.0, 12.0, 'brown', env=[[0, 1], [2.5, 0.7, 'cos'], [5, 1.1, 'cos'], [8.5, 0.75, 'cos'], [12, 1]], filt=bp(170, 0.6), gain=-27)],
    use='loop', loop={'seconds': 12}, variants=1, crackle=True)

add('roar', 'impact', 2, 'The small dragon over the table roars.', [
    rec(E, '401820', 0.0, 2.0, offset=8.84, cents=-1000, env=clip(2.0, 0.03, 0.7), filt=hp(60)),
    rec(D, '253945', 0.02, 1.8, offset=0.0, cents=-500, gain=-8, env=swell(1.8, 0.3)),
    rec(D, '33943', 0.35, 1.6, offset=3.05, gain=-13, env=swell(1.6, 0.35), filt=hp(200)),
], variants=2, vary={'pitch_cents': 80, 'gain_db': 1})

add('splash', 'foley', -9, 'A finger in the lagoon.', [
    rec(D, '164594', 0.0, 0.5, offset=0.085, env=clip(0.5, 0.002, 0.2)),
    rec(E, DROP, 0.12, 0.4, gain=-6),
], variants=3, vary={'pitch_cents': 200, 'gain_db': 1.5})

add('jump', 'foley', -17, 'A tiny fish falls back into the water.', [
    rec(E, DROP, 0.0, 0.3, cents=500),
], variants=3, vary={'pitch_cents': 200, 'gain_db': 1})

add('ember', 'impact', -4, 'The volcano spits.', [
    rec(D, '33943', 0.0, 0.8, offset=3.05, cents=-200, gain=2, env=[[0, 0], [0.08, 1], [0.25, 0.7, 'cos'], [0.8, 0]], filt=hp(130)),
    rec(D, [take('164471', at) for at in (7.4, 4.3, 1.9)], 0.05, 1.0, gain=3, env=clip(1.0, 0.02, 0.6), filt=hp(700)),
    rumble(0.0, 160, 0.9, gain=-10),
    thump(0.0, 90, 40, 0.4, gain=-10),
], variants=3, vary={'pitch_cents': 100, 'gain_db': 1})

add('thunder', 'impact', -4, 'Lightning from a cloud as large as a hand.', [
    rec(D, '74892', 0.0, 2.2, offset=1.49, cents=500, env=[[0, 0], [0.004, 1], [0.5, 0.6, 'cos'], [2.2, 0]], filt=hp(70)),
    crack(0.0, gain=-10, cutoff=3000, length=0.02),
], variants=2, vary={'pitch_cents': 200, 'gain_db': 1})

add('stone', 'magic', -10, 'A crystal is touched. Plays C4; the table plays the other notes from it.', [
    bell(0.0, C4, 2.4),
    vibe(0.0, C5, 1.2, gain=-14),
], variants=1)

add('rise', 'magic', 1, 'The opening: the island comes up out of the dark.', [
    rec(E, '245879', 0.0, 2.05, offset=9.6, cents=-900, gain=2, env=swell(2.05, 0.88), pan=-0.3),
    rec(E, '245879', 0.0, 2.05, offset=8.0, cents=-930, gain=1, env=swell(2.05, 0.88), pan=0.3),
    rec(D, '74892', 0.1, 1.95, offset=2.3, cents=-300, gain=-5, filt=lp(400), env=swell(1.95, 0.87)),
    rumble(0.0, 110, 2.3, gain=-8, attack=1.2),
    glitter(0.85, 1.15, gain=-5, pan=0.2),
], channels=2, variants=1, chain={'room': {'size': 1.6, 'decay': 1.8, 'mix': 0.15}})

add('arrive', 'impact', 6, 'The opening: the island locks into place.', [
    rec(D, '24831', 0.0, 2.0, offset=15.2, cents=-1200, gain=2, env=[[0, 1], [0.4, 0.7, 'cos'], [2.0, 0]]),
    rec(D, KNOCK, 0.0, 0.25, cents=-2400, gain=-1),
    rec(D, '74892', 0.02, 1.8, offset=1.49, cents=-400, gain=-6, filt=lp(350), env=[[0, 0], [0.02, 1], [0.5, 0.6, 'cos'], [1.8, 0]]),
    rec(E, '170671', 0.02, 2.4, cents=59 - 1200, gain=-4, env=[[0, 1], [0.6, 0.6, 'cos'], [2.4, 0]]),
    thump(0.0, 120, 34, 0.8, gain=-6),
], channels=2, variants=1, chain={'room': {'size': 1.6, 'decay': 1.6, 'mix': 0.14}})

add('ignite', 'magic', -5, 'The fire of a player is lit.', [
    rec(E, STRIKE, 0.0, 0.5, cents=100, env=clip(0.5, 0.001, 0.3)),
    rec(D, '33943', 0.08, 0.8, offset=3.05, cents=300, gain=-6, env=[[0, 0], [0.12, 1], [0.3, 0.6, 'cos'], [0.8, 0]], filt=hp(120)),
    thump(0.08, 110, 55, 0.25, gain=-9),
], variants=4, vary={'pitch_cents': 80, 'gain_db': 1})

# ---- Floating mana ----

add('mana', 'magic', -13, 'Mana floats: a marble of glass lights up over the table.', [
    bell(0.0, A5, 0.7),
    vibe(0.0, E5, 0.5, gain=-7),
    glitter(0.0, 0.22, gain=-15, low=5000),
], variants=4, vary={'pitch_cents': 8, 'time_pct': 6, 'gain_db': 1})

add('mana_gone', 'magic', -8, 'Floating mana is lost: the marble falls, and only a breath of it is left.', [
    bell(0.0, E5, 0.35),
    bell(0.11, A4, 0.8, gain=-2),
    vibe(0.11, A3, 0.8, gain=-5),
    rec(E, turned(SWING, 1), 0.10, 0.5, gain=-10, cents=-700, filt=lp(1200), env=clip(0.5, 0.05, 0.35)),
], variants=3, vary={'pitch_cents': 8, 'time_pct': 6, 'gain_db': 1})

# ---- The music plays these two, from C4 ----

add('pluck', 'magic', 5, 'The melody.', [vibe(0.0, C4, 4.5)], variants=1, **DRY)

add('pad', 'magic', 4, 'The chords: the same instrument, stretched until its strokes are gone.', [
    rec(D, '116355', 0.0, 8.0, offset=0.2, cents=-12, stretch={'factor': 5, 'method': 'smear'}, pan=-0.5,
        env=[[0, 0, 'cos'], [2.4, 1], [3.8, 1, 'cos'], [8.0, 0]]),
    rec(D, '116359', 0.0, 8.0, offset=0.2, cents=-412, stretch={'factor': 5, 'method': 'smear'}, pan=0.5,
        env=[[0, 0, 'cos'], [2.9, 1], [4.2, 1, 'cos'], [8.0, 0]]),
    tone(0.0, 8.0, 261.63, 'triangle', env=[[0, 0, 'cos'], [2.6, 1], [4.0, 1, 'cos'], [8.0, 0]], gain=-14, filt=lp(700)),
], channels=2, variants=1, **DRY)

save('table.sfx.json', 'Card table', sounds, variants=3, seed=4711,
     style={'space': {'size': 0.8, 'decay': 0.45, 'mix': 0.07}},
     level={'mode': 'match', 'ceiling_dbtp': -1, 'limit_db': 6, 'target_lufs': -18},
     notes='A warm, quiet card table with a small magic island on it. Often heard sounds are plain and soft; rare ones may ring.',
     flows=[{'name': 'draw, play a creature, tap for an attack', 'sounds': ['draw', 'cast_g', 'place', 'tap', 'attack', 'hit'], 'gap': 0.15},
            {'name': 'a spell is cast and countered', 'sounds': ['cast_r', 'cast_u', 'counter'], 'gap': 0.1},
            {'name': 'untap, turn, draw', 'sounds': ['untap', 'untap', 'untap', 'turn', 'draw'], 'gap': -0.05},
            {'name': 'the opening', 'sounds': ['rise', 'arrive', 'ignite', 'ignite'], 'gap': -0.3}])
print(len(sounds), 'sounds')
