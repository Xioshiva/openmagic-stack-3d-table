//! Bots that are programs of their own, from a folder of the player. They talk as in "Your own bot in any language" of the
//! engine's `docs/BOTS.md`: one line of JSON for each decision, and one line back. Nobody waits for them: they are asked
//! from another thread, and when they stop or take too long, a bot of the engine goes on in their place.

use rules_bots::{by_name, Agent, NAMES};
use rules_core::*;
use rules_session::Session;
use serde::{Deserialize, Serialize};
use std::io::{BufRead, BufReader, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::process::{Child, ChildStdout, Command, Stdio};
use std::sync::mpsc::{channel, Receiver, RecvTimeoutError, Sender};
use std::sync::Arc;
use std::time::{Duration, Instant};

/// Stands before the folder of a bot, so that none can be mistaken for one of the engine.
pub const OWN: &str = "bots/";
/// The commit of the rules engine, as in Cargo.toml.
const ENGINE: &str = env!("ENGINE_COMMIT");
/// After so long without an answer a program counts as stuck.
const PATIENCE: Duration = Duration::from_secs(60);
/// No answer is longer.
const LONGEST_ANSWER: u64 = 200;

/// What `bot.json` says.
#[derive(Clone, Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct About {
    /// As the end of "Opponents ...", such as "think ahead".
    name: String,
    /// A file beside `bot.json`. On Windows `.exe` may be left out.
    program: String,
    #[serde(default)]
    arguments: Vec<String>,
    #[serde(default = "everybody")]
    most_players: usize,
    /// Whether it gets a whole game for each decision, see `Question`. Then it has to know
    /// which engine it was built with.
    #[serde(default)]
    guess: bool,
    #[serde(default)]
    engine: String,
}

fn everybody() -> usize {
    6
}

/// A bot that the player has.
#[derive(Clone, Debug, Serialize)]
pub struct Found {
    /// What a seat calls it.
    pub id: String,
    pub name: String,
    pub most_players: usize,
    /// Why it can't play. Empty if it can.
    pub problem: String,
    #[serde(skip)]
    arguments: Vec<String>,
    #[serde(skip)]
    guess: bool,
    #[serde(skip)]
    program: PathBuf,
}

/// Every bot in this folder, by name. It doesn't start them.
pub fn find(folder: &Path) -> Vec<Found> {
    let all = std::fs::read_dir(folder).into_iter().flatten().flatten();
    let mut found: Vec<Found> = all.filter_map(|one| read(&one.path())).collect();
    found.sort_by(|a, b| a.id.cmp(&b.id));
    found
}

fn read(folder: &Path) -> Option<Found> {
    let called = folder.file_name()?.to_str()?;
    let text = std::fs::read_to_string(folder.join("bot.json")).ok()?;
    let mut found = Found {
        id: format!("{OWN}{called}"),
        name: called.to_string(),
        most_players: everybody(),
        problem: String::new(),
        arguments: vec![],
        guess: false,
        program: PathBuf::new(),
    };
    let about = match serde_json::from_str::<About>(&text) {
        Ok(about) => about,
        Err(e) => {
            found.problem = format!("its bot.json can't be read: {e}");
            return Some(found);
        }
    };
    found.name = about.name;
    found.most_players = about.most_players;
    found.arguments = about.arguments;
    found.guess = about.guess;
    match program(folder, &about.program) {
        Some(there) => found.program = there,
        None => found.problem = format!("there is no program {:?} in its folder", about.program),
    }
    if found.guess && (about.engine.is_empty() || about.engine != ENGINE) {
        found.problem = "it was made for another version of the rules, and has to be built again".into();
    }
    Some(found)
}

/// Only a file in the folder itself, never a path to somewhere else.
fn program(folder: &Path, name: &str) -> Option<PathBuf> {
    let mut parts = Path::new(name).components();
    if !matches!((parts.next(), parts.next()), (Some(Component::Normal(_)), None)) {
        return None;
    }
    let names = [name.to_string(), format!("{name}{}", std::env::consts::EXE_SUFFIX)];
    names.iter().map(|n| folder.join(n)).find(|p| p.is_file())
}

/// One line for the program.
#[derive(Serialize)]
struct Question {
    question: String,
    options: Vec<String>,
    /// What this player saw happen since the last question.
    events: Vec<String>,
    view: PlayerView,
    /// For bots that play on in their head: a game that looks the same from this seat. Every card that the player can't see
    /// was dealt anew, so the program never learns where the cards really are.
    #[serde(skip_serializing_if = "Option::is_none")]
    guess: Option<Game>,
}

/// A bot in another process.
pub struct Program {
    child: Child,
    /// Closed first, which tells the program to end.
    questions: Option<Sender<(usize, Question)>>,
    answers: Receiver<(usize, String)>,
    /// Which revision of the game it thinks about, and since when.
    asked: Option<(usize, Instant)>,
    guess: bool,
    /// How much of the log it knows.
    seen: usize,
    db: Arc<CardDb>,
    /// Plays once there is trouble.
    stand_in: Box<dyn Agent>,
    /// Why the program doesn't play any more. Empty while it does.
    pub trouble: String,
}

impl Program {
    pub fn start(bot: &Found, db: &Arc<CardDb>, seed: u64) -> Result<Program, String> {
        if !bot.problem.is_empty() {
            return Err(format!("The bot {:?} can't play: {}", bot.name, bot.problem));
        }
        let mut command = quietly(&bot.program);
        command.args(&bot.arguments).current_dir(bot.program.parent().unwrap());
        command.stdout(Stdio::piped()).stderr(Stdio::null());
        let started = with_input(command);
        let (mut child, to) = started.map_err(|e| format!("The bot {:?} doesn't start: {e}", bot.name))?;
        let from = child.stdout.take().expect("it has one");
        let (questions, asked) = channel();
        let (answer, answers) = channel();
        std::thread::spawn(move || talk(to, from, asked, answer));
        Ok(Program {
            child,
            questions: Some(questions),
            answers,
            asked: None,
            guess: bot.guess,
            seen: 0,
            db: db.clone(),
            stand_in: by_name(NAMES[0], db, seed).expect("it is in the list"),
            trouble: String::new(),
        })
    }

    /// The option that it takes, or nothing if it still thinks after `wait`. Then ask again later.
    pub fn choose(&mut self, session: &Session, seat: PlayerId, wait: Duration) -> Option<usize> {
        let view = session.game().view(seat);
        let d = view.decision.as_ref().expect("it is this seat's decision");
        if self.trouble.is_empty() {
            match self.answer(session, &view, d, wait) {
                Ok(Some(answer)) => match self.read(&answer, &view, d) {
                    Some(option) => return Some(option),
                    None => self.trouble = format!("it answered {answer:?}"),
                },
                Ok(None) => return None,
                Err(trouble) => self.trouble = trouble,
            }
            self.end();
        }
        Some(self.stand_in.choose(&view, d))
    }

    fn answer(
        &mut self,
        s: &Session,
        view: &PlayerView,
        d: &Decision,
        wait: Duration,
    ) -> Result<Option<String>, String> {
        let now = s.revision();
        let since = match self.asked {
            Some((about, since)) if about == now => since,
            // The first question, or somebody did something in the meantime.
            _ => {
                let question = self.question(s, view, d);
                let to = self.questions.as_ref().ok_or("it has stopped")?;
                to.send((now, question)).map_err(|_| "it has stopped")?;
                self.asked = Some((now, Instant::now()));
                Instant::now()
            }
        };
        let until = Instant::now() + wait;
        loop {
            match self
                .answers
                .recv_timeout(until.saturating_duration_since(Instant::now()))
            {
                Ok((about, answer)) if about == now => return Ok(Some(answer)),
                Ok(_) => {}
                Err(RecvTimeoutError::Disconnected) => return Err("it has stopped".into()),
                Err(RecvTimeoutError::Timeout) if since.elapsed() > PATIENCE => return Err("it takes too long".into()),
                Err(RecvTimeoutError::Timeout) => return Ok(None),
            }
        }
    }

    fn question(&mut self, s: &Session, view: &PlayerView, d: &Decision) -> Question {
        let news = s.update(d.player, self.seen);
        self.seen = news.seen;
        let game = s.game();
        // Any number does. It must not be made from the seed of the game.
        let deal = (s.revision() as u64 + 1).wrapping_mul(0x9E37_79B9_7F4A_7C15);
        Question {
            question: game.question(d),
            options: d.options.iter().map(|o| game.describe(o)).collect(),
            events: news.events.into_iter().filter_map(|e| e.text).collect(),
            view: view.clone(),
            guess: self.guess.then(|| game.guess_hidden(d.player, deal)),
        }
    }

    /// The number of an option, or the name of a bot of the engine that decides this time.
    fn read(&mut self, answer: &str, view: &PlayerView, d: &Decision) -> Option<usize> {
        if answer == NAMES[0] {
            return Some(self.stand_in.choose(view, d));
        }
        if let Some(mut bot) = by_name(answer, &self.db, self.seen as u64) {
            return Some(bot.choose(view, d));
        }
        answer.parse().ok().filter(|n| *n < d.options.len())
    }

    /// Ends it, at once.
    pub fn end(&mut self) {
        self.questions = None;
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

impl Drop for Program {
    fn drop(&mut self) {
        self.end();
    }
}

/// Hands on questions and answers until one side has gone.
fn talk(
    mut to: impl Write,
    from: ChildStdout,
    questions: Receiver<(usize, Question)>,
    answers: Sender<(usize, String)>,
) {
    let mut from = BufReader::new(from);
    for (about, question) in questions {
        let Ok(mut line) = serde_json::to_vec(&question) else {
            return;
        };
        line.push(b'\n');
        if to.write_all(&line).and_then(|_| to.flush()).is_err() {
            return;
        }
        let mut answer = String::new();
        let got = (&mut from).take(LONGEST_ANSWER).read_line(&mut answer);
        if !matches!(got, Ok(n) if n > 0) || answers.send((about, answer.trim().to_string())).is_err() {
            return;
        }
    }
}

/// Starts it, and returns where its input is written.
#[cfg(windows)]
fn with_input(mut command: Command) -> std::io::Result<(Child, impl Write + Send)> {
    let mut child = command.stdin(Stdio::piped()).spawn()?;
    let to = child.stdin.take().expect("it has one");
    Ok((child, to))
}

/// The same. Writing into a pipe that nobody reads any more would end the table, and a socket only says so.
#[cfg(unix)]
fn with_input(mut command: Command) -> std::io::Result<(Child, impl Write + Send)> {
    let (ours, theirs) = std::os::unix::net::UnixStream::pair()?;
    let child = command.stdin(std::os::fd::OwnedFd::from(theirs)).spawn()?;
    Ok((child, ours))
}

/// Without a window, and only with what the table and everything else leave of the processor.
#[cfg(windows)]
fn quietly(program: &Path) -> Command {
    use std::os::windows::process::CommandExt;
    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    const BELOW_NORMAL_PRIORITY_CLASS: u32 = 0x0000_4000;
    let mut command = Command::new(program);
    command.creation_flags(CREATE_NO_WINDOW | BELOW_NORMAL_PRIORITY_CLASS);
    command
}

#[cfg(unix)]
fn quietly(program: &Path) -> Command {
    let mut command = Command::new("nice");
    command.args(["-n", "5"]).arg(program);
    command
}
