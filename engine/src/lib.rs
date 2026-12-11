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

#[unsafe(no_mangle)]
extern "C" fn telex_word_length(engine: &Engine) -> usize {
    engine.rendered.chars().count()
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

    fn assert_stroke_positions(stem: &str, expected: &str, method: u8, restore: bool) -> usize {
        let marker = if method == 2 { '9' } else { 'd' };
        let mut checked = 0;
        for position in 1..=stem.len() {
            let mut keys = stem.to_owned();
            keys.insert(position, marker);
            for boundary in ["", " ", ","] {
                assert_eq!(
                    type_with_options(&format!("{keys}{boundary}"), method, false, restore),
                    format!("{expected}{boundary}"),
                    "{keys}, method={method}, restore={restore}"
                );
                assert_eq!(
                    type_with_options(
                        &format!("{}{boundary}", keys.to_uppercase()),
                        method,
                        false,
                        restore
                    ),
                    format!("{}{boundary}", expected.to_uppercase()),
                    "uppercase {keys}"
                );
                checked += 2;
            }
        }
        checked
    }

    #[test]
    fn stroke_can_follow_the_vowel_coda_and_tone() {
        for method in [0, 1] {
            for restore in [false, true] {
                for (stem, expected) in [
                    ("das", "đá"),
                    ("dasm", "đám"),
                    ("dawngs", "đắng"),
                    ("duowngf", "đường"),
                    ("duowcj", "được"),
                    ("dieenj", "điện"),
                    ("doois", "đối"),
                    ("daays", "đấy"),
                ] {
                    assert_stroke_positions(stem, expected, method, restore);
                }
            }
        }
        for (stem, expected) in [("da1", "đá"), ("du7o7c5", "được")] {
            assert_stroke_positions(stem, expected, 2, true);
        }
        assert_eq!(type_text("dasd laf gias"), "đá là giá");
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
    fn circumflex_after_grave_tone() {
        for method in [0, 1] {
            for keys in ["ddeef", "ddefe", "ddeef ", "ddefe "] {
                let expected = if keys.ends_with(' ') {
                    "đề "
                } else {
                    "đề"
                };
                assert_eq!(
                    type_with_options(keys, method, false, true),
                    expected,
                    "{keys}"
                );
            }
        }
    }

    #[test]
    fn generated_single_vowel_syllables_cover_mark_order() {
        let mut checked = 0;
        let vowels = [
            ("a", "", "", "aáàảãạ"),
            ("a", "a", "6", "âấầẩẫậ"),
            ("a", "w", "8", "ăắằẳẵặ"),
            ("e", "", "", "eéèẻẽẹ"),
            ("e", "e", "6", "êếềểễệ"),
            ("i", "", "", "iíìỉĩị"),
            ("o", "", "", "oóòỏõọ"),
            ("o", "o", "6", "ôốồổỗộ"),
            ("o", "w", "7", "ơớờởỡợ"),
            ("u", "", "", "uúùủũụ"),
            ("u", "w", "7", "ưứừửữự"),
            ("y", "", "", "yýỳỷỹỵ"),
        ];
        for onset in [
            "", "b", "c", "ch", "d", "dd", "g", "gh", "h", "k", "kh", "l", "m", "n", "ng", "ngh",
            "nh", "ph", "r", "s", "t", "th", "tr", "v", "x",
        ] {
            for coda in ["", "c", "ch", "m", "n", "ng", "nh", "p", "t"] {
                for (base, telex_shape, vni_shape, spellings) in vowels {
                    for (tone, vowel) in spellings.chars().enumerate() {
                        if matches!(coda, "c" | "ch" | "p" | "t") && !matches!(tone, 0 | 1 | 5) {
                            continue;
                        }
                        let expected_onset = if onset == "dd" { "đ" } else { onset };
                        let expected = format!("{expected_onset}{vowel}{coda}");
                        for method in [0, 1, 2] {
                            let shape = if method == 2 { vni_shape } else { telex_shape };
                            let tone_key = if tone == 0 {
                                ""
                            } else if method == 2 {
                                ["1", "2", "3", "4", "5"][tone - 1]
                            } else {
                                ["s", "f", "r", "x", "j"][tone - 1]
                            };
                            let prefix = if method == 2 && onset == "dd" {
                                "d9"
                            } else {
                                onset
                            };
                            for keys in [
                                format!("{prefix}{base}{shape}{coda}{tone_key}"),
                                format!("{prefix}{base}{tone_key}{shape}{coda}"),
                                format!("{prefix}{base}{coda}{tone_key}{shape}"),
                                format!("{prefix}{base}{tone_key}{coda}{shape}"),
                            ] {
                                let restoration_options: &[bool] = if onset == "dd" {
                                    &[false, true]
                                } else {
                                    &[false]
                                };
                                for &restore in restoration_options {
                                    if onset == "dd" {
                                        let mut stem = keys.clone();
                                        stem.remove(1);
                                        checked += assert_stroke_positions(&stem, &expected, method, restore);
                                    }
                                    checked += 2;
                                    assert_eq!(
                                        type_with_options(&keys, method, false, restore),
                                        expected,
                                        "keys={keys}, method={method}, restore={restore}"
                                    );
                                    assert_eq!(
                                        type_with_options(
                                            &keys.to_uppercase(),
                                            method,
                                            false,
                                            restore
                                        ),
                                        expected.to_uppercase(),
                                        "uppercase {keys}, method={method}"
                                    );
                                }
                            }
                        }
                    }
                }
            }
        }
        println!("Validated {checked} generated syllable and mark-order cases");
    }

    #[test]
    fn english_and_cancel() {
        for text in ["permission", "systems", "address", "passkey"] {
            assert_eq!(type_text(text), text);
        }
        assert_eq!(type_text("ass"), "as");
    }

    #[test]
    fn cancelled_marks_stay_literal_until_the_word_boundary() {
        for method in [0, 1] {
            for (keys, expected) in [
                ("arrc", "arc"),
                ("assess", "asess"),
                ("assf", "asf"),
                ("tesst", "test"),
                ("casse", "case"),
                ("aaabc", "aabc"),
                ("eeeabc", "eeabc"),
                ("ooops", "oops"),
                ("awword", "aword"),
                ("owword", "oword"),
                ("uwword", "uword"),
                ("dddabc", "ddabc"),
            ] {
                for restore in [false, true] {
                    for boundary in ["", " ", ",", "."] {
                        assert_eq!(
                            type_with_options(&format!("{keys}{boundary}"), method, false, restore),
                            format!("{expected}{boundary}"),
                            "{keys}, method={method}, restore={restore}"
                        );
                        assert_eq!(
                            type_with_options(
                                &format!("{}{boundary}", keys.to_uppercase()),
                                method,
                                false,
                                restore
                            ),
                            format!("{}{boundary}", expected.to_uppercase()),
                            "uppercase {keys}"
                        );
                    }
                }
            }
            for key in ["s", "f", "r", "x", "j"] {
                assert_eq!(
                    type_with_options(&format!("a{key}{key}bc "), method, false, true),
                    format!("a{key}bc ")
                );
            }
        }
        for (keys, expected) in [("wwword", "wword"), ("wwf", "wf")] {
            assert_eq!(type_text(keys), expected);
        }
        for key in ["1", "2", "3", "4", "5", "6", "7", "8"] {
            let base = if key == "7" { "u" } else { "a" };
            assert_eq!(
                type_with_options(&format!("{base}{key}{key}bc "), 2, false, true),
                format!("{base}{key}bc ")
            );
        }
        assert_eq!(type_with_options("d99bc ", 2, false, true), "d9bc ");
        assert_eq!(type_text("arrc laf gias"), "arc là giá");
    }

    #[test]
    fn terminal_commands_do_not_generate_replacements() {
        for command in [
            "clear", "CLEAR", "printf", "screen", "ins", "inst", "install", "insert", "inspect",
            "push", "PUSH", "pushed", "pushes", "pushing",
        ] {
            let mut engine = Engine::default();
            telex_configure(&mut engine, 0, false, true);
            for key in command.bytes().chain([b' ']) {
                let expected = char::from(key).to_string();
                assert_eq!(engine.feed(key), (0, expected.as_str()), "{command}: {key}");
            }
        }
    }

    #[test]
    fn invalid_syllables_stay_literal_before_space() {
        for word in [
            "convert",
            "Convert",
            "cover",
            "breakfast",
            "search",
            "thread",
            "draft",
        ] {
            assert_eq!(type_text(word), word, "{word}");
        }
        let mut engine = Engine::default();
        telex_configure(&mut engine, 0, false, true);
        for key in b"convert " {
            assert_eq!(
                engine.feed(*key),
                (0, char::from(*key).to_string().as_str())
            );
        }
        assert_eq!(type_text("server convert vaf"), "server convert và");
    }

    #[test]
    fn gio_accepts_w_before_or_after_o() {
        for keys in ["giwof", "giowf", "Giwof"] {
            let expected = if keys.starts_with('G') {
                "Giờ"
            } else {
                "giờ"
            };
            assert_eq!(type_text(keys), expected, "{keys}");
        }
        assert_eq!(type_text("baay giwof convert"), "bây giờ convert");
    }

    #[test]
    fn gio_tone_and_horn_key_order() {
        for (keys, expected) in [
            ("giows", "giớ"),
            ("giowf", "giờ"),
            ("giowr", "giở"),
            ("giowx", "giỡ"),
            ("giowj", "giợ"),
            ("giofw", "giờ"),
            ("gifow", "giờ"),
            ("gifwo", "giờ"),
            ("GIOWF", "GIỜ"),
            ("GIOFw", "GIỜ"),
            ("gif", "gì"),
            ("gios", "gió"),
        ] {
            for method in [0, 1] {
                for modern in [false, true] {
                    assert_eq!(
                        type_with_options(keys, method, modern, true),
                        expected,
                        "{keys}, method={method}, modern={modern}"
                    );
                }
            }
        }

        for keys in ["gio72", "gio27", "gi2o7"] {
            assert_eq!(type_with_options(keys, 2, false, true), "giờ", "{keys}");
        }
    }

    #[test]
    fn tren_with_circumflex_before_the_final_consonant() {
        for (keys, expected) in [("treen", "trên"), ("Treen.", "Trên."), ("TREEN ", "TRÊN ")] {
            for method in [0, 1] {
                assert_eq!(
                    type_with_options(keys, method, false, true),
                    expected,
                    "{keys}, method={method}"
                );
            }
        }

        for keys in ["tre6n", "tren6"] {
            assert_eq!(type_with_options(keys, 2, false, true), "trên", "{keys}");
        }
    }

    fn assert_delayed_circumflex(method: u8) {
        for (keys, expected) in [
            ("trene", "trên"),
            ("Trene", "Trên"),
            ("TRENE", "TRÊN"),
            ("trene ", "trên "),
            ("trene,", "trên,"),
            ("baay giofw, trene!", "bây giờ, trên!"),
            ("cana", "cân"),
            ("vana", "vân"),
            ("vanax", "vẫn"),
            ("vanxa", "vẫn"),
            ("vanax chuwa", "vẫn chưa"),
            ("tomo", "tôm"),
            ("tienges", "tiếng"),
            ("vaayj", "vậy"),
            ("vayaj", "vậy"),
            ("vayja", "vậy"),
            ("VAYAJ!", "VẬY!"),
            ("toio", "tôi"),
            ("moao", "moao"),
            ("trende", "trende"),
        ] {
            assert_eq!(
                type_with_options(keys, method, false, true),
                expected,
                "{keys}, method={method}"
            );
        }
    }

    #[test]
    fn tren_with_delayed_circumflex_in_telex() {
        assert_delayed_circumflex(0);
    }

    #[test]
    fn tren_with_delayed_circumflex_in_simple_telex() {
        assert_delayed_circumflex(1);
    }

    #[test]
    fn english_spelling_is_preserved_next_to_vietnamese() {
        for (keys, expected) in [
            ("test case", "test case"),
            ("tesst casse", "test case"),
            ("TEST CASE", "TEST CASE"),
            ("test case, giowf", "test case, giờ"),
            ("tesst casse, giowf", "test case, giờ"),
            ("giowf: test case.", "giờ: test case."),
            ("baay giofw, treen!", "bây giờ, trên!"),
        ] {
            assert_eq!(type_text(keys), expected, "{keys}");
        }
    }

    #[test]
    fn paired_horns_place_the_tone_on_o() {
        for keys in ["dduowcj", "dduwocj", "dduwjoc", "dduwjowc"] {
            assert_eq!(type_text(keys), "được", "{keys}");
        }
    }

    #[test]
    fn english_prefixes_never_rewrite_the_editor() {
        for word in [
            "version",
            "VERSION",
            "versions",
            "expo",
            "export",
            "expose",
            "server",
            "permission",
            "library",
            "libraries",
            "librarian",
        ] {
            let mut engine = Engine::default();
            telex_configure(&mut engine, 0, false, true);
            for key in word.bytes().chain([b' ']) {
                let literal = char::from(key).to_string();
                assert_eq!(engine.feed(key), (0, literal.as_str()), "{word}: {key}");
            }
        }
        assert_eq!(type_text("ver ex expo version vaf"), "vẻ ẽ expo version và");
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
