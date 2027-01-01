# The sounds

Every sound is a file here, or several, such as `draw_01.wav` and `draw_02.wav`: the table takes another one each time.
`view/sounds.gd` plays them and `view/table_story.gd` says when. To change one, put your own files in the place of these
(`.wav`, `.ogg` or `.mp3`, any number of them), or let a look bring them, see `looks/README.md`.

They are made in layers from recordings and a few computed ones, such as the low thump under a blow. Melodies are played
on one vibraphone, with a bell or a gong here and there, in the notes A, C, D, E and G, so that nothing clashes with the
music, which stays in A minor and C major. What is heard all the time is plain and quiet, and only what is rare rings.

| | |
|---|---|
| `draw` | A card slides off the deck and snaps free. |
| `slide` | A card is pushed over the cloth. |
| `place` | A card is put down on velvet with a table under it. |
| `tap` | A card is turned on its place: its corner lifts and is set down. |
| `untap` | A card is turned back, lighter and higher than when it was tapped. |
| `shuffle` | Two halves run into each other, fall flat, and the deck is knocked straight. |
| `discard` | A card is thrown on the pile. |
| `flip` | A card is turned over and shows its other face. |
| `token` | A counter of wood and metal is set on the table and glows for a moment. |
| `counters` | Small beads are put on a card. |
| `coin` | A coin is flicked, spins in the air and falls on wood. |
| `dice` | A die knocks on the table. |
| `cast` | A spell without a colour, or with several: a struck bowl and a breath of air. |
| `cast_w` | White: small bells run up into a clear chord. |
| `cast_u` | Blue: something falls into deep water, and the notes shiver like it. |
| `cast_b` | Black: something large breathes in under the table, and a gong answers. |
| `cast_r` | Red: a match as large as a door is struck and the flame flares up. |
| `cast_g` | Green: hollow wood is struck from low to high, with leaves around it. |
| `mana` | Mana floats: a marble of glass lights up over the table. |
| `mana_gone` | Floating mana is lost: the marble falls, and only a breath of it is left. |
| `ability` | A card does something: two soft notes. |
| `trigger` | Something happens by itself: one high note with a spark. |
| `counter` | A spell is stopped: it is sucked in, breaks off and falls. |
| `heal` | Life comes back: a warm chord that opens upward. |
| `loss` | Life goes without a blow: a heartbeat and two notes down. |
| `hit` | A creature is struck. |
| `big_hit` | A player is struck hard: the table shakes. |
| `burn` | A spell or an ability strikes: a short flame with weight. |
| `destroy` | A card is torn, and what is left of it crumbles. |
| `exile` | A card leaves this world: it is lifted, glitters and is gone. |
| `attack` | The attack begins: blades leave their sheaths over two beats of a war drum. |
| `block` | Blockers stand in the way: wood on wood, and a foot is planted. |
| `turn` | Your turn: two clear notes up, meant to be noticed. |
| `turn_other` | The turn of somebody else: the same two notes, lower and the other way round. |
| `win` | The game is won. |
| `lose` | The game is lost. |
| `click` | A button: a small piece of wood. |
| `hover` | The pointer comes to a button or a card. |
| `on` | Something is switched on: two pieces of wood, up. |
| `off` | Something is switched off: the same two, down. |
| `fire` | A fire that burns on and on. |
| `roar` | The small dragon over the table roars. |
| `splash` | A finger in the lagoon. |
| `jump` | A tiny fish falls back into the water. |
| `ember` | The volcano spits. |
| `thunder` | Lightning from a cloud as large as a hand. |
| `stone` | A crystal is touched. Plays C4; the table plays the other notes from it. |
| `rise` | The opening: the island comes up out of the dark. |
| `arrive` | The opening: the island locks into place. |
| `ignite` | The fire of a player is lit. |
| `pluck` | The melody. |
| `pad` | The chords: the same instrument, stretched until its strokes are gone. |

## Making them again

`recipe/build.py` holds every sound with all its layers. It needs Python with NumPy and
[sfx-skill](https://github.com/owoevan-dev/sfx-skill) (MIT), whose folder `skills/sound-effects/scripts` is `SCRIPTS` here.
The recordings below come from its packs of [FSD50K](https://zenodo.org/records/4060432):

```
cd sounds/recipe
python build.py SCRIPTS
python SCRIPTS/sfx.py samples --help        # how to get the recordings
python SCRIPTS/sfx.py render table.sfx.json --output ../../build/sounds
python SCRIPTS/sfx.py export ../../build/sounds --target godot --output ../../build/export --res-path res://sounds
```

Then copy the `.wav` files from `build/export/sfx` to here. The render also writes `audition.html`, a page to listen to
all of them.

## Whose recordings they are

All of them are from [Freesound](https://freesound.org), and whoever recorded them gave them to the public domain
([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)): they may be changed and passed on, also inside a program
under the GPL, and nobody has to be named. The page of each one was read on 2026-12-31 and says so. Thank you all the same:

| Recording | By |
|---|---|
| [timp71_F_p1](https://freesound.org/s/24831/) | spt3125 |
| [flamewind](https://freesound.org/s/33943/) | scarbelly25 |
| [lightning strike](https://freesound.org/s/74892/) | parnellij |
| [ShuffleAndBridge](https://freesound.org/s/96131/) | BMacZero |
| [Vibraphone, A3](https://freesound.org/s/116352/) | atonia |
| [Vibraphone, C4](https://freesound.org/s/116355/) | atonia |
| [Vibraphone, E4](https://freesound.org/s/116359/) | atonia |
| [Vibraphone, A4](https://freesound.org/s/116364/) | atonia |
| [Vibraphone, C5](https://freesound.org/s/116367/) | atonia |
| [Vibraphone, E5](https://freesound.org/s/116371/) | atonia |
| [Vibraphone, A5](https://freesound.org/s/116376/) | atonia |
| [Belltree](https://freesound.org/s/145578/) | acmkyne |
| [Knock_7b](https://freesound.org/s/148951/) | Adam_N |
| [Crackle (fire)](https://freesound.org/s/164471/) | Adam_N |
| [Water splash 1](https://freesound.org/s/164594/) | Adam_N |
| [Singing bowl, high and loud](https://freesound.org/s/170671/) | eliasheuninck |
| [Bass Drum Sample 2](https://freesound.org/s/171505/) | YSJ_Sounds |
| [BodyFall](https://freesound.org/s/187136/) | 000600 |
| [cards shuffling](https://freesound.org/s/202544/) | deraj |
| [Fire Burning](https://freesound.org/s/234856/) | mlsulli |
| [coin drop_wood floor_2](https://freesound.org/s/235482/) | ekfink |
| [gong whirl distant](https://freesound.org/s/245879/) | thma |
| [Foulreptiliangirth](https://freesound.org/s/253945/) | SARGENT_SOUND |
| [swoosh](https://freesound.org/s/263595/) | PorkMuncher |
| [Index Card Flips (handle business paper mvmt) 02](https://freesound.org/s/319154/) | cmorris035 |
| [crystal bell](https://freesound.org/s/326368/) | iospyrakis |
| [tear paper](https://freesound.org/s/343098/) | edschaefer |
| [Swoosh Sound 1](https://freesound.org/s/347546/) | Masgame |
| [mix deck](https://freesound.org/s/350879/) | nettimato |
| [sfx_water_drops](https://freesound.org/s/387904/) | bajko |
| [thump- cloth](https://freesound.org/s/389999/) | morganveilleux |
| [dog_growling_mono_4824](https://freesound.org/s/401820/) | Mystikuum |
| [Paper Crumble](https://freesound.org/s/405320/) | tbsounddesigns |
| [Match Strike, 4x](https://freesound.org/s/415155/) | Kinoton |
