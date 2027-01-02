//! The engine for Godot. It has no rules of its own: it passes on the messages of
//! `docs/SESSION.md` in the engine's repository, as dictionaries instead of JSON text.

use godot::prelude::*;
use rules_bots::Agent;
use rules_cards::{CardPack, JsonCards};
use rules_core::*;
use rules_formats::{builtin, CardIndex, CardSearch, Deck, DeckRules, Format};
use rules_session::{ErrorCode, Record, Refusal, Request, Response, Seat, Session};
use serde::{de::DeserializeOwned, Serialize};
use serde_json::Value;
use std::collections::BTreeMap;
use std::path::Path;
use std::sync::Arc;
use std::time::{Duration, Instant};

mod programs;
mod values;

struct Rules;

#[gdextension]
unsafe impl ExtensionLibrary for Rules {}

type Outcome<T> = Result<T, String>;

struct Running {
    session: Session,
    bots: Vec<Option<Bot>>,
    /// Why a bot of the player doesn't play although a seat asks for it.
    missing: Option<String>,
}

enum Bot {
    Engine(Box<dyn Agent>),
    Program(programs::Program),
}

/// What a bot did when it was its turn to decide.
enum Done {
    /// Nothing: somebody else has to, or the game is over.
    Nothing,
    /// Nothing yet.
    Thinks,
    Passed,
    Chose,
}

/// The cards in use and one game with them.
///
/// Methods that can fail return an empty value then, and `problem` says why.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct RulesEngine {
    /// What went wrong in the last call. Empty if nothing did.
    #[var]
    problem: GString,
    /// Whether the last `run_bots_on` changed nothing but who has to decide.
    #[var]
    only_passed: bool,
    /// Whether the last `run_bots_on` ended because a bot that is a program of its own still thinks.
    #[var]
    thinking: bool,
    /// The bot of the player that may play, one of `own_bots`. No other program is ever started, whatever a setup or a saved
    /// game says.
    #[var]
    chosen_bot: GString,
    /// The player's bots, as the last `own_bots` found them.
    own: Vec<programs::Found>,
    #[init(val = rules_cards::starter_db())]
    db: Arc<CardDb>,
    #[init(val = builtin())]
    formats: Vec<DeckRules>,
    /// For finding cards, as soon as somebody does.
    index: Option<CardIndex>,
    game: Option<Running>,
    kept: values::Kept,
}

#[godot_api]
impl RulesEngine {
    /// The original cards that come with the engine.
    #[func]
    fn use_starter_cards(&mut self) {
        self.db = rules_cards::starter_db();
        self.formats = builtin();
        self.index = None;
    }

    /// The real Magic cards that the engine can play: names and rules, no text or pictures. They bring the formats with
    /// their sets and ban lists.
    #[func]
    fn use_real_cards(&mut self) {
        self.db = rules_cards::full_db();
        let formats = rules_formats::formats(rules_cards::MAGIC_FORMATS, rules_cards::MAGIC_POOLS);
        self.formats = self.note(formats).unwrap_or_else(builtin);
        self.index = None;
    }

    /// Your own cards: a JSON list as in the engine's `docs/CARD_FORMAT.md`, or a text with one card per line.
    #[func]
    fn use_cards(&mut self, text: GString) -> bool {
        let text = text.to_string();
        let db = if text.trim_start().starts_with('[') {
            rules_cards::build_db(&[&JsonCards(&text)]).and_then(|db| db.check().map(|_| db))
        } else {
            rules_cards::build_db(&[&CardPack::new(text)])
        };
        let Some(db) = self.note(db) else {
            return false;
        };
        self.db = Arc::new(db);
        self.formats = builtin();
        self.index = None;
        true
    }

    /// The names of all cards and tokens. The position is the `card` number in views and events.
    #[func]
    fn card_names(&self) -> PackedStringArray {
        self.db.names().map(|(_, n)| GString::from(n)).collect()
    }

    /// The definition of one card.
    #[func]
    fn card(&mut self, name: GString) -> VarDictionary {
        let name = name.to_string();
        let found = self.db.find(&name).ok_or_else(|| format!("{name} is not a known card"));
        let card = found.and_then(|id| self.db.read(id)).map(|c| dictionary(&**c));
        self.note(card).unwrap_or_default()
    }

    /// The formats for the cards in use.
    #[func]
    fn formats(&self) -> VarArray {
        list(&self.formats)
    }

    /// The engine's ready decks of real cards that a format allows: lists by name.
    #[func]
    fn ready_decks(&mut self, format_id: GString) -> VarDictionary {
        let mut out = VarDictionary::new();
        let format = self.format(&format_id.to_string());
        if let Some(format) = self.note(format) {
            for (name, list) in format.ready_decks(rules_cards::MAGIC_DECKS, &self.db) {
                out.set(name, list);
            }
        }
        out
    }

    /// What the keywords that are data do, in a sentence or two: `{name: text}`.
    #[func]
    fn keywords(&self) -> VarDictionary {
        let all: BTreeMap<_, _> = rules_core::keyword_table().map(|k| (k.name, k.text)).collect();
        dictionary(&all)
    }

    /// Names of the bots a seat can have, the best one first.
    #[func]
    fn bots(&self) -> PackedStringArray {
        rules_bots::NAMES.iter().map(|n| GString::from(*n)).collect()
    }

    /// The bots that are programs of their own: a folder with a `bot.json` for each, in this folder. `[{"id", "name",
    /// "most_players", "problem"}]`, where a seat's `bot` is the `id`, and `problem` says why one can't play. It starts nothing.
    #[func]
    fn own_bots(&mut self, folder: GString) -> VarArray {
        self.own = programs::find(Path::new(&folder.to_string()));
        list(&self.own)
    }

    /// What is wrong with such a bot in this game, or nothing. A bot of the engine plays on in its place.
    #[func]
    fn bot_trouble(&self) -> GString {
        GString::from(&self.game.as_ref().and_then(Running::trouble).unwrap_or_default())
    }

    /// Turns a text deck list into the deck that a seat needs.
    #[func]
    fn parse_deck(&mut self, text: GString) -> VarDictionary {
        let deck = text.to_string().parse::<Deck>().map(|d| dictionary(&d));
        self.note(deck.map_err(|e| e.to_string())).unwrap_or_default()
    }

    /// Reads a deck list from another program or website, with the cards in use:
    /// `{"deck", "list", "name", "unknown", "notes"}`, see the engine's `docs/FORMATS.md`.
    #[func]
    fn import_deck(&self, text: GString) -> VarDictionary {
        dictionary(&rules_formats::import(&text.to_string(), &self.db))
    }

    /// Everything wrong with a deck: `[{"card", "message"}]`.
    #[func]
    fn check_deck(&mut self, format_id: GString, deck: VarDictionary) -> VarArray {
        let problems = read::<Deck>(&deck.to_variant())
            .and_then(|deck| Ok(list(&self.format(&format_id.to_string())?.check(&deck, &self.db))));
        self.note(problems).unwrap_or_default()
    }

    /// The deck with each of its cards that can lead it in this format: `[{"deck", "list"}]`. What it says itself comes
    /// first, and then those that the other cards fit best.
    #[func]
    fn with_leaders(&mut self, format_id: GString, deck: VarDictionary) -> VarArray {
        #[derive(Serialize)]
        struct Led {
            list: String,
            deck: Deck,
        }
        let decks = read::<Deck>(&deck.to_variant())
            .and_then(|deck| Ok(self.format(&format_id.to_string())?.with_leaders(&deck, &self.db)));
        let led = decks.map(|all| {
            let all = all.into_iter().map(|deck| Led {
                list: deck.to_string(),
                deck,
            });
            list(&all.collect::<Vec<_>>())
        });
        self.note(led).unwrap_or_default()
    }

    /// The names of all tokens that these cards can make, and of what they can meld into.
    #[func]
    fn tokens_of(&self, names: PackedStringArray) -> PackedStringArray {
        let mut todo: Vec<CardId> = names
            .as_slice()
            .iter()
            .filter_map(|n| self.db.find(&n.to_string()))
            .collect();
        let mut found = BTreeMap::new();
        while let Some(id) = todo.pop() {
            let Ok(card) = self.db.read(id) else {
                continue;
            };
            let mut texts = vec![];
            collect_tokens(&serde_json::to_value(&**card).expect("plain data"), false, &mut texts);
            for text in texts {
                if let Some(id) = self
                    .db
                    .find(&text)
                    .filter(|id| self.db.is_token(*id) && !found.contains_key(id))
                {
                    found.insert(id, text);
                    todo.push(id);
                }
            }
        }
        found.values().map(GString::from).collect()
    }

    /// The deck as a text list.
    #[func]
    fn write_deck(&mut self, deck: VarDictionary) -> GString {
        let text = read::<Deck>(&deck.to_variant()).map(|deck| deck.to_string());
        GString::from(&self.note(text).unwrap_or_default())
    }

    /// Prepares up to this many more cards for `find_cards` and returns how many are left then. All of them together
    /// take about half a second, too long for a single picture.
    #[func]
    fn read_cards(&mut self, cards: u32) -> u32 {
        self.index().read(cards as usize) as u32
    }

    /// One page of the cards that fit: `{"total", "cards": [{"name", "cost", "types", "stats", "text", "colors",
    /// "identity", "mana_value"}]}`. What a search can say is in the engine's `docs/FORMATS.md`, "Finding cards".
    #[func]
    fn find_cards(&mut self, search: VarDictionary) -> VarDictionary {
        let found = read::<CardSearch>(&search.to_variant()).and_then(|search| {
            self.index();
            let index = self.index.as_mut().expect("it was just made");
            index.find(&search, &self.formats)
        });
        self.note(found).map(|f| dictionary(&f)).unwrap_or_default()
    }

    /// Starts a game from `{"format", "seed", "seats": [{"name", "deck", "bot"}]}`. With `first_player`, that seat begins,
    /// and without it somebody by chance.
    #[func]
    fn start(&mut self, setup: VarDictionary) -> bool {
        // The bots of the last game end first.
        self.game = None;
        let started = self.begin(&setup.to_variant());
        self.keep(started)
    }

    /// Goes on with a game from `record`.
    #[func]
    fn start_from_record(&mut self, record: GString) -> bool {
        self.game = None;
        let started = serde_json::from_str::<Record>(&record.to_string())
            .map_err(|e| e.to_string())
            .and_then(|r| Session::from_record(self.db.clone(), &r))
            .and_then(|s| self.with_bots(s));
        self.keep(started)
    }

    /// The game so far as JSON text, for saves and replays. It gives away hidden cards.
    #[func]
    fn record(&self) -> GString {
        let text = self.game.as_ref().map(|g| serde_json::to_string(&g.session.record()));
        GString::from(&text.and_then(Result::ok).unwrap_or_default())
    }

    /// Answers a request from the player in this seat, see the engine's `docs/SESSION.md`. Do not change the cards in the
    /// answer: those that stay the same are the same dictionaries in the next one.
    #[func]
    fn handle(&mut self, seat: u8, request: VarDictionary) -> VarDictionary {
        let request = read::<Request>(&request.to_variant());
        let answer = match &mut self.game {
            Some(game) => Ok(match request {
                Ok(request) => {
                    let answer = game.session.handle(PlayerId(seat), request);
                    game.rest();
                    answer
                }
                Err(message) => Response::Error(Refusal {
                    code: ErrorCode::BadRequest,
                    message,
                }),
            }),
            None => Err("no game was started".to_string()),
        };
        match self.note(answer) {
            // Only these have cards, so others must not make us forget them.
            Some(answer @ Response::Update(_)) => values::answer(&answer, &mut self.kept).try_to().unwrap_or_default(),
            Some(answer) => dictionary(&answer),
            None => VarDictionary::new(),
        }
    }

    /// Seat that has to decide, or -1 when the game is over.
    #[func]
    fn waiting_for(&self) -> i64 {
        let seat = self.game.as_ref().and_then(|g| g.session.waiting_for());
        seat.map_or(-1, |p| p.0.into())
    }

    /// Lets bots decide until a person has to, the game is over, or `limit` decisions were made.
    /// Returns how many were.
    #[func]
    fn run_bots(&mut self, limit: u32) -> u32 {
        let done = match &mut self.game {
            Some(game) => game.run_bots(limit),
            None => Err("no game was started".into()),
        };
        self.note(done).unwrap_or_default()
    }

    /// The same until something happened that is worth a picture, or for about so many microseconds. That a bot passes
    /// and the next one has to decide is not worth one: then `only_passed` is true. It also is while `thinking` is: a program
    /// takes longer, so show the next picture and call this again.
    #[func]
    fn run_bots_on(&mut self, longest: u32) -> u32 {
        let done = match &mut self.game {
            Some(game) => game.run_bots_on(Duration::from_micros(longest.into())),
            None => Err("no game was started".into()),
        };
        let (done, last) = self.note(done).unwrap_or((0, Done::Nothing));
        self.only_passed = matches!(last, Done::Passed | Done::Thinks);
        self.thinking = matches!(last, Done::Thinks);
        done
    }

    /// Ends the bots that are programs of their own, when the player leaves the table. After a game they end by themselves.
    #[func]
    fn end_programs(&mut self) {
        if let Some(game) = &mut self.game {
            game.end_programs();
        }
    }
}

/// Reads what a game server sends.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct MessageReader {
    kept: values::Kept,
}

#[godot_api]
impl MessageReader {
    /// The message in this JSON text, or null if it is none. As with `RulesEngine.handle`, cards that stay the same in the
    /// updates of a game are the same dictionaries again.
    #[func]
    fn read(&mut self, text: PackedByteArray) -> Variant {
        let message: Value = serde_json::from_slice(text.as_slice()).unwrap_or_default();
        if message["type"] == "update" {
            values::answer(&message, &mut self.kept)
        } else {
            values::value(&message)
        }
    }
}

impl RulesEngine {
    fn format(&self, id: &str) -> Outcome<DeckRules> {
        let found = self.formats.iter().find(|f| f.id() == id);
        found.cloned().ok_or_else(|| format!("unknown format {id:?}"))
    }

    fn index(&mut self) -> &mut CardIndex {
        self.index.get_or_insert_with(|| CardIndex::new(self.db.clone()))
    }

    fn note<T>(&mut self, result: Outcome<T>) -> Option<T> {
        self.problem = GString::from(result.as_ref().err().map_or("", |e| e.as_str()));
        result.ok()
    }

    fn keep(&mut self, started: Outcome<Running>) -> bool {
        self.game = self.note(started);
        self.game.is_some()
    }

    fn begin(&self, setup: &Variant) -> Outcome<Running> {
        let setup = from_godot(setup);
        let format = self.format(setup["format"].as_str().unwrap_or("sixty_card"))?;
        let seed = setup["seed"].as_i64().unwrap_or_default() as u64;
        let seats: Vec<Seat> = serde_json::from_value(setup["seats"].clone()).map_err(|e| e.to_string())?;
        let first = setup["first_player"].as_u64();
        if first.is_some_and(|p| p >= seats.len() as u64) {
            return Err("nobody sits where the first player should".into());
        }
        let first = first.map(|p| PlayerId(p as u8));
        self.with_bots(Session::start_with(self.db.clone(), &format, seats, seed, first)?)
    }

    fn with_bots(&self, session: Session) -> Outcome<Running> {
        let seed = session.record().setup.seed ^ ((session.revision() as u64) << 32);
        let mut missing = None;
        let seats = session.seats();
        let bots = seats.iter().enumerate().map(|(i, s)| {
            let Some(mut name) = s.bot.as_deref() else {
                return Ok(None);
            };
            let seed = seed.wrapping_add(i as u64 + 1);
            if name.starts_with(programs::OWN) {
                match self.own_bot(name, seats.len(), seed) {
                    Ok(bot) => return Ok(Some(Bot::Program(bot))),
                    Err(why) => missing = Some(format!("{why}. A bot of the engine plays for {}.", s.name)),
                }
                name = rules_bots::NAMES[0];
            }
            let bot = rules_bots::by_name(name, &self.db, seed);
            bot.map(|b| Some(Bot::Engine(b)))
                .ok_or_else(|| format!("unknown bot {name:?}"))
        });
        let bots = bots.collect::<Outcome<_>>()?;
        Ok(Running { session, bots, missing })
    }

    fn own_bot(&self, name: &str, players: usize, seed: u64) -> Outcome<programs::Program> {
        let own = self.own.iter().find(|b| b.id == name && self.chosen_bot == name);
        let own = own.ok_or_else(|| format!("The bot {name:?} isn't there, or wasn't chosen"))?;
        if players > own.most_players {
            return Err(format!(
                "The bot {:?} only plays with up to {} at the table",
                own.name, own.most_players
            ));
        }
        programs::Program::start(own, &self.db, seed)
    }
}

impl Running {
    fn run_bots(&mut self, limit: u32) -> Outcome<u32> {
        let mut done = 0;
        while done < limit {
            match self.run_bot(Duration::from_millis(100))? {
                Done::Nothing => break,
                Done::Thinks => {}
                Done::Passed | Done::Chose => done += 1,
            }
        }
        Ok(done)
    }

    /// How many decisions were made, and how it ended. `Passed` means that all of them only handed on the right to act.
    fn run_bots_on(&mut self, longest: Duration) -> Outcome<(u32, Done)> {
        let begun = Instant::now();
        let mut done = 0;
        loop {
            let before = self.place();
            let passed = match self.run_bot(longest.saturating_sub(begun.elapsed()))? {
                Done::Passed => true,
                Done::Chose => false,
                other => return Ok((done, other)),
            };
            done += 1;
            let goes_on = self
                .session
                .waiting_for()
                .is_some_and(|p| self.bots[p.0 as usize].is_some());
            if !passed || !goes_on || self.place() != before {
                return Ok((done, Done::Chose));
            }
            if begun.elapsed() >= longest {
                return Ok((done, Done::Passed));
            }
        }
    }

    /// One decision, if a bot has to make it. A program gets so much time until this returns without one.
    fn run_bot(&mut self, wait: Duration) -> Outcome<Done> {
        let Some(p) = self.session.waiting_for() else {
            return Ok(Done::Nothing);
        };
        let Some(bot) = &mut self.bots[p.0 as usize] else {
            return Ok(Done::Nothing);
        };
        let mut found = None;
        if let Bot::Program(program) = bot {
            found = program.choose(&self.session, p, wait);
            if found.is_none() {
                return Ok(Done::Thinks);
            }
        }
        let mut passed = false;
        let chosen = self.session.choose_with(p, |v, d| {
            let option = match (bot, found) {
                (_, Some(option)) => option,
                (Bot::Engine(bot), _) => bot.choose(v, d),
                (Bot::Program(_), None) => unreachable!("it has answered"),
            };
            passed = matches!(d.options.get(option), Some(Choice::Pass));
            option
        });
        chosen.map_err(|e| e.message)?;
        self.rest();
        Ok(if passed { Done::Passed } else { Done::Chose })
    }

    /// After the game nobody has to think any more.
    fn rest(&mut self) {
        if self.session.waiting_for().is_none() {
            self.end_programs();
        }
    }

    fn end_programs(&mut self) {
        for bot in self.bots.iter_mut().flatten() {
            if let Bot::Program(program) = bot {
                program.end();
            }
        }
    }

    fn trouble(&self) -> Option<String> {
        let mut all = self.bots.iter().zip(self.session.seats());
        let stopped = all.find_map(|(bot, seat)| match bot {
            Some(Bot::Program(p)) if !p.trouble.is_empty() => Some(format!(
                "The program that plays for {} has a problem: {}. A bot of the engine goes on for them.",
                seat.name, p.trouble
            )),
            _ => None,
        });
        self.missing.clone().or(stopped)
    }

    /// Where the game is. When everybody passed, it goes on to another step, or what is on top of the stack resolves.
    fn place(&self) -> (u32, Step, Option<ObjectId>) {
        let game = self.session.game();
        (game.turn(), game.step(), game.stack().last().map(|item| item.id))
    }
}

// ---- Between Rust and Godot ----

fn read<T: DeserializeOwned>(value: &Variant) -> Outcome<T> {
    serde_json::from_value(from_godot(value)).map_err(|e| e.to_string())
}

/// What stands where a definition names tokens: elsewhere, "Goblin" is only a kind of creature.
fn collect_tokens(value: &Value, here: bool, into: &mut Vec<String>) {
    match value {
        Value::String(text) if here => into.push(text.clone()),
        Value::Array(all) => all.iter().for_each(|v| collect_tokens(v, here, into)),
        Value::Object(all) => {
            for (key, v) in all {
                let names = matches!(key.as_str(), "token" | "into" | "also" | "one_of");
                collect_tokens(v, names && !v.is_object(), into);
            }
        }
        _ => {}
    }
}

fn dictionary(data: &impl Serialize) -> VarDictionary {
    values::value(data).try_to().unwrap_or_default()
}

fn list(data: &impl Serialize) -> VarArray {
    values::value(data).try_to().unwrap_or_default()
}

/// Whole numbers stay whole, because the engine expects them.
fn from_godot(value: &Variant) -> Value {
    match value.get_type() {
        VariantType::BOOL => Value::from(value.to::<bool>()),
        VariantType::INT => Value::from(value.to::<i64>()),
        VariantType::FLOAT => {
            let f = value.to::<f64>();
            if f.fract() == 0.0 {
                Value::from(f as i64)
            } else {
                Value::from(f)
            }
        }
        VariantType::STRING | VariantType::STRING_NAME => Value::from(value.to_string()),
        VariantType::ARRAY => {
            let all = value.try_to::<VarArray>().unwrap_or_default();
            all.iter_shared().map(|v| from_godot(&v)).collect()
        }
        VariantType::DICTIONARY => {
            let all = value.try_to::<VarDictionary>().unwrap_or_default();
            let entries = all.iter_shared().map(|(k, v)| (k.to_string(), from_godot(&v)));
            Value::Object(entries.collect())
        }
        _ => Value::Null,
    }
}
