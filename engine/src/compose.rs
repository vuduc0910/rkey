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

fn apply_shape(word: &mut [Letter], indices: &[usize], shape: Shape) -> bool {
    if indices.iter().all(|&index| word[index].shape == shape) {
        for &index in indices {
            word[index].shape = Shape::Plain;
        }
        false
    } else {
        for &index in indices {
            word[index].shape = shape;
        }
        true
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

fn shape_key(word: &mut Vec<Letter>, method: Method, key: u8) -> bool {
    let lower = key.to_ascii_lowercase();
    if word.first().is_some_and(|letter| letter.base == b'd')
        && (matches!(method, Method::Vni) && lower == b'9'
            || !matches!(method, Method::Vni) && lower == b'd' && word.len() == 1)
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
                return true;
            }
            if vowels.last().is_some_and(|letter| letter.base == b'a')
                && !matches!(vowels, [u, a] if u.base == b'u' && a.base == b'a')
            {
                Shape::Breve
            } else {
                Shape::Horn
            }
        }
        _ => return false,
    };

    if shape == Shape::Horn
        && let Some(index) = vowels
            .windows(2)
            .position(|pair| pair[0].base == b'u' && pair[1].base == b'o')
    {
        return apply_shape(word, &[start + index, start + index + 1], Shape::Horn);
    }
    let target = positions.rev().find(|&index| {
        let base = word[index].base;
        match (method, shape) {
            (Method::Vni, Shape::Circumflex) => matches!(base, b'a' | b'e' | b'o'),
            (_, Shape::Circumflex) => base == lower && index + 1 == word.len(),
            (_, Shape::Horn) => matches!(base, b'u' | b'o'),
            (_, Shape::Breve) => base == b'a',
            _ => false,
        }
    });
    target.is_some_and(|index| apply_shape(word, &[index], shape))
}

fn known_english(raw: &str) -> bool {
    // A small, locally maintained list. English mode is the exact passthrough.
    matches!(
        raw.to_ascii_lowercase().as_str(),
        "address"
            | "application"
            | "code"
            | "config"
            | "default"
            | "download"
            | "hello"
            | "keyboard"
            | "master"
            | "passkey"
            | "password"
            | "permission"
            | "rust"
            | "settings"
            | "shift"
            | "systems"
            | "terminal"
            | "test"
            | "unicode"
            | "version"
            | "world"
    )
}

fn vietnamese_edges(word: &[Letter]) -> bool {
    let range = nucleus(word);
    if range.is_empty() {
        return false;
    }
    let onset: Vec<_> = word[..range.start]
        .iter()
        .map(|letter| letter.base)
        .collect();
    let coda: Vec<_> = word[range.end..].iter().map(|letter| letter.base).collect();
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
    ) && matches!(
        coda.as_slice(),
        b"" | b"c" | b"ch" | b"m" | b"n" | b"ng" | b"nh" | b"p" | b"t"
    )
}

pub(crate) fn compose(
    raw: &str,
    method: Method,
    modern: bool,
    restore: bool,
    committed: bool,
) -> String {
    if restore && known_english(raw) {
        return raw.to_owned();
    }
    if matches!(method, Method::Telex) && raw.eq_ignore_ascii_case("ww") {
        return raw[..1].to_owned();
    }
    let mut word = Vec::with_capacity(raw.len());
    let mut tone = 0;
    let mut cancelled_tone = false;
    for key in raw.bytes() {
        let lower = key.to_ascii_lowercase();
        if let Some(next) = tone_key(method, lower)
            && !nucleus(&word).is_empty()
        {
            if tone != next {
                tone = next;
                cancelled_tone = false;
                continue;
            }
            tone = 0;
            cancelled_tone = true;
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
        } else if shape_key(&mut word, method, key) {
            continue;
        }
        word.push(Letter::new(key));
    }

    if restore && committed && !cancelled_tone && !vietnamese_edges(&word) {
        return raw.to_owned();
    }
    let position = tone_position(&word, modern);
    word.into_iter()
        .enumerate()
        .map(|(index, letter)| letter.render(if position == Some(index) { tone } else { 0 }))
        .collect()
}
