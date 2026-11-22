use std::collections::HashSet;
use unicode_normalization::UnicodeNormalization;

pub const CTC_BLANK_ID: usize = 0;

const LETTERS_AND_DIGITS: &str = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ\
     àâäæçéèêëîïôöœùûüÿÀÂÄÆÇÉÈÊËÎÏÔÖŒÙÛÜŸ\
     0123456789";

const PUNCTUATION: &str = " .,;:!?'-–—()[]/%€°\"«»’";

pub fn symbols() -> Vec<char> {
    let mut seen = HashSet::new();
    let mut result = Vec::new();

    for c in LETTERS_AND_DIGITS.chars().chain(PUNCTUATION.chars()) {
        if !c.is_whitespace() || c == ' ' {
            if seen.insert(c) {
                result.push(c);
            }
        }
    }

    result
}

pub fn encode(text: &str) -> Result<Vec<usize>, String> {
    let alphabet = symbols();
    let mut encoded = Vec::new();

    for c in text.chars() {
        let id = alphabet
            .iter()
            .position(|&symbol| symbol == c)
            .ok_or_else(|| format!("Caractère hors vocabulaire : {c:?}"))?;

        // +1 car l'indice 0 est réservé au blanc CTC.
        encoded.push(id + 1);
    }

    Ok(encoded)
}

pub fn normalize(text: &str) -> String {
    text.nfc().collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn blank_is_reserved_and_ids_start_at_one() {
        assert_eq!(CTC_BLANK_ID, 0);
        assert!(encode("A").unwrap()[0] > CTC_BLANK_ID);
    }

    #[test]
    fn french_examples_are_supported() {
        assert!(encode("Bonjour, le train arrive à huit heures.").is_ok());
        assert!(encode("Élodie prépare déjà le déjeuner.").is_ok());
        assert!(encode("N° 27 : départ voie 3.").is_ok());
    }

    #[test]
    fn unsupported_characters_are_reported() {
        assert!(encode("Bonjour 😊").is_err());
    }
}
