class_name Decks
extends RefCounted
## Ready decks. Most are the same as in the packs of openmagic-stack-web.

## Real decks from the engine that are easy to play.
const EASY := [
	"Red: goblins", "Green: elves and big creatures", "White and blue: fliers and control",
	"Black: creatures and removal", "Blue and red: spells",
]

## For somebody's first game, with cards that say little: their own one and that of the other player.
const FIRST: Array[String] = ["""24 Forest
4 Grizzly Bears
4 Runeclaw Bear
4 Centaur Courser
4 Garruk's Companion
4 Giant Spider
4 Rumbling Baloth
4 Vastwood Gorger
4 Giant Growth
4 Craw Wurm""", """25 Mountain
4 Goblin Piker
4 Raging Goblin
4 Canyon Minotaur
4 Hill Giant
4 Bonebreaker Giant
4 Fire Elemental
4 Shock
4 Lava Axe
3 Shivan Dragon"""]

const STARTER := {
	"Red and green: creatures and burn": """16 Mountain
8 Forest
4 Ember Bolt
4 Rushing Raider
4 Forge Duelist
4 Wildfire Burst
4 Grove Mystic
4 Timber Bear
4 Trampling Boar
4 Sudden Growth
4 Iron Blade""",
	"White, black and blue: fliers and control": """10 Plains
8 Swamp
6 Island
4 Dawn Recruit
4 Banner Captain
4 Lifebinder Acolyte
2 Radiant Judgment
4 Mist Drake
4 Deny
3 Deep Study
4 Night Stalker
4 Venomous Asp
3 Grave Chorus""",
	"White and blue: auras, tricks and planeswalkers": """12 Plains
12 Island
4 Shieldwall Veteran
4 Tidepool Adept
4 Skyward Gryphon
4 Rimefrost Sprite
4 Hearthlight Priest
4 Archive Owl
3 Twofold Lesson
3 Pull of the Tide
2 Radiant Mantle
2 Shackles of Truce
1 Mirelle, Dawn Marshal
1 Orsolen, Tide Scholar""",
}

## For formats where every deck has a commander.
const STARTER_COMMANDER := {
	"White and blue: fliers that draw cards": """Commander
1 Aurelin, Warden of Winds

Deck
1 Apprentice's Focus
1 Archive Owl
1 Banner Captain
1 Banner of Allies
1 Borrow an Hour
1 Brass Sentinel
1 Call the Militia
1 Cast Beyond the Veil
1 Chapel Bellringer
1 Clockwork Hive
1 Cloudreef Ray
1 Crashing Breakers
1 Deep Study
1 Deny
1 Dreamless Frost
1 Drillmaster's Creed
1 Eager Archivist
1 Faceless Wayfarer
1 Flood of Insight
1 Gilded Lancer
1 Harborfog Smuggler
1 Hearthlight Priest
1 Hold the Causeway
1 Humble the Mighty
1 Humbling Drizzle
1 Iron Blade
1 Lantern Seraph
1 Lifebinder Acolyte
1 Mirelle, Dawn Marshal
1 Mist Drake
1 Oathkept Paladin
1 Orsolen, Tide Scholar
1 Pathlight Lantern
1 Patient Cartographer
1 Prospector's Cache
1 Pull of the Tide
1 Radiant Judgment
1 Radiant Mantle
1 Rampart Keeper
1 Rimefrost Sprite
1 Rouse the Fallen
1 Runic Interference
1 Scrying Basin
1 Shackles of Truce
1 Shieldring Giant
1 Shieldwall Veteran
1 Skyguard Tactician
1 Skyward Gryphon
1 Slumbering Automaton
1 Stride Through Absence
1 Sunken Leviathan
1 Sunspear Squire
1 Tidepool Adept
1 Tinplate Scout
1 Tithe of Passage
1 Toll Warden
1 Travelling Lodestone
1 Turned Allegiance
1 Twinstone Obelisk
1 Twofold Lesson
1 Undertow Stalker
1 Wellspring of Grace
1 Windrider Boots
1 Crossroads Shrine
1 Fallow Terrace
1 Mistfield Causeway
1 Pilgrim's Waystation
16 Plains
16 Island""",
	"Green and white: gain life, make tokens and grow": """Commander
1 Sister Oriane, Lifekeeper

Deck
1 Banner Captain
1 Banner of Allies
1 Blinding Pollen
1 Brass Sentinel
1 Call the Militia
1 Canopy Elder
1 Cast Beyond the Veil
1 Chapel Bellringer
1 Clockwork Hive
1 Dawn Recruit
1 Drillmaster's Creed
1 Echoing Ranks
1 Gilded Lancer
1 Glade Matriarch
1 Gravebound Troll
1 Grove Mystic
1 Hearthlight Priest
1 Herd Caller
1 Hold the Causeway
1 Humble the Mighty
1 Iron Blade
1 Lantern Seraph
1 Lifebinder Acolyte
1 Living Thicket
1 Many Winding Paths
1 Many-Rooted Hydra
1 Mirelle, Dawn Marshal
1 Moss-Hung Reclaimer
1 Mossback Colossus
1 Oathkept Paladin
1 Overgrown Strength
1 Packleader Wolf
1 Pathlight Lantern
1 Prospector's Cache
1 Quillback Ambusher
1 Radiant Mantle
1 Rampart Keeper
1 Rouse the Fallen
1 Runed Tablet
1 Season of Plenty
1 Shackles of Truce
1 Shieldring Giant
1 Shieldwall Veteran
1 Skyward Gryphon
1 Slumbering Automaton
1 Stride Through Absence
1 Sunspear Squire
1 Teeming Burrow
1 Tend the Wilds
1 Territorial Clash
1 Thornhide Rhino
1 Thundering Aurochs
1 Timber Bear
1 Tinplate Scout
1 Tithe of Passage
1 Toll Warden
1 Trampling Boar
1 Travelling Lodestone
1 Twinstone Obelisk
1 Webweaver Matron
1 Wellspring of Grace
1 Windrider Boots
1 Yvane, Root Speaker
1 Crossroads Shrine
1 Fallow Terrace
1 Pilgrim's Waystation
1 Sunlit Orchard
16 Forest
16 Plains""",
	"Black and green: poison and decay": """Commander
1 Ulgrath, Rot Gardener

Deck
1 A Life for a Life
1 Altar Fanatic
1 Banner of Allies
1 Bargaining Fiend
1 Barrow Shepherd
1 Blightblade Ghoul
1 Blightfinger Witch
1 Bonewoven Knight
1 Brass Sentinel
1 Canopy Elder
1 Clockwork Hive
1 Debt to Tomorrow
1 Dusk Shade
1 Empty the Mind
1 Festermaw Viper
1 Final Breath
1 Glade Matriarch
1 Grave Chorus
1 Gravebound Troll
1 Grim Exchange
1 Grove Mystic
1 Gutter Vermin
1 Herd Caller
1 Iron Blade
1 Lingering Hex
1 Living Thicket
1 Many Winding Paths
1 Many-Rooted Hydra
1 Moss-Hung Reclaimer
1 Mossback Colossus
1 Mourner's Ledger
1 Night Stalker
1 Night Without Stars
1 Overgrown Strength
1 Packleader Wolf
1 Pathlight Lantern
1 Pit Tyrant
1 Prospector's Cache
1 Quillback Ambusher
1 Raise from the Barrow
1 Season of Plenty
1 Soul Gaoler
1 Sporeback Toad
1 Sudden Growth
1 Tainted Libation
1 Teeming Burrow
1 Tend the Wilds
1 Territorial Clash
1 Thornhide Rhino
1 Thundering Aurochs
1 Timber Bear
1 Tinplate Scout
1 Trampling Boar
1 Travelling Lodestone
1 Twinstone Obelisk
1 Vein Tax
1 Velvet Courtier
1 Venomous Asp
1 Vessarine, Grave Regent
1 Waking Meadow
1 Webweaver Matron
1 Windrider Boots
1 Yvane, Root Speaker
1 Crossroads Shrine
1 Fallow Terrace
1 Pilgrim's Waystation
1 Rotroot Hollow
16 Swamp
16 Forest""",
	"Blue and red: instants, sorceries and burn": """Commander
1 Zephrine Voltweaver

Deck
1 Apprentice's Focus
1 Archive Owl
1 Arsonist's Choice
1 Borrow an Hour
1 Brass Sentinel
1 Cinder Apprentice
1 Cindermaw Berserker
1 Clockwork Hive
1 Cloudreef Ray
1 Coil of Embers
1 Coup by Firelight
1 Crashing Breakers
1 Crown of Wildfire
1 Deep Study
1 Deny
1 Dragha, Ash Tyrant
1 Dreamless Frost
1 Eager Archivist
1 Ember Bolt
1 Faceless Wayfarer
1 Flickering Double
1 Flood of Insight
1 Forge Duelist
1 Furnace Wyrm
1 Harborfog Smuggler
1 Inverted Reflection
1 Iron Blade
1 Kiln Gambler
1 Lash of Sparks
1 Misdirected Fate
1 Mist Drake
1 Molten Upheaval
1 Orsolen, Tide Scholar
1 Pathlight Lantern
1 Patient Cartographer
1 Prospector's Cache
1 Pull of the Tide
1 Rain of Cinders
1 Reckless Prospecting
1 Rimefrost Sprite
1 Riot at the Gates
1 Runed Tablet
1 Runic Interference
1 Rushing Raider
1 Scattered Embers
1 Scrapyard Gremlin
1 Scrying Basin
1 Shatter the Quarry
1 Slagfur Hound
1 Slumbering Automaton
1 Spiteful Cinderling
1 Sunken Leviathan
1 Tidepool Adept
1 Tinplate Scout
1 Travelling Lodestone
1 Turned Allegiance
1 Twinstone Obelisk
1 Twofold Lesson
1 Undertow Stalker
1 Unstable Rift
1 Warcamp Drummer
1 Wildfire Burst
1 Windrider Boots
1 Crossroads Shrine
1 Fallow Terrace
1 Pilgrim's Waystation
1 Stormglass Spire
16 Island
16 Mountain""",
}

const PRINTINGS := {
	"Plains": "dom",
	"Island": "dom",
	"Swamp": "dom",
	"Mountain": "dom",
	"Forest": "dom",
	"Blood Artist": "jmp",
	"Counterspell": "ema",
	"Doom Blade": "m12",
	"Elvish Archdruid": "m13",
	"Giant Growth": "m14",
	"Grave Titan": "m12",
	"Guttersnipe": "m19",
	"Lightning Bolt": "m11",
	"Mind Rot": "m21",
	"Opt": "dom",
	"Pacifism": "m20",
	"Pyroclasm": "m11",
	"Raging Goblin": "m10",
	"Rampant Growth": "m12",
	"Shock": "m21",
	"Siege-Gang Commander": "dom",
	"Sign in Blood": "m13",
	"Swords to Plowshares": "ema",
	"Unsummon": "m20",
	"Young Pyromancer": "m14",
}
