mod compose;

use compose::{Method, compose};

const MAX_WORD_BYTES: usize = 64;

#[derive(Default)]
struct Engine {
    method: Method,
    modern: bool,
    restore: bool,
    raw: String,
    rendered: String,
    suffix: String,
    overflow: bool,
}

impl Engine {
    fn reset(&mut self) {
        self.raw.clear();
        self.rendered.clear();
        self.suffix.clear();
        self.overflow = false;
    }

    fn feed(&mut self, key: u8) -> (usize, &str) {
        let boundary = !self.method.accepts(key);
        if !boundary && self.raw.len() == MAX_WORD_BYTES {
            self.overflow = true;
        }
        if self.overflow {
            if boundary {
                self.reset();
            }
            self.suffix.clear();
            self.suffix.push(char::from(key));
            return (0, &self.suffix);
        }

        if !boundary {
            self.raw.push(char::from(key));
        }
        let mut next = compose(&self.raw, self.method, self.modern, self.restore, boundary);
        if boundary {
            next.push(char::from(key));
        }

        let common = self
            .rendered
            .chars()
            .zip(next.chars())
            .take_while(|(previous, updated)| previous == updated)
            .count();
        let deleted = self.rendered.chars().count() - common;
        self.suffix.clear();
        self.suffix.extend(next.chars().skip(common));
        if boundary {
            self.raw.clear();
            self.rendered.clear();
        } else {
            self.rendered = next;
        }
        (deleted, &self.suffix)
    }
}

#[unsafe(no_mangle)]
extern "C" fn telex_new() -> *mut Engine {
    Box::into_raw(Box::new(Engine::default()))
}

#[unsafe(no_mangle)]
unsafe extern "C" fn telex_free(engine: *mut Engine) {
    drop(unsafe { Box::from_raw(engine) });
}

#[unsafe(no_mangle)]
extern "C" fn telex_reset(engine: &mut Engine) {
    engine.reset();
}

#[unsafe(no_mangle)]
extern "C" fn telex_configure(
    engine: &mut Engine,
    method: u8,
    modern: bool,
    restore_english: bool,
) {
    engine.reset();
    engine.method = Method::from(method);
    engine.modern = modern;
    engine.restore = restore_english;
}

// Swift reads the returned bytes immediately, before calling the engine again.
#[unsafe(no_mangle)]
extern "C" fn telex_feed(
    engine: &mut Engine,
    key: u8,
    deleted: &mut usize,
    byte_count: &mut usize,
) -> *const u8 {
    let (backspaces, suffix) = engine.feed(key);
    *deleted = backspaces;
    *byte_count = suffix.len();
    suffix.as_ptr()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn type_text(keys: &str) -> String {
        type_with_options(keys, 0, false, true)
    }

    fn type_with_options(keys: &str, method: u8, modern: bool, restore_english: bool) -> String {
        let mut engine = Engine::default();
        telex_configure(&mut engine, method, modern, restore_english);
        let mut screen = String::new();
        for key in keys.bytes() {
            let mut deleted = 0;
            let mut len = 0;
            let bytes = telex_feed(&mut engine, key, &mut deleted, &mut len);
            let suffix = unsafe { std::slice::from_raw_parts(bytes, len) };
            for _ in 0..deleted {
                assert!(screen.pop().is_some());
            }
            screen.push_str(std::str::from_utf8(suffix).unwrap());
        }
        screen
    }

    #[test]
    fn phrases_and_punctuation() {
        assert_eq!(
            type_text("Tooi ddang gox tieengs Vieetj."),
            "Tôi đang gõ tiếng Việt."
        );
        assert_eq!(type_text("Xin chaof, Vieetj Nam!"), "Xin chào, Việt Nam!");
    }

    #[test]
    fn tone_keys_and_shapes() {
        for (keys, expected) in [
            ("vaf", "và"),
            ("as", "á"),
            ("af", "à"),
            ("ar", "ả"),
            ("ax", "ã"),
            ("aj", "ạ"),
            ("aam", "âm"),
            ("awn", "ăn"),
            ("uw", "ư"),
            ("dd", "đ"),
            ("dduwowngf", "đường"),
            ("quoocs", "quốc"),
            ("gias", "giá"),
            ("VIEETJ", "VIỆT"),
        ] {
            assert_eq!(type_text(keys), expected, "{keys}");
        }
    }

    #[test]
    fn english_and_cancel() {
        for text in ["permission", "systems", "address", "passkey"] {
            assert_eq!(type_text(text), text);
        }
        assert_eq!(type_text("ass"), "as");
    }

    #[test]
    fn settings_change_engine_behavior() {
        assert_eq!(type_with_options("hoaf", 0, false, true), "hòa");
        assert_eq!(type_with_options("hoaf", 0, true, true), "hoà");
        assert_eq!(
            type_with_options("permission", 0, false, true),
            "permission"
        );
        assert_ne!(
            type_with_options("permission", 0, false, false),
            "permission"
        );
    }

    #[test]
    fn selectable_typing_methods() {
        assert_eq!(
            type_with_options("va2 tie6ng1 Vie6t5", 2, false, true),
            "và tiếng Việt"
        );
        assert_eq!(type_with_options("vaf", 1, false, true), "và");
        assert_eq!(type_with_options("va2", 0, false, true), "va2");
    }

    #[test]
    fn compound_vowels_and_tone_relocation() {
        for (keys, expected) in [
            ("dduwowngf", "đường"),
            ("nguowif", "người"),
            ("muaw", "mưa"),
            ("muoons", "muốn"),
            ("ngoaif", "ngoài"),
            ("khuyar", "khuỷa"),
            ("thuys", "thúy"),
            ("quys", "quý"),
            ("giuwx", "giữ"),
            ("gif", "gì"),
            ("hoafng", "hoàng"),
            ("hosas", "hoas"),
            ("ass ", "as "),
            ("WW", "W"),
            ("khoong sao.", "không sao."),
            ("vafz", "va"),
        ] {
            assert_eq!(type_text(keys), expected, "{keys}");
        }
        assert_eq!(type_with_options("thuys", 0, true, true), "thuý");
        assert_eq!(type_with_options("d9u7o7ng2", 2, false, true), "đường");
        assert_eq!(type_with_options("w aw", 1, false, true), "w ă");
    }

    #[test]
    fn oversized_word_never_rewrites_a_previous_word() {
        let raw = "b".repeat(MAX_WORD_BYTES + 40);
        assert_eq!(type_text(&format!("{raw} vaf")), format!("{raw} và"));
    }

    #[test]
    fn reset_starts_a_fresh_word() {
        let mut engine = Engine::default();
        engine.feed(b'a');
        telex_reset(&mut engine);
        assert_eq!(engine.feed(b's'), (0, "s"));
    }
}
