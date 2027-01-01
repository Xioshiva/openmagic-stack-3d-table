//! Plain data as Godot's values, with the same shape as in JSON: structs become dictionaries, lists become arrays.
//!
//! The table asks for the whole game after every step, and most cards are the same as before. So the value of a card is
//! kept until the next answer, and given out again if nothing about that card changed.

use godot::prelude::*;
use serde::ser::{self, Serialize};
use serde_json::Value;
use std::cell::RefCell;
use std::collections::HashMap;
use std::hash::{DefaultHasher, Hasher};

type Error = serde_json::Error;
type Outcome = Result<Variant, Error>;

/// The lists of cards in a view of the game.
const CARDS: [&str; 9] = [
    "battlefield",
    "hand",
    "graveyard",
    "exile",
    "command",
    "looking_at",
    "phased_out",
    "sideboard",
    "ante",
];

/// Values that can be used again. Whoever gets them must not change them.
#[derive(Default)]
pub struct Kept {
    /// By the content of the card: those of the last answer, and those of the one that is being made.
    before: HashMap<u64, Variant>,
    now: HashMap<u64, Variant>,
    /// The names of fields. There are few of them, and they come thousands of times.
    names: HashMap<Box<str>, Variant>,
}

/// Fields of the engine and the server are far fewer, and shorter.
const MOST_NAMES: usize = 1000;
const LONGEST_NAME: usize = 40;

impl Kept {
    fn name(&mut self, name: &str) -> Variant {
        if let Some(known) = self.names.get(name) {
            return known.clone();
        }
        let new = GString::from(name).to_variant();
        // A server could send new ones for ever.
        if name.len() <= LONGEST_NAME && self.names.len() < MOST_NAMES {
            self.names.insert(name.into(), new.clone());
        }
        new
    }
}

/// Turns `data` into a value. Cards that were in the answer before this one are the same dictionaries again.
pub fn answer(data: &impl Serialize, kept: &mut Kept) -> Variant {
    let mine = RefCell::new(std::mem::take(kept));
    let out = data.serialize(Values {
        kept: &mine,
        cards: false,
    });
    *kept = mine.into_inner();
    kept.before = std::mem::take(&mut kept.now);
    out.expect("plain data")
}

/// Turns `data` into a value that belongs to nobody else.
pub fn value(data: &impl Serialize) -> Variant {
    answer(data, &mut Kept::default())
}

/// Two cards with the same number have the same content.
fn content(card: &(impl Serialize + ?Sized)) -> Result<u64, Error> {
    struct Into(DefaultHasher);
    impl std::io::Write for Into {
        fn write(&mut self, bytes: &[u8]) -> std::io::Result<usize> {
            self.0.write(bytes);
            Ok(bytes.len())
        }
        fn flush(&mut self) -> std::io::Result<()> {
            Ok(())
        }
    }
    let mut into = Into(DefaultHasher::new());
    serde_json::to_writer(&mut into, card)?;
    Ok(into.0.finish())
}

#[derive(Clone, Copy)]
struct Values<'a> {
    kept: &'a RefCell<Kept>,
    /// Whether this is a list of cards.
    cards: bool,
}

impl<'a> Values<'a> {
    fn name(self, name: &str) -> Variant {
        self.kept.borrow_mut().name(name)
    }

    /// What is inside of this.
    fn inside(self) -> Self {
        Values { cards: false, ..self }
    }

    /// `{name: value}`, for a variant of an enum.
    fn named(self, name: &str, value: Variant) -> Variant {
        [(self.name(name), value)]
            .into_iter()
            .collect::<VarDictionary>()
            .to_variant()
    }

    fn list(self, variant: Option<&'static str>) -> Result<List<'a>, Error> {
        Ok(List {
            to: self,
            variant,
            out: vec![],
        })
    }

    fn fields(self, variant: Option<&'static str>) -> Result<Fields<'a>, Error> {
        Ok(Fields {
            to: self.inside(),
            variant,
            name: String::new(),
            out: vec![],
        })
    }
}

impl<'a> ser::Serializer for Values<'a> {
    type Ok = Variant;
    type Error = Error;
    type SerializeSeq = List<'a>;
    type SerializeTuple = List<'a>;
    type SerializeTupleStruct = List<'a>;
    type SerializeTupleVariant = List<'a>;
    type SerializeMap = Fields<'a>;
    type SerializeStruct = Fields<'a>;
    type SerializeStructVariant = Fields<'a>;

    fn serialize_bool(self, v: bool) -> Outcome {
        Ok(v.to_variant())
    }
    fn serialize_i8(self, v: i8) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_i16(self, v: i16) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_i32(self, v: i32) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_i64(self, v: i64) -> Outcome {
        Ok(v.to_variant())
    }
    fn serialize_u8(self, v: u8) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_u16(self, v: u16) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_u32(self, v: u32) -> Outcome {
        self.serialize_i64(v.into())
    }
    fn serialize_u64(self, v: u64) -> Outcome {
        i64::try_from(v).map_or_else(|_| self.serialize_f64(v as f64), |v| self.serialize_i64(v))
    }
    fn serialize_f32(self, v: f32) -> Outcome {
        self.serialize_f64(v.into())
    }
    fn serialize_f64(self, v: f64) -> Outcome {
        Ok(v.to_variant())
    }
    fn serialize_char(self, v: char) -> Outcome {
        self.serialize_str(v.encode_utf8(&mut [0; 4]))
    }
    fn serialize_str(self, v: &str) -> Outcome {
        Ok(GString::from(v).to_variant())
    }
    fn serialize_bytes(self, v: &[u8]) -> Outcome {
        v.serialize(self)
    }
    fn serialize_none(self) -> Outcome {
        Ok(Variant::nil())
    }
    fn serialize_some<T: Serialize + ?Sized>(self, v: &T) -> Outcome {
        v.serialize(self)
    }
    fn serialize_unit(self) -> Outcome {
        Ok(Variant::nil())
    }
    fn serialize_unit_struct(self, _: &'static str) -> Outcome {
        Ok(Variant::nil())
    }
    fn serialize_unit_variant(self, _: &'static str, _: u32, variant: &'static str) -> Outcome {
        Ok(self.name(variant))
    }
    fn serialize_newtype_struct<T: Serialize + ?Sized>(self, _: &'static str, v: &T) -> Outcome {
        v.serialize(self)
    }
    fn serialize_newtype_variant<T: Serialize + ?Sized>(
        self,
        _: &'static str,
        _: u32,
        variant: &'static str,
        v: &T,
    ) -> Outcome {
        Ok(self.named(variant, v.serialize(self.inside())?))
    }
    fn serialize_seq(self, _: Option<usize>) -> Result<List<'a>, Error> {
        self.list(None)
    }
    fn serialize_tuple(self, _: usize) -> Result<List<'a>, Error> {
        self.list(None)
    }
    fn serialize_tuple_struct(self, _: &'static str, _: usize) -> Result<List<'a>, Error> {
        self.list(None)
    }
    fn serialize_tuple_variant(
        self,
        _: &'static str,
        _: u32,
        variant: &'static str,
        _: usize,
    ) -> Result<List<'a>, Error> {
        self.list(Some(variant))
    }
    fn serialize_map(self, _: Option<usize>) -> Result<Fields<'a>, Error> {
        self.fields(None)
    }
    fn serialize_struct(self, _: &'static str, _: usize) -> Result<Fields<'a>, Error> {
        self.fields(None)
    }
    fn serialize_struct_variant(
        self,
        _: &'static str,
        _: u32,
        variant: &'static str,
        _: usize,
    ) -> Result<Fields<'a>, Error> {
        self.fields(Some(variant))
    }
}

struct List<'a> {
    to: Values<'a>,
    variant: Option<&'static str>,
    out: Vec<Variant>,
}

impl List<'_> {
    fn add<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        let new = if self.to.cards {
            self.card(v)?
        } else {
            v.serialize(self.to)?
        };
        self.out.push(new);
        Ok(())
    }

    fn card<T: Serialize + ?Sized>(&self, v: &T) -> Outcome {
        let key = content(v)?;
        let known = {
            let kept = self.to.kept.borrow();
            kept.now.get(&key).or_else(|| kept.before.get(&key)).cloned()
        };
        let card = known.map_or_else(|| v.serialize(self.to.inside()), Ok)?;
        self.to.kept.borrow_mut().now.insert(key, card.clone());
        Ok(card)
    }

    fn done(self) -> Outcome {
        let list = self.out.into_iter().collect::<VarArray>().to_variant();
        Ok(match self.variant {
            Some(name) => self.to.named(name, list),
            None => list,
        })
    }
}

impl ser::SerializeSeq for List<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_element<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        self.add(v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

impl ser::SerializeTuple for List<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_element<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        self.add(v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

impl ser::SerializeTupleStruct for List<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        self.add(v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

impl ser::SerializeTupleVariant for List<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        self.add(v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

struct Fields<'a> {
    to: Values<'a>,
    variant: Option<&'static str>,
    /// The key of a map that waits for its value.
    name: String,
    out: Vec<(Variant, Variant)>,
}

impl Fields<'_> {
    fn add<T: Serialize + ?Sized>(&mut self, name: &str, v: &T) -> Result<(), Error> {
        let value = v.serialize(Values {
            cards: CARDS.contains(&name),
            ..self.to
        })?;
        self.out.push((self.to.name(name), value));
        Ok(())
    }

    fn done(self) -> Outcome {
        let all = self.out.into_iter().collect::<VarDictionary>().to_variant();
        Ok(match self.variant {
            Some(name) => self.to.named(name, all),
            None => all,
        })
    }
}

impl ser::SerializeMap for Fields<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_key<T: Serialize + ?Sized>(&mut self, key: &T) -> Result<(), Error> {
        // As in JSON, where every key is a text.
        self.name = match serde_json::to_value(key)? {
            Value::String(text) => text,
            other => other.to_string(),
        };
        Ok(())
    }
    fn serialize_value<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), Error> {
        let name = std::mem::take(&mut self.name);
        self.add(&name, v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

impl ser::SerializeStruct for Fields<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, name: &'static str, v: &T) -> Result<(), Error> {
        self.add(name, v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}

impl ser::SerializeStructVariant for Fields<'_> {
    type Ok = Variant;
    type Error = Error;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, name: &'static str, v: &T) -> Result<(), Error> {
        self.add(name, v)
    }
    fn end(self) -> Outcome {
        self.done()
    }
}
