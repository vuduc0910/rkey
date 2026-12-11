#[derive(Clone, Copy, Default)]
pub(crate) enum Method {
    #[default]
    Telex,
    SimpleTelex,
    Vni,
}

impl From<u8> for Method {
    fn from(value: u8) -> Self {
        match value {
            1 => Self::SimpleTelex,
            2 => Self::Vni,
            _ => Self::Telex,
        }
    }
}

impl Method {
    pub(crate) fn accepts(self, key: u8) -> bool {
        key.is_ascii_alphabetic() || matches!(self, Self::Vni) && key.is_ascii_digit()
    }
}

#[derive(Clone, Copy, Default, PartialEq, Eq)]
enum Shape {
    #[default]
    Plain,
    Breve,
    Circumflex,
    Horn,
    Stroke,
}

#[derive(Clone, Copy)]
struct Letter {
    base: u8,
    uppercase: bool,
    shape: Shape,
}

impl Letter {
    fn new(key: u8) -> Self {
        Self {
            base: key.to_ascii_lowercase(),
            uppercase: key.is_ascii_uppercase(),
            shape: Shape::Plain,
        }
    }

    fn vowel(self) -> bool {
        matches!(self.base, b'a' | b'e' | b'i' | b'o' | b'u' | b'y')
    }

    fn render(self, tone: usize) -> char {
        let variants = match (self.base, self.shape) {
            (b'a', Shape::Breve) => "ăắằẳẵặ",
            (b'a', Shape::Circumflex) => "âấầẩẫậ",
            (b'a', _) => "aáàảãạ",
            (b'e', Shape::Circumflex) => "êếềểễệ",
            (b'e', _) => "eéèẻẽẹ",
            (b'i', _) => "iíìỉĩị",
            (b'o', Shape::Circumflex) => "ôốồổỗộ",
            (b'o', Shape::Horn) => "ơớờởỡợ",
            (b'o', _) => "oóòỏõọ",
            (b'u', Shape::Horn) => "ưứừửữự",
            (b'u', _) => "uúùủũụ",
            (b'y', _) => "yýỳỷỹỵ",
            (b'd', Shape::Stroke) => "đ",
            _ => "",
        };
        let character = variants.chars().nth(tone).unwrap_or(self.base as char);
        if self.uppercase {
            character.to_uppercase().next().unwrap_or(character)
        } else {
            character
        }
    }
}

fn nucleus(word: &[Letter]) -> std::ops::Range<usize> {
    let Some(mut start) = word.iter().position(|letter| letter.vowel()) else {
        return 0..0;
    };
    if start == 1
        && word.get(2).is_some_and(|letter| letter.vowel())
        && matches!((word[0].base, word[1].base), (b'q', b'u') | (b'g', b'i'))
        && word[1].shape == Shape::Plain
    {
        start += 1;
    }
    let length = word[start..]
        .iter()
        .take_while(|letter| letter.vowel())
        .count();
    start..start + length
}

fn tone_position(word: &[Letter], modern: bool) -> Option<usize> {
    let range = nucleus(word);
    if range.is_empty() {
        return None;
    }
    let start = range.start;
    let vowels = &word[range];
    if let Some(index) = vowels
        .iter()
        .rposition(|letter| letter.shape != Shape::Plain)
    {
        return Some(start + index);
    }
    let closed = start + vowels.len() < word.len();
    let index = match vowels {
        [first, second] => {
            let modern_pair = modern
                && matches!(
                    (first.base, second.base),
                    (b'o', b'a' | b'e') | (b'u', b'y')
                );
            usize::from(closed || modern_pair)
        }
        [_, _, _, ..] => 1,
        _ => 0,
    };
    Some(start + index)
}

enum ShapeChange {
    Unchanged,
    Applied,
    Cancelled,
}

fn apply_shape(word: &mut [Letter], indices: &[usize], shape: Shape) -> ShapeChange {
    if indices.iter().all(|&index| word[index].shape == shape) {
        for &index in indices {
            word[index].shape = Shape::Plain;
        }
        ShapeChange::Cancelled
    } else {
        for &index in indices {
            word[index].shape = shape;
        }
        ShapeChange::Applied
    }
}

fn tone_key(method: Method, key: u8) -> Option<usize> {
    let keys = match method {
        Method::Vni => b"12345",
        _ => b"sfrxj",
    };
    keys.iter()
        .position(|&candidate| candidate == key)
        .map(|index| index + 1)
}

fn shape_key(word: &mut Vec<Letter>, method: Method, key: u8) -> ShapeChange {
    let lower = key.to_ascii_lowercase();
    if word.first().is_some_and(|letter| letter.base == b'd')
        && (matches!(method, Method::Vni) && lower == b'9'
            || !matches!(method, Method::Vni) && lower == b'd')
    {
        return apply_shape(word, &[0], Shape::Stroke);
    }
    let positions = nucleus(word);
    let start = positions.start;
    let vowels = &word[positions.clone()];
    let shape = match (method, lower) {
        (Method::Vni, b'6') => Shape::Circumflex,
        (Method::Vni, b'7') => Shape::Horn,
        (Method::Vni, b'8') => Shape::Breve,
        (Method::Telex | Method::SimpleTelex, b'a' | b'e' | b'o') => Shape::Circumflex,
        (Method::Telex | Method::SimpleTelex, b'w') => {
            if vowels.is_empty() && word.is_empty() && matches!(method, Method::Telex) {
                let mut letter = Letter::new(if key.is_ascii_uppercase() { b'U' } else { b'u' });
                letter.shape = Shape::Horn;
                word.push(letter);
                return ShapeChange::Applied;
            }
            if vowels.last().is_some_and(|letter| letter.base == b'a')
                && !matches!(vowels, [u, a] if u.base == b'u' && a.base == b'a')
            {
                Shape::Breve
            } else {
                Shape::Horn
            }
        }
        _ => return ShapeChange::Unchanged,
    };

    if shape == Shape::Horn
        && let Some(index) = vowels
            .windows(2)
            .position(|pair| pair[0].base == b'u' && pair[1].base == b'o')
    {
        return apply_shape(word, &[start + index, start + index + 1], Shape::Horn);
    }
    let vowel_end = positions.end;
    let target = positions.rev().find(|&index| {
        let base = word[index].base;
        match (method, shape) {
            (Method::Vni, Shape::Circumflex) => matches!(base, b'a' | b'e' | b'o'),
            (_, Shape::Circumflex) => base == lower && valid_coda(&word[vowel_end..]),
            (_, Shape::Horn) => matches!(base, b'u' | b'o'),
            (_, Shape::Breve) => base == b'a',
            _ => false,
        }
    });
    let Some(index) = target else {
        return ShapeChange::Unchanged;
    };
    if shape == Shape::Circumflex && !matches!(method, Method::Vni) && index + 1 < vowel_end {
        let previous = word[index].shape;
        let applied = apply_shape(word, &[index], shape);
        if !valid_nucleus(&word[start..vowel_end]) {
            word[index].shape = previous;
            return ShapeChange::Unchanged;
        }
        return applied;
    }
    apply_shape(word, &[index], shape)
}

fn keep_english(raw: &str, committed: bool) -> bool {
    // Delay ambiguous prefixes (ver → vẻ, ex → ẽ) until the word
    // diverges or is committed. Avoid asking the editor to undo a mark.
    const WORDS: &[&str] = &[
        "address",
        "application",
        "code",
        "config",
        "default",
        "download",
        "expo",
        "export",
        "exports",
        "expose",
        "express",
        "expression",
        "hello",
        "ins",
        "insert",
        "inspect",
        "install",
        "installer",
        "installing",
        "instance",
        "instant",
        "instead",
        "instruction",
        "instrument",
        "keyboard",
        "librarian",
        "libraries",
        "library",
        "master",
        "passkey",
        "password",
        "permission",
        "push",
        "pushed",
        "pushes",
        "pushing",
        "rust",
        "server",
        "settings",
        "shift",
        "systems",
        "terminal",
        "test",
        "unicode",
        "version",
        "versioning",
        "versions",
        "world",
    ];
    let lower = raw.to_ascii_lowercase();
    WORDS
        .iter()
        .any(|word| *word == lower || (!committed && !lower.is_empty() && word.starts_with(&lower)))
}

fn valid_onset(letters: &[Letter]) -> bool {
    let onset: Vec<_> = letters.iter().map(|letter| letter.base).collect();
    matches!(
        onset.as_slice(),
        b"" | b"b"
            | b"c"
            | b"ch"
            | b"d"
            | b"g"
            | b"gh"
            | b"gi"
            | b"h"
            | b"k"
            | b"kh"
            | b"l"
            | b"m"
            | b"n"
            | b"ng"
            | b"ngh"
            | b"nh"
            | b"p"
            | b"ph"
            | b"q"
            | b"qu"
            | b"r"
            | b"s"
            | b"t"
            | b"th"
            | b"tr"
            | b"v"
            | b"x"
    )
}

fn valid_coda(letters: &[Letter]) -> bool {
    let coda: Vec<_> = letters.iter().map(|letter| letter.base).collect();
    matches!(
        coda.as_slice(),
        b"" | b"c" | b"ch" | b"m" | b"n" | b"ng" | b"nh" | b"p" | b"t"
    )
}

fn valid_nucleus(letters: &[Letter]) -> bool {
    if letters.len() == 1 {
        return true;
    }
    let spelling: String = letters
        .iter()
        .map(|letter| {
            Letter {
                uppercase: false,
                ..*letter
            }
            .render(0)
        })
        .collect();
    matches!(
        spelling.as_str(),
        "ai" | "ao"
            | "au"
            | "ay"
            | "âu"
            | "ây"
            | "eo"
            | "êu"
            | "ia"
            | "iê"
            | "iu"
            | "oa"
            | "oai"
            | "oao"
            | "oay"
            | "oă"
            | "oe"
            | "oeo"
            | "oi"
            | "ôi"
            | "ơi"
            | "ua"
            | "uâ"
            | "uây"
            | "uê"
            | "ui"
            | "uô"
            | "uôi"
            | "uy"
            | "uya"
            | "uyê"
            | "uyu"
            | "ưa"
            | "ưi"
            | "ươ"
            | "ươi"
            | "ươu"
            | "ưu"
            | "yê"
            | "yêu"
            | "iêu"
    )
}

fn can_be_vietnamese(word: &[Letter], vowels: std::ops::Range<usize>, tone: usize) -> bool {
    let coda = &word[vowels.end..];
    let checked_coda = coda
        .first()
        .is_some_and(|letter| matches!(letter.base, b'c' | b'p' | b't'));
    valid_onset(&word[..vowels.start])
        && valid_nucleus(&word[vowels])
        && valid_coda(coda)
        && (!checked_coda || matches!(tone, 0 | 1 | 5))
}

fn complete_horn_pair(word: &mut [Letter]) {
    let vowels = nucleus(word);
    for index in vowels.start..vowels.end.saturating_sub(1) {
        let first = word[index];
        let second = &mut word[index + 1];
        if first.base == b'u'
            && first.shape == Shape::Horn
            && second.base == b'o'
            && second.shape == Shape::Plain
        {
            second.shape = Shape::Horn;
        }
    }
}

pub(crate) fn compose(
    raw: &str,
    method: Method,
    modern: bool,
    restore: bool,
    committed: bool,
) -> String {
    if restore && keep_english(raw, committed) {
        return raw.to_owned();
    }
    if matches!(method, Method::Telex)
        && raw
            .get(..2)
            .is_some_and(|prefix| prefix.eq_ignore_ascii_case("ww"))
    {
        return format!("{}{}", &raw[..1], &raw[2..]);
    }
    let mut word: Vec<Letter> = Vec::with_capacity(raw.len());
    let mut tone = 0;
    let mut escaped = false;
    let mut keys = raw.bytes().peekable();
    while let Some(key) = keys.next() {
        let lower = key.to_ascii_lowercase();
        // Repeating a mark escapes the rest of this word. Keep following
        // keys literal so English recovery cannot reinsert the cancelled key.
        if escaped {
            word.push(Letter::new(key));
            continue;
        }
        // After the "gi" onset, accept w immediately before o as well as
        // after it. The i is part of the onset and cannot take a horn.
        if !matches!(method, Method::Vni)
            && lower == b'w'
            && matches!(word.as_slice(), [g, i] if g.base == b'g' && i.base == b'i')
            && let Some(o) = keys.next_if(|key| key.eq_ignore_ascii_case(&b'o'))
        {
            let mut vowel = Letter::new(o);
            vowel.shape = Shape::Horn;
            word.push(vowel);
            continue;
        }
        let vowels = nucleus(&word);
        if let Some(next) = tone_key(method, lower)
            && !vowels.is_empty()
            && (!restore || valid_coda(&word[vowels.end..]))
        {
            if tone != next {
                tone = next;
                continue;
            }
            tone = 0;
            escaped = true;
        } else if lower
            == if matches!(method, Method::Vni) {
                b'0'
            } else {
                b'z'
            }
            && (tone != 0 || word.iter().any(|letter| letter.shape != Shape::Plain))
        {
            tone = 0;
            for letter in &mut word {
                letter.shape = Shape::Plain;
            }
            continue;
        } else {
            match shape_key(&mut word, method, key) {
                ShapeChange::Applied => continue,
                ShapeChange::Cancelled => escaped = true,
                ShapeChange::Unchanged => {}
            }
        }
        word.push(Letter::new(key));
    }

    complete_horn_pair(&mut word);
    let vowels = nucleus(&word);
    if restore
        && !escaped
        && (if vowels.is_empty() {
            committed
        } else {
            !can_be_vietnamese(&word, vowels, tone)
        })
    {
        return raw.to_owned();
    }
    let position = tone_position(&word, modern);
    word.into_iter()
        .enumerate()
        .map(|(index, letter)| letter.render(if position == Some(index) { tone } else { 0 }))
        .collect()
}
