# Looks

A look is everything about the table that is taste: the room, the cloth, who sits there and
the backs of the cards. Without any, the table shows simple pawns in a plain room.

To add one, make a folder with a `look.json` here, in a folder `looks` beside the finished program, or
in `looks` in Godot's user folder. It is read when the program starts, without the editor. Put an empty file
called `.gdignore` into it, so that the Godot editor does not import the same files again.

```json
{
  "name": "My den",
  "credit": "Who made it",
  "room": "room.glb",
  "cloth": "cloth.png",
  "wood": "wood.png",
  "card_back": "back.png",
  "sounds": {"hit": "thump.ogg", "fire": "fireplace.ogg"},
  "dust": "#ffd9a8",
  "characters": [
    {"id": "otter", "name": "Otter", "file": "otter.glb", "color": "#4fae9a"}
  ],
  "lights": [
    {"at": [0, 2.3, 0], "color": "#ffc280", "energy": 4, "range": 4.5, "spot": 42, "shadow": true},
    {"at": [-1.9, 0.4, -1.8], "color": "#ff8030", "energy": 2, "range": 3, "flicker": true}
  ],
  "environment": {"background": "#14101c", "ambient": "#a090c8", "ambient_energy": 0.4, "exposure": 1, "glow": 0.5}
}
```

Everything but `name` can be left out. Sizes are in metres. The middle of the table is at 0, 0, the top of the
cloth is 0.5 high and 2 × 2 wide, and the player sits at +Z.

**Lights** shine everywhere, or with `spot` straight down in a cone of so many degrees, like a lamp over the table.
A light with `flicker` is a fire: it also crackles and gives off embers, so put it where the flames are.
`dust` is the colour of the specks that float in the light.

**Sounds**: the program makes its own, and a file (`.ogg`, `.mp3` or `.wav`) can take the place of each:
`slide`, `place`, `tap`, `shuffle`, `cast`, `hit`, `big_hit`, `heal`, `destroy`, `dice`, `click`, `turn`, `win`, `lose` and
`fire`, which plays over and over. `cast_W`, `cast_U`, `cast_B`, `cast_R` and `cast_G` are for spells of one colour, and
`pluck` and `pad`, both at middle C, are what the music is made of.

**Characters** are glTF files (`.glb`, also `.vrm`), with their seat, already sitting. The origin is
on the floor under them and they look along +Z. What a model has of this is used:

- bones called `head`, `neck`, `chest`, `upper_arm_R`, `ear_L`, `ear_R`, `tail_1` and so on, to look around and move
- face shapes called `blink`, `happy`, `sad`, `angry`, `surprised` and `relaxed`
- a mesh with `CardFan` in its name, in the hand `hand_L`: the real hand of cards takes its place

Git ignores folders in here, so your models are not published by accident. To
share a look, publish it on its own, or add it with `git add --force` if its license allows that.
