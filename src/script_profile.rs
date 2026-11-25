#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TextDirection {
    LeftToRight,
    RightToLeft,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ScriptTarget {
    LatinDiacritics,
    Greek,
    Cyrillic,
    Arabic,
    Devanagari,
    Japanese,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ScriptSpec {
    pub target: ScriptTarget,
    pub code: &'static str,
    pub label: &'static str,
    pub direction: TextDirection,
    pub samples: &'static [&'static str],
}

pub const ALL_SCRIPT_TARGETS: [ScriptTarget; 6] = [
    ScriptTarget::LatinDiacritics,
    ScriptTarget::Greek,
    ScriptTarget::Cyrillic,
    ScriptTarget::Arabic,
    ScriptTarget::Devanagari,
    ScriptTarget::Japanese,
];

impl ScriptTarget {
    pub const fn spec(self) -> ScriptSpec {
        match self {
            ScriptTarget::LatinDiacritics => ScriptSpec {
                target: self,
                code: "latin-diacritics",
                label: "Latin diacritiques (pl, cs, tr, vi)",
                direction: TextDirection::LeftToRight,
                samples: &[
                    "Żółć, źdźbło, łódź i pociąg.",
                    "Příliš žluťoučký kůň úpěl.",
                    "İstanbul, İzmir ve güzel öğlen.",
                    "Tiếng Việt có nhiều thanh điệu.",
                ],
            },
            ScriptTarget::Greek => ScriptSpec {
                target: self,
                code: "greek",
                label: "Grec",
                direction: TextDirection::LeftToRight,
                samples: &[
                    "Καλημέρα, το τρένο φτάνει.",
                    "Η βιβλιοθήκη ανοίγει νωρίς.",
                    "Καλό απόγευμα σε όλους.",
                ],
            },
            ScriptTarget::Cyrillic => ScriptSpec {
                target: self,
                code: "cyrillic",
                label: "Cyrillique",
                direction: TextDirection::LeftToRight,
                samples: &[
                    "Доброе утро, поезд прибывает.",
                    "Книга лежит на столе.",
                    "Новый маршрут открыт сегодня.",
                ],
            },
            ScriptTarget::Arabic => ScriptSpec {
                target: self,
                code: "arabic",
                label: "Arabe",
                direction: TextDirection::RightToLeft,
                samples: &[
                    "مرحبا بك في المكتبة اليوم.",
                    "القطار يصل في الساعة الثامنة.",
                    "الدرس يبدأ صباحا.",
                ],
            },
            ScriptTarget::Devanagari => ScriptSpec {
                target: self,
                code: "devanagari",
                label: "Devanagari",
                direction: TextDirection::LeftToRight,
                samples: &[
                    "नमस्ते, आज मौसम अच्छा है।",
                    "पुस्तकालय सुबह खुलता है।",
                    "गाड़ी समय पर आती है।",
                ],
            },
            ScriptTarget::Japanese => ScriptSpec {
                target: self,
                code: "japanese",
                label: "Japonais",
                direction: TextDirection::LeftToRight,
                samples: &[
                    "おはようございます。",
                    "電車は八時に着きます。",
                    "新しい本を読みます。",
                ],
            },
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::alphabet;

    #[test]
    fn all_script_targets_have_valid_encodable_samples() {
        for target in ALL_SCRIPT_TARGETS {
            let spec = target.spec();
            assert!(!spec.code.is_empty());
            assert!(!spec.samples.is_empty());
            for sample in spec.samples {
                let ids = alphabet::encode(sample)
                    .unwrap_or_else(|e| panic!("Échec encodage {} ({sample:?}) : {e}", spec.code));
                assert!(!ids.is_empty());
            }
        }
    }

    #[test]
    fn arabic_is_marked_right_to_left() {
        assert_eq!(
            ScriptTarget::Arabic.spec().direction,
            TextDirection::RightToLeft
        );
        assert_eq!(
            ScriptTarget::Greek.spec().direction,
            TextDirection::LeftToRight
        );
    }
}
