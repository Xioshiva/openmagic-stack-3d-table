# 3D table

A front end in [Godot 4](https://godotengine.org) (4.8 or newer): characters sit around a square
table, in the spirit of Tabletop Simulator, and you play against them. It only draws
the game and passes on what you choose. The rules come from the engine in `crates`, through the messages in
[docs/SESSION.md](../docs/SESSION.md).

## Start it

You need Rust and Godot. In the root of the repository:

```sh
cargo build --release --manifest-path table3d/engine/Cargo.toml   # the engine as a Godot extension
godot --headless --path table3d --import                          # once, and after adding scripts
godot --path table3d
```

Or open the folder `table3d` in the Godot editor and press F5.

## Playing

- Cards that glow can be used now. Click one, or drag it from your hand to the table. If there is
  more than one way to use it, a menu opens.
- Space presses the main button. A click on a later step, at the left, goes on to it.
- To attack or block, click your creatures. Arrows show who fights whom and what a spell is aimed at.
- To aim at a player, click their name or their button.
- Click a graveyard, exile pile or command zone to look through it. Point at a card to read it.
- Hold the right mouse button to turn the view, the middle one or W A S D to move it, and use
  the wheel to go closer. 1 is your seat, 2 the view from above, 3 to 5 the other seats.
- The dice are for your hands only: grab one and throw it.
- **Options** sets how often you are asked, whether mana is paid for you, the pace and the volume. You can
  turn off blows, sparks and the shaking view there, and the fine graphics if the picture is not smooth.

## Make it yours

Nothing here is needed by the engine, and the parts do not need each other more than this:

| Part | What it does | To change it |
|---|---|---|
| `looks/` | The room, table, characters and card backs | Add a folder with a `look.json`, see [its README](looks/README.md), or extend `Look` |
| `packs/` | Cards and ready decks | Extend `CardPack3D` and add it to `all` |
| `view/pictures.gd` | Looks up card pictures on Scryfall while you play | Leave it out for text cards |
| `view/sound_maker.gd` | Makes every sound from noise and tones, so there are no sound files | Name your own files under `sounds` in your look, or change the recipes |
| `view/effects.gd` | Numbers, sparks and dust | Change it, or leave out the calls in `table_view.gd` |
| `view/` | Cards, camera, layout, buttons | Draw `TableGame.state` your own way |
| `game/table_game.gd` | Runs a game: messages, bots, when to ask the player | Reuse it; it knows nothing about the screen |
| `engine/` | The engine as the Godot class `RulesEngine` | Reuse it in any Godot project |
| `main.gd` | Connects the parts | |

`RulesEngine` works in any Godot project:

```gdscript
var engine: RefCounted = ClassDB.instantiate("RulesEngine")
var deck: Dictionary = engine.parse_deck("24 Forest\n36 Timber Bear")
engine.start({"format": "sixty_card", "seed": 1, "seats": [
	{"name": "Ann", "deck": deck}, {"name": "Ben", "deck": deck, "bot": "rules"}]})
var update: Dictionary = engine.handle(0, {"type": "look"})
engine.handle(0, {"type": "choose", "revision": update.revision, "option": 0, "seen": update.seen})
engine.run_bots(1000)
```

Methods that can fail return something empty, and `engine.problem` says why.

## Tests

```sh
godot --headless --path table3d --script res://test/play.gd                   # whole games, no picture
godot --path table3d --script res://test/watch.gd -- /some/folder 3 0 100     # plays on the table and saves pictures
```

This repository holds no card art and no official symbols. Please keep it that way.
