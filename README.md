# Tapped Out Isle

The 3D table of the rules engine [OpenMagic Stack](https://github.com/Xioshiva/openmagic-stack), made with [Godot 4](https://godotengine.org) (4.8 or newer): two to six
characters sit around a table, in the spirit of Tabletop Simulator, and you play against them. It only draws
the game and passes on what you choose. The rules come from the engine, through the messages in its
[docs/SESSION.md](https://github.com/Xioshiva/openmagic-stack/blob/main/docs/SESSION.md).

> Unofficial fan project, not affiliated with Wizards of the Coast. See [NOTICE.md](NOTICE.md).

**[Download the newest version](https://github.com/Xioshiva/openmagic-stack-3d-table/releases/latest)** for Windows and Linux.
Nothing has to be installed. To play with friends over a network, the package for the host is there as well.

## Start it from its source

You need Rust and Godot. In this folder:

```sh
cargo build --release --manifest-path engine/Cargo.toml   # the engine as a Godot extension; cargo downloads it
godot --headless --path . --import                        # once, and after adding scripts
godot --path .
```

Or open this folder in the Godot editor and press F5.

To host games for friends, the table needs a game server: put `online-server` (`online-server.exe` on Windows) and the folder `web` from a
[package for hosts](https://github.com/Xioshiva/openmagic-stack-3d-table/releases/latest) with the same version of the rules engine into a folder `server`
here, which git leaves alone. A finished program looks for `server` beside itself.

## As a program of its own

```sh
godot --headless --path . --export-release "Windows" ../TappedOutIsle.exe   # or "Linux"
```

This needs Godot's export templates (in the editor: Editor, Manage Export Templates) and the engine built for that
system. The result starts without Godot or Rust. It has the library among the stars, because the folders in `looks/` stay out of
it; a player can put looks into a folder `looks` beside the program. `TappedOutIsle -- --check` lets bots play one quick
game, tries the game server if there is one, and says whether everything is there.

`config/name` in `project.godot` is still the first name, "Card Table 3D": Godot calls the folder with the saved games, decks
and settings after it, and they would all seem lost with another.

GitHub makes the program for Windows and Linux with every pull request, and lets it check itself.
It keeps the files only if somebody starts "3D table as a program" by hand under Actions and ticks "keep". Whoever
passes the program on also has to pass on `LICENSE`, `NOTICE.md` and the licences of the libraries
inside, which `tools/licences.py` collects.

For friends, there is one zip that works on Windows and on Linux:

```sh
pip install ziglang cargo-zigbuild
python tools/for_friends.py GODOT TappedOutIsle-for-friends.zip
```

GODOT is the program of the editor, with its export templates for both systems. It builds the engine for both, packs both programs with the
one `TappedOutIsle.pck` that they share, and lets the one for your own system play a game first. Only files that git knows get into it, so your own
looks stay out. `tools/friends/` has the text for your friends. It was tried on Linux; on Windows it has not run yet.
With `--server OpenMagic-online-windows.zip OpenMagic-online-linux.tar.gz`, the packages for hosts below, your friends can host games too. The
zip for a release is made that way.

Each release has three files, which always have the same names: this zip, and for whoever hosts a game `OpenMagic-online-windows.zip` and
`OpenMagic-online-linux.tar.gz`, which `package/package.py` in
[openmagic-stack-online](https://github.com/Xioshiva/openmagic-stack-online) makes. All three have the same version of the rules engine.

To publish a new version:

1. Write what is new into `tools/friends/RELEASE.md`, the text of its page, and merge that. What is in braces there gets filled in.
2. Under [Actions, Release](https://github.com/Xioshiva/openmagic-stack-3d-table/actions/workflows/release.yml), click
   **Run workflow**. Only the owner of this repository can, and nothing else starts it.

It takes the newest state of this repository, and of the server and the [web page](https://github.com/Xioshiva/openmagic-stack-web) the newest that has the
same rules engine. Then it builds the files, lets them play on Linux and on Windows, and publishes them only if all of that went well.
The link to the newest version always stays the same. A pull request that changes these steps runs everything but the publishing.

## Playing

- New to this? **First game** on the start screen deals two decks of easy cards and a first hand that is good to keep. A hint
  above the question says what you can do and why, the first times that it comes up, and when to save an instant for later.
- The **Format** on the start screen comes first: Commander, Standard, Modern and the other formats of real cards, with their
  sets and lists of banned cards. It decides how large a deck is, how many copies of a card and how much life, and
  which ready decks are offered to you and the bots. **My own list** takes any list, one card per line. In a format
  with commanders you choose below your list which of its cards leads it, unless the list already says so. The formats and
  the ready decks of real cards come from the engine, where a program brings them up to date after a new set.
- **More choices** has which cards to play with, the real ones or those that came with the engine, who begins, you or one of the
  others instead of somebody by chance, and how well the bots play.
  A bot that is [a program of its own](#a-bot-of-your-own) can be chosen there as well.
- **Save deck**, below your own list, keeps it with a name and its format. From then on it stands with the ready decks under
  **Your saved decks**, where you can change, rename or delete it. Each deck is a text file in `decks` in the program's folder
  for user files, so a newer version of the table still has them, and a list from somewhere else can be put there as well.
- **Each opponent has a deck of their own choice**: a ready one, one you saved, the same as yours, or something different each
  time. At a table with friends, **Change** beside a bot has the same choice.
- **Find cards for my deck**, below **My own list**, opens all cards with pictures: look for names, types or words on them, and
  choose colours, types and costs. Only cards that the format allows are there, unless you want the others. A click puts a card
  into the deck, the right mouse button takes it out, and the list at the side says what is still missing.
- Lists from other programs and websites work as they are, with set codes, foil marks and categories. Above the field, the table
  says what it read. From Archidekt and MTGTop8, which allow it, the table gets the deck itself: put the link to the deck there
  and press **Load**. For other sites, such as Moxfield, export the deck there, copy the list and paste it.
- Your hand lies at the lower edge of the screen, half hidden, and is as large in every view. Go there with the mouse and it
  slides up, and the card under the mouse is large enough to read. Under **Options**, **Size of my hand** makes it smaller or larger.
- After a mulligan that costs cards, press **Keep this hand** and click the cards for the bottom of your library. Click one again
  to take it back, or go **Back** and take another mulligan. Nothing counts before you press **End mulligan**.
- Cards that glow can be used now. Click one, or drag it from your hand to the table. If there is
  more than one way to use it, a menu opens.
- While you hold a spell from your hand, or point at a way to cast something in a menu, the lands that will be tapped for it are
  marked. They are exactly those that the automatic payment takes. With **Auto tap** off you pay by hand, and nothing is marked.
- A click on your commander in the command zone asks first whether you want to cast it, with its price and how much of that is
  for casting it again.
- Space presses the main button. A click on a later step, at the left, goes on to it. A click on the
  empty table ends the pause after what just happened.
- A turn is over when everybody at the table had theirs: turn 3 is the third one of each player.
- Enter passes until there is something to answer, or until the next turn. Shift + Enter passes the whole turn, also past
  what others cast and past your stops, and only asks you about blocks. Z takes back a spell that you are still paying
  for, or who fights whom. Who attacks or blocks is only settled by its button or Space, never by Enter.
- Mana that nobody has used yet floats over the life of its owner, as glowing marbles. A click on a land taps it, to get
  mana before you need it; one with more than one kind of mana, or another use, asks which. With T held down a click only taps
  for mana, and T pressed twice taps everything that gives mana for nothing, except creatures. Z takes back
  the last land that you tapped, until you do anything else. Mana is lost when a step ends, so the game waits for you while
  you could still use some, and the button says what you would lose.
- Click the name or the life of a player for a closer look: everything that they have on the table, flat, upright and as large as
  it fits. The names at the top lead to the others. **B** does the same for the player under the mouse, 4 to 8 for the others
  as the clock goes, and the button **Cards** for whoever you looked at last. Cards that you can use or choose now can be
  clicked there too, with the question and its buttons below. In a fight, whoever attacks you stands beside your own cards, so
  that you can block without going back, and **B** and the button show **Both sides**: the creatures of everybody in the fight,
  yours below those of the others.
- Under the large picture of a card you read what its short words mean, such as flying or scry. Whoever knows them can switch off
  **Explain words on cards** in the options.
- In a fight, whoever's turn it is, the game waits for you at every step in which you can use something: before anybody attacks,
  before and after blocks, and after the damage. The question says what has happened, and the button what comes next. If
  nobody attacks, it only waits before that.
- **Stops** are steps where the game always waits for you. Click the marks beside a step at the left, one for your
  own turns and one for your opponents'. A stop also interrupts going on to a later step or to the next turn. They
  stay for the next game.
- Your own turn never ends by itself: the game waits in the second main phase until you press **End turn**, also when there is
  nothing left that you could use. Going on to a later step or to the next turn says so too. To let it end by itself, switch
  off **Wait before my turn ends** in the options.
- With **Full control** on, the game asks you at every chance to act and passes nothing for you. Only paying mana for
  you still works. The switch is below the steps, and on F or Shift + Ctrl. Ctrl alone switches it on for the step that
  the game is in. It is off when a game starts.
- Your triggered abilities go on the stack by themselves, and what triggered first happens first. To choose the order
  yourself, switch off **Auto order triggered abilities** in the options. Targets are always asked for.
- Cards that you may play from elsewhere, such as the top of your library, lie beside those in your hand, with a word about
  where they come from. Cards that are only shown to you are in a small list at the left edge.
- When several copies of the same trigger wait on the stack, **Resolve all** lets them resolve one after the other, quickly.
  It stops as soon as something else comes that you could answer.
- When a triggered ability says "you may", **Always yes** and **Always no** answer it for the rest of the game, for all copies
  of that card. A trigger that came back can get **Always pass**, if you could answer it and it has no target. The options list
  these answers under Gameplay, where you can change them or be asked again. Full control asks about everything.
- To attack, click the creatures that shall attack, and then whom: a character, their life total, their part of the table, a
  planeswalker or a battle. Attackers step in front of whoever they attack, and above that player you read how much damage
  is coming. With only one player to attack, clicking the creatures is enough. Dragging a creature to its target works as well.
  **Attack with all** sends everybody at once, and with several players to attack there is one such button for each of them.
- Before you confirm an attack or blocks, the table shows how the fight would end, as the rules engine foresees it: a skull lies
  on every creature that would die, an empty one on those that may die or that somebody could block and kill, and beside a
  life total you read the damage and what is left. It knows nothing about hidden cards. The same is shown once blocks are made.
- To block, click a creature and then the attacker. Nothing is final before you press the button with the number of
  creatures: click one again to change your mind, take the last step back with **Undo** or Z, or **Start over**.
- Arrows show who fights whom and what a spell is aimed at. While you choose a target, an arrow goes from the spell or the
  card with the ability to your mouse, and to whatever a click would choose. A spell from your hand can be dragged onto its
  target too.
- While you have to choose something on the table, only what you can choose stays bright, and everything else goes dark.
- After an attack with creatures that have banding, click one, or drag it onto another one, to form a band. Those who
  fight together lie side by side, with a yellow arrow.
- A battle lies sideways in front of the player who protects it, because it is attacked there. ▼ is its defense.
- The power and toughness on a creature are as they stand now. Each number is green if it is more than what is printed, and red
  if it is less. After damage the toughness is what is left, in red.
- A card that phased out stays at its place, but is faded.
- If you control another player's turn, their hand lies open before you, and the question says for whom you decide.
- A companion lies in the corner of the command zone. Click it to put it into your hand.
- To aim at a player, click their character, their life total or their button.
- What the others cast, and their abilities, come close at the right for a moment, one after the other so that you miss none,
  and then stand large at the top right. They stay while you can answer them.
- While you choose a target or a mode for an ability, a card at the top right has nothing on it but what this ability does.
  Abilities on the stack look the same, with only the mode that was chosen.
- Spells and abilities that wait to resolve float over the middle of the table: the first one at the left, and the one that
  resolves next, "1st", at the right. Below each stands who it belongs to. If one counters another, an arrow goes from
  card to card, and below stands what will happen if nobody answers. What gets countered is dark and crossed out, and
  the question says it in words. What cannot be told, because somebody may still pay for it, is left open. In a fight
  they are smaller and above the table, because attackers stand in the middle.
- Click a graveyard, exile pile or command zone to look through it. Point at a card to read it: its large picture appears
  beside it, where it covers the least, and never over a life total or whoever fights, as long as there is other room.
- For scry and surveil, the cards lie side by side: drag them into the order you want, the left one is drawn first, or
  over to the bottom of the library or the graveyard. A click sends a card there, or back. Nothing counts before you press
  **Confirm** or Space. Other cards that go back in any order work the same way.
- When a spell shows you cards, such as somebody's hand, the game waits until you press **Done**.
- Hold Q or E to turn the view, or the right mouse button, which also tilts it. The middle one or W A S D move it, and the
  wheel goes closer. There are three views: the essential one, with which a game begins, the one from above and the one from
  your seat. **Options** can change with which one you begin. The small menu at the top right folds open to them, marks
  the one you have, and folds shut when the mouse has left it. Keys do the same: 1 is your seat, 2 the view from above, 3 the essential view. Changing the view changes
  nothing else: what you have begun, such as an attack, goes on.
- The essential view has a table of its own, which is as wide as your screen, with the island and its worlds around it and
  nobody in the way. Everybody has an equal part of it, like four who each take a quarter of a square table: you at the
  bottom left, and the others as the clock goes, as many as there are. In each part the lands lie at the outer edge and the
  creatures towards the middle, and the name, the hand and the life are at the left, next to the piles. All cards of
  everybody are equally large, also those on a library or a graveyard, and as large as they fit. Attackers stay where they
  are, and an arrow goes to the part of whoever they attack, where the damage stands below the life. The part of whoever's
  turn it is shines, and that of a player who is out turns grey.
- From your seat you look over the real table with the island, the characters and the room around it. Each player's cards are
  as large as their own part of the cloth allows, however many the others have. The library, the graveyard, the exile (once
  somebody has a card there) and the life total lie along the edges of it, and attackers meet in the middle.
- The view from above is the same table as from your seat, seen from the top, without the island, the characters and the
  room. Every card, pile and life total stays where it is when you change between the two, and only the camera moves. The table
  is as large as it can be without a card being under the steps, the buttons, the question or your hand.
- In the essential view and from above, what is on the stack lies where it covers the fewest cards, also beside the table if
  there is room, and not over what it aims at. The names with the sizes of the hands and libraries always show.
  The view does not turn or tilt there. The wheel goes closer to what is under the mouse, and the mouse buttons and W A S D then move
  the table.
  The words on the cards turn to where you look from.
- Every number of players has a table of its own shape: an hourglass for two, a clover for three, a compass for four, a
  flower for five and a crown for six, where you sit at its foot and three look at you from between its points. The start screen
  already shows the one for the number that you choose.
- The table is an island in the air with worlds between the players: a volcano, a pond with a village, crystals and a piece
  of night sky. With five there is one more, an old tree on a hill. Spells wake the world of their colour, and green ones
  also make everything bloom. A dragon goes from world to world, to the left of whoever's turn it is. None of this means
  anything to the game.
- If more play than the look has characters, some are there twice, the second time in other colours.
- Around it, unless a look of your own has a room, is a library among the stars: broken bookshelves, open books that shine
  and candles drift in the dark. Nothing of it comes between you and the cards, wherever you turn the view.
- A game begins with the island rising from below, a look at every player and the dealing of cards. A click or any
  key skips it. A game from the disk and another game with the same players have a shorter one.
- A star whale with its calf, an airship and a ring of stardust fly around the table. The ring takes the colour of what
  is cast. Until a game begins, cards fly in it too.
- Everybody's character holds as many cards as they have in hand, and only their backs can be seen. Yours too, when you look from
  another seat. The others look into them now and then and pull one up while they think.
- The dice are for your hands only: grab one and throw it. The worlds and the dragon are for that too: click them.
- The island grows with the game: beside every player stands a fir for each of their forests, a small volcano for each mountain,
  a palm in a pool for each island, wheat for each plains, a dead tree in a bog for each swamp, and old stones for other
  lands. What goes away sinks into the ground. The view from above shows none of it.
- Characters react to what happens: they knock on their chest when their large creature is there, strike the table when
  they lose one, start back from a great blow, clap a hand to their forehead when their spell is countered, and lean over the
  table to see a new commander. In the two views from above, a small face shows beside a name at the strongest moments.
- Large spells run over the whole table. From a mana value of 6 on, a circle of signs turns under the spell while it waits.
  When it happens, a wave runs out from it, and what it destroys breaks as the wave gets there: fire tears the cloth
  open, water runs in rings, darkness covers it, light falls in rays and vines grow. So does any other spell that destroys,
  hurts, makes or draws a lot at once. If it is countered, the circle breaks. All of it lies on the cloth, under the cards and the life totals.
- A commander has an entrance: its tray lights up when it is called, it drops from higher up than other creatures, crowns
  open around it on the cloth, and its name shows for two seconds, with how often it has come.
- Everybody's life is a fire in a bowl, in their colour. It burns lower the less life they have, flares up when that
  changes, and is out when they are.
- While you have to decide, and during a fight, everything around the table moves slower and shines less, so that the cards
  stand out. **Options** can switch that off.
- Letters rise from a creature that came this turn and cannot attack yet. Point at it to read why.
- The whole place, the fire and the runes at the edge of whoever's turn it is light up, and so does their name over the steps. The signs on the cloth show where the library, graveyard, exile and command zone go.
- Without a mouse: the left and right arrows go from card to card and on to the buttons, Enter uses one, and
  Escape opens the options or closes what is open. In menus all arrows work. F11 is for the full screen. A gamepad
  should work the same way, with its cross and buttons, but nobody has tried one yet. All keys have names in the
  project settings, under Input Map.
- Point at a character, a life total or a library to see the name of that player and how many cards they have in hand
  and library. Otherwise nothing is written about them, except for what the table does not show: poison, counters,
  damage from commanders, and their life while something hides its fire. Whoever chooses with the keyboard
  sees names and numbers for everybody.
- Cards face their owner, as on a real table, and numbers on them face you, larger the farther away they are. **Options** can turn all cards to you.
- Cards show their keywords: what flies hovers over the cloth on small wings, and at the left edge of the card are a
  bull for trample, a skull for deathtouch, a heart for lifelink, a sword for first strike and two for double strike, a
  flash for haste, an eye for vigilance, a shield for hexproof, a star in a ring for ward, a diamond for indestructible,
  an angry face for menace, a bow for reach and a tower for defender. They show while they matter: what is for fights
  from the beginning of combat to its end, haste for who came this turn until the attack, indestructible for who fights,
  is damaged or aimed at, and hexproof and ward always. Point at a card to see all that it has. More happens at the
  moment itself: wings open, a
  creature that tramples tears the ground as far as the player behind the blocker, poison runs over what was touched,
  life flows to whoever gains it, a blade cuts before the others strike, streaks stay behind who attacks on the turn it
  came, an eye opens on who attacks without tapping, jaws close around what one alone cannot block, a net catches what
  flies, a wall rises, letters stand around who has ward until a bolt hits whoever does not pay, and what cannot be
  destroyed turns to steel. When you choose a target, a shield stands over what hexproof keeps from you.
- What a card has for a while or under a condition, such as "Indestructible" or "Can't be blocked", is written on it until
  it is over, and stands after "Now" beside its large picture.
- The others look at what happens: at cards that are played, at each other, at their own hand, and at a card that you
  drag over the table.
- Whoever is out of the game takes fright, sinks down with their face in their hands and weeps, while their fire goes out
  and their cards lie before them. The others look at them for a moment, and the game goes on at once. Without **blows,
  sparks and the shaking view** in the options they only sink down. From above, where nobody sits, their picture weeps over
  their part of the table instead, and so does your own when you are out. The small one beside your name mourns as well.
- When a game is over, you see who won, who dealt the most damage and with what, the biggest creature and the longest turn.
  **Draw a card** turns up the next card that you would have drawn, as often as you like, and **Reveal my hand** shows your hand and these
  cards to everybody. Bots show theirs when you ask. It changes nothing about the game, and the cards lie on the table as well.
- The little face at the top right, or **G**, opens a wheel with eight feelings, such as "Nice!", "Oops" or "Good game". Click one,
  and your character acts it out with the words above their head. The others do the same for theirs, and a bot may answer.
  Three come at once, and then one every four seconds. Below the wheel you can mute each of the others: then you see nothing
  more of what they feel or write, and they do not hear of it.
- **Journal**, also on J, tells everything that happened so far, with the time, the turn and the step: what was drawn,
  tapped, cast, countered, attacked with and lost. Point at the name of a card to see it. You can search, leave out kinds
  of things or players, copy it all, or save it as a text file, in `journals` in the program's folder for user files. It
  only tells what you were allowed to see, and a saved game keeps it.
- **Options** has three pages. **Gameplay** sets whether mana is paid for you (Auto tap), whether your triggers are put in order for you, whether the steps of the turn
  are shown (also on L), whether everyone's cards face you (they do at first), how often you are asked, the pace and the size of your hand, and lists all keys, by
  the names that they have on your keyboard. **Audio** has the volume of everything, the music, the effects and the room,
  and whether the table is heard while you use another window.
- **Graphics** has the full screen, blows, sparks and the shaking view, a switch each for the characters' reactions, the waves of
  large spells, the entrance of commanders and what grows for the lands, and three levels. You can change each part
  yourself: how large the table is drawn before it is stretched to the window, smooth edges, fur, shadows, light, scenery,
  keywords on cards, and pictures a second. The first start is on Low. If the program or the computer stopped without closing the table, the next start is on Low too, and
  says so. While you use another window, the table draws 30 pictures a second.
- The game is saved once a turn, and the start screen goes on with it. **Options** also saves a game under its
  own name. Saves are in `records` in the program's folder for user files, and hold everyone's hidden cards.

## Playing with others

**With friends** on the start screen leads to a table for two to six people and bots. The game itself runs on a server from the repository
[openmagic-stack-online](https://github.com/Xioshiva/openmagic-stack-online), on the computer of whoever hosts.

- **Host a game** starts that server and opens a table on it. From then on, everybody in your home network can reach it, but behind a usual router
  nobody from the internet. Windows may ask once whether it may: yes for private networks. It ends when you close the table, which asks you first if
  others are there, and also when you leave the room and nobody else is in it. **On another server** opens a table on one that somebody
  else runs, or that you started yourself, such as one for the internet.
- At your table you have three things to do. **Copy the invitation** and send it to your friends: one line such as
  `http://192.168.1.20:7777/#room=KXP7QD`. Choose your deck, and under **Rules** the format and the time limit. Then look who
  is at the table: **Add a bot** fills a seat, and its deck can be changed. Once everybody is ready, the large button begins the game.
- **Join a friend**: paste the invitation and press **Join**. Nothing else is needed, and other words around it do no harm. In a browser, the
  same line opens the game of that server without the table.
- The table looks for addresses at which others find this computer, and tries them. If there are more than one, you choose. If none
  answers, the server lets in only this computer, and the table says so.
- Everybody sees who is at the table, as what character, with which deck, and whether they are ready. Until the game begins, everybody can take another
  deck, character or name. With another deck one has to say again that one is ready, and so does everybody when the host
  changes the rules.
- After a game all of you are at the table again for the next one. **Leave** gives your seat to somebody else.

During a game:

- The game is the same as on your own computer, with all your settings, stops and answers to triggers. The server knows
  the rules and everybody's cards, and tells you only what you may see.
- At the top right you write to the others, turn on your microphone, and see the time that is left if there is a limit. If
  somebody loses the connection, the host can let a bot play for them until they are back.
- The host can set a **time limit** under **Rules**. There is none at first. It has a time for each decision and some
  to spare for the whole game. When somebody takes too long, a fuse burns before their cards, and after it a red one for their
  spare time, with the seconds at its flame. At its end the game passes for them, or attacks and blocks with nothing more.
  Where the rules want something else, such as a target, a bot decides it. Nobody loses by that alone.
- **The microphone** makes your character's mouth move when you speak. Nobody hears you: only how loud you are leaves the
  computer, as a number. It is off at the beginning of every game until you turn it on, unless you choose otherwise in the
  options, under Audio.
- **Show who talks on Discord** is there for the host, in the room and in the corner during a game. After that, type `/listen` to the Discord
  bot of openmagic-stack-online, and the mouths follow the voices in your voice channel. Nobody needs the microphone of the table then. The
  bot finds the room through a file that only you can read, `openmagic-stack/room-for-discord.txt` in the folder where your system keeps
  the data of programs. It is gone when you leave the room or close the server, and after that the bot needs the button and `/listen`
  again. If the bot runs on another computer, press the button a second time: it copies a key to paste after `/listen`.
- The server keeps the game. If your connection breaks, the table gets it back by itself. You can also leave, or close the
  program, and go on later: **Back to your game** is at the top of the start screen then. If you were the host, that starts the server
  again, and the others come back by themselves. It keeps its rooms in `online-rooms` for 30 days. What is needed for that is in `online_seat.json` in the program's folder for
  user files: whoever has this file can play in your place, so give it to nobody. It is there only while a game goes on.
- What the others call themselves and write is shown as plain text.

## Make it yours

The screens are scenes that you can open in the Godot editor: `main.tscn` and, in `view/`, `hud.tscn` (everything flat
while playing), `start_screen.tscn`, `name_plate.tscn`, `summary.tscn`, `card_list.tscn`, `order_view.tscn`, `game_menu.tscn`,
`journal_page.tscn` and `life_token.tscn`. Their colours, fonts and buttons are in `view/theme.tres`. The frames, buttons and signs in it
are drawings in `view/ui` (SVG), which stay sharp at every size: open them in any drawing program. `view/polish.gd` adds what
moves: stars and a glint on the panels, gold on the titles, and buttons that rise. Parts with a `%` in front of their name are
used by the scripts: move and restyle them, but keep their names. To use screens of your own, give them to the node
`Main` in `main.tscn`, under Hud Scene and Start Scene. The table, the room, the characters and the cards are made
while the program runs, from a look.

Nothing here is needed by the engine, and the parts do not need each other more than this:

| Part | What it does | To change it |
|---|---|---|
| `looks/` | The room, table, characters and card backs | Add a folder with a `look.json`, see [its README](looks/README.md), or extend `Look` |
| `looks/library.gd` | The library among the stars, which is the room of a look without one: the sky, and how many shelves, books and candles there are | Change the numbers at the top, the shapes in `Shelf` and `Maker`, or the colors in `SKY` |
| `looks/table_shape.gd` | The shape of the table for each number of players: its outline, who sits where, and where cards, piles and worlds are | Change the corners and places of a shape, or add one; `test/parts.gd` tells what does not fit |
| `looks/board.gd` | The cloth with its band of runes, and the island around it | Change which worlds there are, or return another scene from `table` in your `Look` |
| `realms/island.gd` | The shape of the land and what it is made of | Change `reach` and `height`, or the shader |
| `realms/realm.gd` | A world between two players: `volcano.gd`, `lagoon.gd`, `crystals.gd`, `heavens.gd` and `grove.gd` | Extend `Realm` and name it in `board.gd` |
| `realms/around.gd` | What flies around the island: a ring of cards and stardust, `whale.gd`, `airship.gd`, the small islands of `islet.gd`, northern lights, constellations and the circle on the floor | Change `way`, `CARDS` and `FIGURES`, or leave it out in `board.gd` |
| `realms/calm.gd` | Makes all of this slower and darker while the player has to look at the cards | Change `PACE` and `LIGHT`. Make the shaders of your own world with `Calm.shader` |
| `realms/growth.gd` | What stands on the island for every land in play | Change `kind_of`, `LARGE` and `MOST`, or the shapes at its end |
| `realms/dragon.gd`, `realms/garden.gd` | The dragon, and what grows on the island | Change its way and colours, or leave them out in `board.gd` |
| `looks/cloth.gd` | Velvet with a woven pattern and a border of gold thread | Change the shapes in its shader |
| `packs/` | Cards and ready decks | Extend `CardPack3D` and add it to `all` |
| `packs/deck_sites.gd`, `view/deck_import.gd` | Websites with decks, and the field for a link to one. Nothing is loaded before you press the button | Add a site to `ALL`, or leave the second one out in `start_screen.gd` |
| `view/pictures.gd` | Looks up card pictures on Scryfall, for all decks before a game starts, and keeps them | Leave it out for text cards |
| `sounds/` | Every sound as a file, made from free recordings | Put your own files there, name some under `sounds` in your look, or change the recipe, see [its README](sounds/README.md) |
| `view/sounds.gd` | Plays them, lets many that come at once run after each other, and gives every button its click | Change `IN_LINE` and `HUSHED` |
| `view/music.gd` | Makes up quiet music while it plays | Change the chords, or leave it out in `sounds.gd` |
| `view/signs.gd` | The signs for mana, as letters of a font: our own, or others that somebody gives it | Change the shapes, or give it your own drawings with `Signs.use` |
| `view/mana_symbols.gd` | Gets the official signs for mana from Scryfall, once, and keeps them beside the card pictures | Leave it out for our own signs |
| `view/scryfall.gd` | Asks Scryfall, with the pauses that it wants | Reuse it for anything else from there |
| `view/portraits.gd` | Round pictures of the characters, from a picture of each face | Take them with `looks/take_portraits.gd`, see [the README of looks](looks/README.md) |
| `view/table_layout.gd` | Where cards lie, and how big they are | Change how rows are laid; the zones are in `looks/table_shape.gd` |
| `view/hand_view.gd` | Your own hand on the screen, seen by a camera of its own | Change its sizes, at the top |
| `view/table_story.gd` | Sounds, blows, sparks, faces and words for what happens | Change what an event does |
| `view/spectacle.gd`, `looks/surge.gd` | Large spells: which are large, the circle and the wave on the cloth | Change `LARGE` and `MUCH`, how long the game waits for them in `WAITS`, or the patterns in `surge.gd` |
| `view/entrance.gd`, `view/herald.gd` | The entrance of commanders: crowns on the cloth and the name | Change their sizes and times at the top, and `DROPS` in `spectacle.gd` |
| `view/reactions.gd`, `view/mood.gd` | What events mean to everybody at the table, and the small face for the views from above | Change `judge`, `LEAST` and `LASTS`. What characters do is in `REACTIONS` in `looks/table_character.gd` and `HABITS` in `looks/idle.gd`; a new one needs a face `mood_….svg` in `view/ui` |
| `view/attention.gd` | What every character looks at, each with a mind of their own | Change how likely each thing is, or call `notice` when something happens |
| `view/opening.gd` | How a game begins: the island rises, everybody is shown and the cards are dealt | Change its times, or set `openings` in `main.gd` to `NEVER` |
| `view/curtain.gd` | The night sky that hides what is not ready yet, and burns away | Change its shader |
| `view/last_picture.gd` | The old view, which fades away over the new one | Change how long it takes |
| `looks/arm.gd` | Bends an arm of a skeleton to a point, never further than a wrist goes, and closes its fingers around cards | Reuse it with any skeleton that has the bones in [the README of looks](looks/README.md) |
| `looks/idle.gd` | What characters do who hold no cards or wait: how their hands lie, and habits such as stretching, scratching or nodding off | Add to `POSES` and `HABITS`, or set `rest` in your look |
| `looks/tears.gd` | Tears that fall from the eyes of whoever is out of the game | Change their size and how they fall, or `give_up` in `table_character.gd` for the rest of it |
| `view/sorrow.gd` | The weeping picture of whoever is out, for when their character is not to be seen | Change how long it stays, or its shader in `view/ui` |
| `looks/dye.gd` | Gives a character other colours when it sits at the table a second time | Change its shader, or the colours under `again` in your look |
| `looks/gaze.gd`, `looks/eyes.gd` | How eyes jump, rest and blink, and how the head follows | Change `temper` in your look |
| `view/payment_marks.gd` | Which cards are marked because they will be tapped for what the player is about to cast | Take it out of `table_view.gd`, or ask `payment` of `TableGame` for something else |
| `view/table_input.gd` | Mouse, keyboard and gamepad over the table | Reuse it, or drive `TableView` in another way |
| `view/places.gd` | Everybody's place on the cloth and the signs for the piles | Change the shader, or leave it out in `table_view.gd` |
| `view/quarters.gd` | The board of the essential view: everybody's part of the screen, and what lies where in it | Change the sizes at the top, which are in pixels, and how far the camera leans |
| `view/wide_table.gd`, `looks/wide_shape.gd` | The table of the essential view, as wide as the screen, and its light | Change the lamp and the air, or where the worlds are |
| `view/from_above.gd` | The view from above: how close the camera can be so that nothing covers a card, and where the names go | Change what else is on the screen, at the top of the file, and how large a name is |
| `view/effects.gd` | Numbers, sparks and dust | Change it, or leave out the calls in `table_story.gd` |
| `view/game_menu.gd`, `view/option_list.gd` | The options: the first page, and what is on the others | Add a line to a page, and its setting to `_settings` in `main.gd` |
| `view/mana_pool.gd`, `view/floating_mana.gd` | The marbles of floating mana, and tapping for it with T | Change the colors and the size at the top |
| `view/shortcuts.gd` | The keys for passing, taking back, showing the steps and the journal | Change them under Input Map, or leave it out in `main.gd` |
| `view/stop_marks.gd` | The marks for stops and the switch for full control | Leave out `offer_stops` in `main.gd` |
| `view/target_signs.gd` | The rings in front of characters that can be clicked | Change its shader, or leave it out in `table_view.gd` |
| `view/view_menu.gd` | The menu that folds open to the views of the table | Add one in `_ready`, and what it does to `look_from` in `table_view.gd` |
| `view/zzz.gd` | Letters that rise from creatures with summoning sickness | Change its shader, or leave it out in `card_3d.gd` |
| `view/card_powers.gd` | Which keywords the table shows with signs and effects, read from what the engine says about a card, and in which steps they matter | Add one to `BITS`, and to `FOR_FIGHTS` if it is for fights |
| `view/keyword_signs.gd` | The signs at the edge of a card, its wings, and the mist, light and cracks around it, all drawn by one shader | Add a colour, a shape in `icon` and, if it has any, something in `around` for each new one, or leave it out in `card_3d.gd` |
| `view/keyword_moments.gd` | What happens when a keyword matters: wings open, poison runs over a card, a blade cuts, an eye opens, a shield closes, and one more for each of the others | Change the shaders, or leave out the calls in `table_story.gd` |
| `view/card_drawer.gd` | Draws cards as text, with an own sign for each type | Change the drawing |
| `view/quality.gd` | The parts of the graphics, and what Low, Medium and High mean | Change the levels, or hide things of your own with `Quality.only(node, "scenery")` |
| `looks/model_loader.gd` | Reads glTF files while the program runs, with smaller pictures and simpler shapes for far away | Reuse it in any Godot project |
| `view/` | Cards, camera, layout, buttons | Draw `TableGame.state` your own way |
| `game/saves.gd` | Saved games on the disk | |
| `game/saved_decks.gd` | The player's own decks on the disk | |
| `game/journal.gd`, `view/journal_page.gd` | Puts the engine's events into words with their time, and the page that shows them | Change the words in `_tell`; the first one works without the page |
| `game/highlights.gd`, `view/summary.gd` | What stood out in a game, and the screen at its end | Count something else in the first one, and show it with `_moment` in the second |
| `game/emotes.gd`, `view/emote_wheel.gd`, `view/speech_bubble.gd` | The feelings that players can show, the wheel to choose one, and what stands above a head | Add a word to `WORDS`, its face `emote_….svg` to `view/ui`, and what characters do to `EMOTES` in `looks/table_character.gd` |
| `game/fuse.gd`, `view/turn_rope.gd` | Whose time runs short, and the fuse that burns before them | Change when it begins in the first one. The limits to choose from are `CLOCKS` in `online_room.gd` |
| `view/last_cards.gd` | After a game: the cards that would have come next, and the hands that players show | Leave it out in `summary.gd` |
| `view/free_room.gd` | Where something large covers the least that matters, for the picture of a card and for the stack | Reuse it, it only knows rectangles |
| `game/forecast.gd`, `view/stack_tag.gd` | What will be countered if nobody answers, and the words below the cards on the stack | Reuse the first one; it only reads the engine's view |
| `game/gained.gd` | What a card has now beyond what is printed on it, in words | Change the words, or leave it out in `table_view.gd`, `board_page.gd` and `Wording.all_about` |
| `game/keywords.gd` | What the short words on cards mean | Put the words of your own cards there, or leave it out with `Hud._explain` |
| `game/guide.gd` | The hints of the first game | Change them in `HINTS` |
| `view/board_page.gd` | A closer look at one player: their cards, flat and large, and the question below | |
| `view/card_finder.gd`, `packs/deck_builder.gd` | The window to find cards for a deck, and what a click does to the deck. The engine does the searching | Leave out the button `Find` in `start_screen.tscn` |
| `game/stops.gd` | The steps where the player wants to be asked | |
| `game/answers.gd` | What the player always answers to a triggered ability | |
| `online/` | The connection to a game server, a `TableGame` that the server plays, and mouths that follow a voice | Change it in `clients/godot/online` of openmagic-stack-online, and copy it here |
| `view/ways_in.gd`, `view/online_room.gd`, `view/seat_row.gd`, `view/name_tags.gd` | On the start screen: the ways to friends, the room in which they meet, and the names over their heads | Change them, or take the buttons `How` out of `start_screen.tscn` |
| `view/invitation.gd` | The line that leads friends to a room, and the addresses at which they find this computer | Reuse it, it only needs `OnlineClient.PORT` |
| `view/online_bar.gd`, `view/discord_button.gd` | What stands in the corner during a game with others | |
| `online/home_server.gd` | Starts and ends the game server of whoever hosts | Change its ports and folders at the top |
| `online/discord_note.gd` | Shows the host's Discord bot which room to listen for | |
| `game/table_game.gd` | Runs a game: messages, bots, when to ask the player | Reuse it; it knows nothing about the screen |
| `engine/` | The engine as the Godot class `RulesEngine`. A card that did not change is the same dictionary in the next answer, so `is_same` tells what to draw anew | Reuse it in any Godot project |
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

## A bot of your own

A bot can be a program in any language, on your own computer. It talks as in "Your own bot in any language" of the engine's
[docs/BOTS.md](https://github.com/Xioshiva/openmagic-stack/blob/main/docs/BOTS.md): one line of JSON for each decision on its
standard input, and one line back, with the number of an option or with `rules` for the engine's bot to decide. Give it a folder
of its own in `bots`, in the table's folder for user files (on Windows `%APPDATA%\Godot\app_userdata\Card Table 3D\bots`), with a
`bot.json`:

```json
{"name": "think ahead", "program": "my_bot", "arguments": [], "most_players": 2}
```

`name` is what the start screen shows after "Opponents". `program` is a file in the same folder; on Windows `.exe` may be left out.
Everything but these two may be missing.

- The table asks it in the background and goes on drawing, so it may think for a while. After a minute without an answer, or if it
  stops, a bot of the engine plays on in its place, and a line above the question says so.
- It is only started if you chose it on the start screen. A saved game goes on with it only while it is still chosen there, and
  games with others never start it.
- It should end when its input closes. The table closes it when the game is over or you leave, and it is also
  closed if the table crashes.
- It has no window, and gets only the time of the processor that the table and other programs leave.
- With `"guess": true` each question also has a `guess`, for bots in Rust that play on in their head: a whole `Game`, in which
  all cards that the bot can't see were dealt anew. It knows the other decks, but never where the cards are. Such a bot has to
  be built with the same commit of the engine as the table, and names it: `"engine": "..."`, in full as in `engine/Cargo.toml`.

## Tests

```sh
godot --headless --path . --script res://test/parts.gd                  # the parts that decide something, no picture
godot --headless --path . --script res://test/play.gd                   # whole games, no picture
godot --headless --path . --script res://test/online.gd -- PATH_TO_SERVER  # a game server and the whole table, no picture
godot --path . --script res://test/watch.gd -- /some/folder 3 0 100     # plays on the table and saves pictures
```

The first two run on GitHub for every pull request, on Linux, and the first one on Windows, too. The third one needs the program `online-server` from
openmagic-stack-online under this name, and takes a minute. Everything with a picture was only tried on
Windows so far. On a Linux computer without a screen, `watch.gd` should work with a virtual one and Mesa's
software drawing, `xvfb-run -s "-screen 0 1600x900x24" godot --rendering-method gl_compatibility …`; nobody has tried
that yet.

This repository holds no card art and no official symbols. Please keep it that way.

## A newer engine

The engine changes often, so `engine/Cargo.toml` names the commit that the table works with, five times. To move on,
write the new commit there, build, and run the tests. The server and the web page need the same one, so they move first. A saved
game is the list of all choices. Most of them go on with a newer engine. If a rule or a card changed so that the choices lead
somewhere else, the table says that the game cannot go on.

To try the table with a copy of the engine that you are changing, tell cargo where it is, in a file `.cargo/config.toml` in
this folder. It stays out of git. Cargo then also changes `engine/Cargo.lock`; leave that out of your commits.

```toml
[patch."https://github.com/Xioshiva/openmagic-stack"]
rules-bots = { path = "../openmagic-stack/crates/bots" }
rules-cards = { path = "../openmagic-stack/crates/cards" }
rules-core = { path = "../openmagic-stack/crates/core" }
rules-formats = { path = "../openmagic-stack/crates/formats" }
rules-session = { path = "../openmagic-stack/crates/session" }
```

## License

[GPL-3.0-or-later](LICENSE), with the [notice](NOTICE.md) about Wizards' content. This project was part of the
[engine's repository](https://github.com/Xioshiva/openmagic-stack) until the end of 2026, and older commits mention files there.
