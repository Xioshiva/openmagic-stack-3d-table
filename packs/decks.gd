class_name Decks
extends RefCounted
## Ready decks. Most are the same as in the packs of openmagic-stack-web.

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
const REAL := {
	"Red: goblins": """22 Mountain
4 Raging Goblin
4 Mogg Fanatic
4 Goblin Piker
4 Goblin Chieftain
3 Krenko, Mob Boss
3 Siege-Gang Commander
4 Lightning Bolt
4 Shock
2 Goblin Bombardment
2 Act of Treason
2 Shivan Dragon
2 Arc Lightning""",
	"Green: elves and big creatures": """22 Forest
4 Llanowar Elves
4 Elvish Visionary
3 Elvish Archdruid
4 Grizzly Bears
3 Troll Ascetic
2 Eternal Witness
2 Giant Spider
2 Thragtusk
2 Colossal Dreadmaw
4 Giant Growth
3 Rampant Growth
2 Prey Upon
2 Overrun
1 Garruk Wildspeaker""",
	"White and blue: fliers and control": """11 Plains
11 Island
3 Storm Crow
2 Leonin Skyhunter
3 Cloudkin Seer
2 Man-o'-War
4 Serra Angel
1 Baneslayer Angel
2 Air Elemental
3 Counterspell
3 Mana Leak
3 Swords to Plowshares
2 Pacifism
2 Unsummon
3 Divination
2 Day of Judgment
1 Glorious Anthem
1 Control Magic
1 Jace Beleren""",
	"Black: creatures and removal": """23 Swamp
4 Typhoid Rats
3 Diregraf Ghoul
4 Vampire Nighthawk
3 Hypnotic Specter
2 Blood Artist
3 Gravedigger
2 Nantuko Shade
2 Grave Titan
4 Doom Blade
2 Murder
2 Diabolic Edict
2 Sign in Blood
2 Phyrexian Arena
1 Zombify
1 Mind Rot""",
	"Blue and red: spells": """9 Island
9 Mountain
4 Izzet Guildgate
4 Monastery Swiftspear
4 Young Pyromancer
3 Guttersnipe
2 Prodigal Sorcerer
4 Lightning Bolt
4 Opt
3 Counterspell
3 Unsummon
3 Divination
2 Pyroclasm
2 Blaze
2 Flametongue Kavu
2 Air Elemental""",
}

## For formats where every deck has a commander.
const REAL_COMMANDER := {
	"Red: goblins with Krenko": """Commander
1 Krenko, Mob Boss

Deck
1 Abrade
1 Arcane Signet
1 Battle Hymn
1 Beetleback Chief
1 Blasphemous Act
1 Brightstone Ritual
1 Castle Embereth
1 Chaos Warp
1 Coat of Arms
1 Door of Destinies
1 Dragon Fodder
1 Empty the Warrens
1 Faithless Looting
1 Fire Diamond
1 Foundry Street Denizen
1 Frenzied Goblin
1 Gempalm Incinerator
1 Goblin Bombardment
1 Goblin Burrows
1 Goblin Bushwhacker
1 Goblin Chainwhirler
1 Goblin Chieftain
1 Goblin Cratermaker
1 Goblin Grenade
1 Goblin Guide
1 Goblin Instigator
1 Goblin King
1 Goblin Lackey
1 Goblin Matron
1 Goblin Piledriver
1 Goblin Rabblemaster
1 Goblin Ringleader
1 Goblin Sharpshooter
1 Goblin Trashmaster
1 Goblin Warchief
1 Goblin Wizard
1 Hellrider
1 Hordeling Outburst
1 Ib Halfheart, Goblin Tactician
1 Impact Tremors
1 Inferno Titan
1 Krenko's Command
1 Legion Loyalist
1 Legion Warboss
1 Lightning Bolt
1 Lightning Greaves
1 Mind Stone
1 Mogg Fanatic
1 Mogg War Marshal
1 Obelisk of Urd
1 Ogre Battledriver
1 Pashalik Mons
1 Purphoros, God of the Forge
1 Raid Bombardment
1 Rogue's Passage
1 Ruby Medallion
1 Shared Animosity
1 Siege-Gang Commander
1 Skirk Prospector
1 Skullclamp
1 Sol Ring
1 Solemn Simulacrum
1 Sparksmith
1 Swiftfoot Boots
1 Vandalblast
1 Vanquisher's Banner
33 Mountain""",
	"Green: elves with Ezuri": """Commander
1 Ezuri, Renegade Leader

Deck
1 Arbor Elf
1 Arcane Signet
1 Avenger of Zendikar
1 Beast Whisperer
1 Beast Within
1 Coat of Arms
1 Copperhorn Scout
1 Craterhoof Behemoth
1 Cultivate
1 Dwynen's Elite
1 Dwynen, Gilt-Leaf Daen
1 Elvish Archdruid
1 Elvish Champion
1 Elvish Mystic
1 Elvish Promenade
1 Elvish Visionary
1 Elvish Warmaster
1 Essence Warden
1 Eternal Witness
1 Farhaven Elf
1 Fyndhorn Elves
1 Garruk Wildspeaker
1 Garruk, Primal Hunter
1 Guardian Project
1 Harmonize
1 Heroic Intervention
1 Hornet Queen
1 Immaculate Magistrate
1 Imperious Perfect
1 Joraga Treespeaker
1 Joraga Warcaller
1 Kodama's Reach
1 Krosan Grip
1 Lightning Greaves
1 Llanowar Elves
1 Llanowar Tribe
1 Lys Alana Huntmaster
1 Marwyn, the Nurturer
1 Mind Stone
1 Myriad Landscape
1 Nissa, Who Shakes the World
1 Oran-Rief, the Vastwood
1 Overrun
1 Overwhelming Stampede
1 Prey Upon
1 Priest of Titania
1 Rampant Growth
1 Rancor
1 Reclamation Sage
1 Regal Force
1 Return of the Wildspeaker
1 Return to Nature
1 Shamanic Revelation
1 Skullclamp
1 Sol Ring
1 Solemn Simulacrum
1 Soul of the Harvest
1 Swiftfoot Boots
1 Thragtusk
1 Timberwatch Elf
1 Triumph of the Hordes
1 Vanquisher's Banner
1 Wellwisher
1 Wolverine Riders
1 Wood Elves
34 Forest""",
	"White: angels with Giada": """Commander
1 Giada, Font of Hope

Deck
1 Always Watching
1 Angel of Condemnation
1 Angel of Destiny
1 Angel of Finality
1 Angel of Serenity
1 Bruna, the Fading Light
1 Gisela, the Broken Blade
1 Angel of Jubilation
1 Angel of Invention
1 Angel of Sanctions
1 Angel of Vitality
1 Angel of the Dire Hour
1 Angelic Field Marshal
1 Arcane Signet
1 Archangel of Thune
1 Archangel of Tithes
1 Avacyn, Angel of Hope
1 Baneslayer Angel
1 Banishing Light
1 Battle Angels of Tyr
1 Bishop of Wings
1 Cathars' Crusade
1 Commander's Sphere
1 Condemn
1 Day of Judgment
1 Emeria Angel
1 Emeria, the Sky Ruin
1 Exalted Angel
1 Generous Gift
1 Glorious Anthem
1 Herald of War
1 Herald's Horn
1 Inspiring Overseer
1 Legion Angel
1 Lightning Greaves
1 Linvala, Keeper of Silence
1 Lyra Dawnbringer
1 Marble Diamond
1 Marshal's Anthem
1 Mind Stone
1 Mother of Runes
1 Oblivion Ring
1 Path to Exile
1 Pearl Medallion
1 Platinum Angel
1 Requiem Angel
1 Resplendent Angel
1 Righteous Valkyrie
1 Rogue's Passage
1 Secluded Courtyard
1 Segovian Angel
1 Sephara, Sky's Blade
1 Seraph Sanctuary
1 Serra Angel
1 Sol Ring
1 Starnheim Aspirant
1 Sunblast Angel
1 Swiftfoot Boots
1 Sword of Vengeance
1 Swords to Plowshares
1 Thraben Inspector
1 True Conviction
1 Unexpectedly Absent
1 Wall of Omens
1 Worn Powerstone
1 Wrath of God
1 Youthful Valkyrie
32 Plains""",
	"Blue: spells and drakes with Talrand": """Commander
1 Talrand, Sky Summoner

Deck
1 Aetherize
1 Air Elemental
1 Arcane Denial
1 Arcane Signet
1 Archmage Emeritus
1 Augur of Bolas
1 Baral, Chief of Compliance
1 Blue Sun's Zenith
1 Brainstorm
1 Cancel
1 Chart a Course
1 Cloudkin Seer
1 Concentrate
1 Consecrated Sphinx
1 Consider
1 Counterspell
1 Cryptic Serpent
1 Curious Homunculus
1 Cyclonic Rift
1 Deep Analysis
1 Delver of Secrets
1 Dismiss
1 Dissolve
1 Divination
1 Docent of Perfection
1 Essence Scatter
1 Evacuation
1 Exclude
1 Fact or Fiction
1 Favorable Winds
1 Halimar Depths
1 Haughty Djinn
1 Into the Roil
1 Jace's Ingenuity
1 Lonely Sandbar
1 Man-o'-War
1 Mana Leak
1 Mind Stone
1 Mulldrifter
1 Murmuring Mystic
1 Mystic Confluence
1 Mystic Sanctuary
1 Negate
1 Nezahal, Primal Tide
1 Opt
1 Ponder
1 Pongify
1 Preordain
1 Rapid Hybridization
1 Reality Shift
1 Remand
1 Remote Isle
1 Repulse
1 Sapphire Medallion
1 Serum Visions
1 Sky Diamond
1 Snapcaster Mage
1 Sol Ring
1 Spellstutter Sprite
1 Sphinx of Uthuun
1 Thing in the Ice
1 Think Twice
1 Tidings
1 Tolarian Terror
1 Unsummon
1 Vapor Snag
33 Island""",
	"Blue and black: zombies with Wilhelt": """Commander
1 Wilhelt, the Rotcleaver

Deck
1 Arcane Signet
1 Army of the Damned
1 Carrion Feeder
1 Cavern of Souls
1 Cemetery Reaper
1 Champion of the Perished
1 Coat of Arms
1 Command Tower
1 Corpse Augur
1 Counterspell
1 Cryptbreaker
1 Damnation
1 Death Baron
1 Dimir Guildgate
1 Dimir Signet
1 Diregraf Captain
1 Diregraf Colossus
1 Diregraf Ghoul
1 Dismal Backwater
1 Doom Blade
1 Dread Summons
1 Drowned Catacomb
1 Endless Ranks of the Dead
1 Evolving Wilds
1 Exotic Orchard
1 Feed the Swarm
1 Fleshbag Marauder
1 Gempalm Polluter
1 Geralf's Messenger
1 Ghoulcaller Gisa
1 Go for the Throat
1 Graveborn Muse
1 Gravecrawler
1 Gravedigger
1 Gray Merchant of Asphodel
1 Headless Rider
1 Hero's Downfall
1 Josu Vess, Lich Knight
1 Kindred Dominance
1 Lich Lord of Unx
1 Lightning Greaves
1 Liliana's Mastery
1 Liliana's Standard Bearer
1 Liliana, Untouched by Death
1 Lord of the Accursed
1 Merciless Executioner
1 Midnight Reaper
1 Mind Stone
1 Murder
1 Night's Whisper
1 Noxious Ghoul
1 Path of Ancestry
1 Phyrexian Arena
1 Plague Belcher
1 Read the Bones
1 Reality Shift
1 Relentless Dead
1 Rooftop Storm
1 Rotlung Reanimator
1 Shepherd of Rot
1 Sign in Blood
1 Skinrender
1 Sol Ring
1 Stitcher's Supplier
1 Talisman of Dominance
1 Temple of Deceit
1 Tomb Tyrant
1 Undead Augur
1 Undead Warchief
1 Unholy Grotto
1 Vanquisher's Banner
1 Vengeful Dead
1 Watery Grave
1 Zombie Master
14 Swamp
11 Island""",
	"White, black and red: vampires with Edgar": """Commander
1 Edgar Markov

Deck
1 Adanto Vanguard
1 Anowon, the Ruin Sage
1 Arcane Signet
1 Blasphemous Act
1 Blood Artist
1 Blood Crypt
1 Bloodfell Caves
1 Bloodghast
1 Bloodline Keeper
1 Bloodthirsty Adversary
1 Boros Signet
1 Call the Bloodline
1 Captivating Vampire
1 Cavern of Souls
1 Champion of Dusk
1 Clifftop Retreat
1 Command Tower
1 Cruel Celebrant
1 Door of Destinies
1 Dragonskull Summit
1 Drana, Liberator of Malakir
1 Dusk Legion Zealot
1 Evolving Wilds
1 Exotic Orchard
1 Exquisite Blood
1 Falkenrath Aristocrat
1 Falkenrath Gorger
1 Falkenrath Noble
1 Gifted Aetherborn
1 Godless Shrine
1 Impact Tremors
1 Indulgent Aristocrat
1 Insolent Neonate
1 Isolated Chapel
1 Kalitas, Traitor of Ghet
1 Kindred Charge
1 Knight of the Ebon Legion
1 Legion Lieutenant
1 Legion's Landing
1 Lightning Greaves
1 Lightning Helix
1 Malakir Bloodwitch
1 Markov Baron
1 Martyr of Dusk
1 Mavren Fein, Dusk Apostle
1 Mortify
1 Night's Whisper
1 Nomad Outpost
1 Olivia Voldaren
1 Orzhov Signet
1 Path of Ancestry
1 Path to Exile
1 Patron of the Vein
1 Rakdos Signet
1 Rakish Heir
1 Read the Bones
1 Sacred Foundry
1 Sanctum Seeker
1 Sanguine Bond
1 Scoured Barrens
1 Shared Animosity
1 Skullclamp
1 Sol Ring
1 Stromkirk Captain
1 Stromkirk Noble
1 Swords to Plowshares
1 Terminate
1 Vampire Cutthroat
1 Vampire Nighthawk
1 Vampire Nocturnus
1 Vampire of the Dire Moon
1 Viscera Seer
1 Vito, Thorn of the Dusk Rose
1 Vona's Hunger
1 Welcoming Vampire
1 Wind-Scarred Crag
1 Yahenni, Undying Partisan
9 Swamp
7 Mountain
6 Plains""",
}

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
