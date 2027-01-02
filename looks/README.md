# Looks

A look is everything about the table that is taste: the room, the cloth, who sits there and
the backs of the cards. Without any, the table shows simple pawns in a library among the stars.
A look without a `room` gets that library, too.

To add one, make a folder with a `look.json` here, in a folder `looks` beside the finished program, or
in `looks` in Godot's user folder. It is read when the program starts, without the editor. Put an empty file
called `.gdignore` into it, so that the Godot editor does not import the same files again.

```json
{
  "name": "My den",
  "credit": "Who made it",
  "room": ["room.glb", "more.glb"],
  "velvet": "#0a2d30",
  "thread": "#e2a955",
  "card_back": "back.png",
  "sounds": {"hit": "thump.ogg", "fire": "fireplace.ogg"},
  "dust": "#ffd9a8",
  "characters": [
    {"id": "otter", "name": "Otter", "file": "otter.glb", "color": "#4fae9a", "temper": {"pace": 1.1, "lively": 1.2, "tilt": 0.2}}
  ],
  "lights": [
    {"at": [0, 2.3, 0], "color": "#ffc280", "energy": 4, "range": 4.5, "spot": 42, "shadow": true},
    {"at": [-1.9, 0.4, -1.8], "color": "#ff8030", "energy": 2, "range": 3, "flicker": true},
    {"at": [1.8, 1.6, -1], "color": "#ffa050", "energy": 0.4, "range": 2, "extra": true}
  ],
  "flames": ["fire"],
  "materials": {"gold": {"metallic": 0.9, "roughness": 0.3}, "window": {"glow": 0.4}},
  "environment": {"background": "#14101c", "ambient": "#a090c8", "ambient_energy": 0.4, "exposure": 1, "glow": 0.5, "saturation": 1.2, "contrast": 1, "white": 6}
}
```

Everything but `name` can be left out. `room` is one file or a list. Sizes are in metres. The middle of the table is at 0, 0, the top of the
cloth is 0.5 high, and the player sits at +Z. The table has another shape for every number of players, see
`looks/table_shape.gd`.

**Lights** shine everywhere, or with `spot` straight down in a cone of so many degrees, like a lamp over the table.
A light with `flicker` is a fire: it also crackles and gives off embers, so put it where the flames are.
`dust` is the colour of the specks that float in the light. A light with `extra` is only there with **More lamps**.
The room itself throws no shadows, and what has the same material becomes one piece, so nothing in it can move by itself.
In `environment`, `white` says how bright something must be to look white: a lower number makes the picture stronger.

**Materials** of the room and the characters can be changed by their name in the file: `metallic`, `roughness` and
`glow`. Those named in `flames` move like fire. The program also uses the sheen of cloth and fur and the varnish
(`KHR_materials_sheen`, `KHR_materials_clearcoat`) as far as Godot can, and cuts out hair cleanly.

The **table** is built by the program. `velvet` is the colour of its cloth, and `thread` that of what is sewn on it. A
`cloth` is a picture of the whole cloth instead, square, of which each table cuts out its shape: then nothing is sewn on it. Everybody's place is velvet in the `color` of
their character, and so are the runes and the stone at the edge before them. The island around the cloth is made by the
scripts in `realms`. It reaches up to 2.35 from the middle and hangs down to a height of about 0.1, so leave that room free.
A character's own place begins 0.2 behind the edge of the island: feet and chairs belong there.

If five or six play, some **characters** are there twice, the second time in other colours. `"again": ["#ec4f86", "#b066e6"]`
says which. Take two that none of your characters has. Everything about them turns around the color wheel until their own
`color` has become that one.

**Sounds**: a file (`.ogg`, `.mp3` or `.wav`) can take the place of every sound in [the list](../sounds/README.md), such as
`place`, `tap`, `shuffle`, `hit` or `turn`. `fire` plays over and over. `cast_w`, `cast_u`, `cast_b`, `cast_r` and `cast_g`
are for spells of one colour, and `pluck` and `pad`, both at middle C, are what the music is made of. Your `cast` also
stands for the five colours unless you bring them too, and in the same way `tap` for `untap`, `slide` for `draw` and
`discard`, `hit` for `burn`, `click` for `on` and `off`, and `turn` for `turn_other`.

**Characters** are glTF files (`.glb`, also `.vrm`), with their seat, already sitting (or see `pose` and `seat` below). The origin is
on the floor under them and they look along +Z. What a model has of this is used:

- bones called `head`, `neck`, `chest`, `spine`, `tail_1` and so on, to look around, breathe and lean
- `shoulder_L`, `upper_arm_L`, `lower_arm_L` and `hand_L`: this hand holds the cards so that the eyes can read them
- `index1_L` to `index3_L`, and the same for `middle`, `ring`, `little` and `thumb`: these fingers close around the cards
- `shoulder_R`, `upper_arm_R`, `lower_arm_R` and `hand_R`: this hand reaches for the table when a card is played. If it
  has fingers too, they close and drum on the table. The mesh is bound with relaxed arms, best stretched out to the sides
  with the thumbs forward: from there the program knows how far a wrist may turn
- loose parts that swing after the head: `ear_L`, `ear_R`, `hat_1`, `hat_2`, `hood`, `flower`, `scarf_1`, `frill_L`, `frill_R`,
  `sleeve_L`, `sleeve_R` and `sash_1`
- face shapes called `blink`, `happy`, `sad`, `angry`, `surprised` and `relaxed`, `lookLeft`, `lookRight`, `lookUp` and
  `lookDown` for the eyes, and `aa`, `oh` and `ee` for the mouth
- a bone called `jaw`, with `tongue_1` to `tongue_3`, `lip_corner_L`, `lip_corner_R` and `nose`, if the mouth has no shapes
- a mesh with `CardFan` in its name, in the hand `hand_L`: the real hand of cards takes its place

The names that Godot gives the bones of a human (`Head`, `LeftHand`, `RightIndexProximal`) work as well, and so do the shapes
`look_L`, `look_R`, `look_up` and `look_down`.

A model that does not sit yet needs a `"pose"`: a file such as `{"Hips": [0, 0, 0, 1, 0, 0.5, 0]}`, with the turn (a quaternion x, y,
z, w) and the place (x, y, z) of each bone. `"seat"` is a chair of its own, also a glTF file, `"up": 0.1` lifts the character by so many
metres to fit it, and `"without": ["Card*"]` leaves out the meshes with these names.

`"fur": [{"material": "Coat", "length": 0.02, "map": "coat.png"}]` lets hair grow on what has this material. `length` is in metres, and
the picture says where it is long (white) and where there is none (black). If the mesh has second texture coordinates, they say
where the hair is combed to. Fur is a lot of work for the graphics card: it is drawn in a few layers, fewer for medium graphics
and far away, and not at all for low graphics.

If a belly or a robe goes through the table, `"back": 0.05` moves a character that many metres away from it, and
`"tucked": {"robe_f1_L": 50}` always turns a bone by so many degrees, so that what hangs from it goes back.

`"hold": {"at": [0, -0.03, 0.05], "turn": [0, 0, 0], "cards": [0, 0, 0]}` corrects how a character holds its cards: `at` moves the hand
to the left, up and forward in metres, `turn` turns it in degrees, and `cards` moves the cards in it.

Whoever holds no cards rests: the hands lie in the lap, on the belly, folded or on the edge of the table. The program measures
the body for that. Now and then they do something of their own. `"rest": {"lap": 2, "crossed": 0, "groom": 3}` says how much
more often than usual, or never. The poses are `lap`, `folded`, `crossed` and `table`, and the habits `stretch`, `groom`, `scratch`,
`chin`, `drum`, `doze`, `ruffle` and `wave`.

Whoever is out of the game sinks down and weeps. For that the program uses the shapes `sad`, `surprised` and `blink`, the bones
of the back, both hands and the ears, as far as a model has them, and the tears fall from its eyes. Nothing has to be set.

The round **portraits** on the start screen and beside names are square pictures of the faces with nothing behind them, in
`portraits/ID.png`, where `ID` is the `id` of the character. This takes them from the models, in a small window that closes by itself:
`godot --path . --script looks/take_portraits.gd -- FOLDER`. Without a picture there is a pawn in the character's colour.

`"paint": {"Coat": "#d9702a"}` gives the material with this name in the model another colour.

`temper` makes them different: `pace` is how quickly one moves, `lively` how much, and `tilt` how far the head leans. `eyes`,
from 0 to 1, is how far the eyes turn before the head follows, and `snap` how quickly the head does: an owl has a low
`eyes` and a high `snap`. If the face has the shapes `lookLeft` and `lookUp` and round eyes, the program turns each
pupil around the middle of its eye, so that both look at the same point.

Git ignores folders in here, so your models are not published by accident. To
share a look, publish it on its own, or add it with `git add --force` if its license allows that.
