use crate::alphabet::{self, CTC_BLANK_ID};

/// Décodage glouton CTC :
/// 1. Fusionne les identifiants identiques consécutifs.
/// 2. Supprime les blancs CTC (`CTC_BLANK_ID == 0`).
/// 3. Convertit chaque identifiant (1..=N) en caractère de `alphabet::symbols()`.
pub fn greedy_decode(frame_ids: &[usize]) -> Result<String, String> {
    let symbols = alphabet::symbols();
    let mut decoded = String::new();
    let mut prev: Option<usize> = None;

    for &id in frame_ids {
        if Some(id) == prev {
            continue;
        }
        prev = Some(id);

        if id == CTC_BLANK_ID {
            continue;
        }

        let symbol = symbols
            .get(id - 1)
            .ok_or_else(|| format!("Identifiant CTC inconnu : {id}"))?;
        decoded.push(*symbol);
    }

    Ok(decoded)
}

fn levenshtein<T: PartialEq>(a: &[T], b: &[T]) -> usize {
    if a.is_empty() {
        return b.len();
    }
    if b.is_empty() {
        return a.len();
    }

    let mut prev: Vec<usize> = (0..=b.len()).collect();
    let mut curr = vec![0; b.len() + 1];

    for (i, item_a) in a.iter().enumerate() {
        curr[0] = i + 1;
        for (j, item_b) in b.iter().enumerate() {
            let cost = usize::from(item_a != item_b);
            curr[j + 1] = (prev[j + 1] + 1)
                .min(curr[j] + 1)
                .min(prev[j] + cost);
        }
        prev.copy_from_slice(&curr);
    }

    prev[b.len()]
}

/// Taux d'erreur caractère (Character Error Rate) : distance d'édition / longueur de référence.
pub fn cer(reference: &str, hypothesis: &str) -> f64 {
    let ref_chars: Vec<char> = reference.chars().collect();
    let hyp_chars: Vec<char> = hypothesis.chars().collect();

    if ref_chars.is_empty() {
        return if hyp_chars.is_empty() { 0.0 } else { 1.0 };
    }

    levenshtein(&ref_chars, &hyp_chars) as f64 / ref_chars.len() as f64
}

/// Taux d'erreur mot (Word Error Rate) : distance d'édition sur les mots séparés par espaces.
pub fn wer(reference: &str, hypothesis: &str) -> f64 {
    let ref_words: Vec<&str> = reference.split_whitespace().collect();
    let hyp_words: Vec<&str> = hypothesis.split_whitespace().collect();

    if ref_words.is_empty() {
        return if hyp_words.is_empty() { 0.0 } else { 1.0 };
    }

    levenshtein(&ref_words, &hyp_words) as f64 / ref_words.len() as f64
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn greedy_decode_collapses_repeats_and_blanks() {
        let target = alphabet::encode("été").unwrap();
        let frames = vec![
            CTC_BLANK_ID,
            target[0],
            target[0],
            CTC_BLANK_ID,
            target[1],
            target[1],
            target[1],
            CTC_BLANK_ID,
            target[0],
        ];
        assert_eq!(greedy_decode(&frames).unwrap(), "été");
    }

    #[test]
    fn cer_and_wer_exact_and_partial() {
        assert_eq!(cer("Bonjour", "Bonjour"), 0.0);
        assert_eq!(wer("Le train arrive", "Le train arrive"), 0.0);

        let c_err = cer("train", "trains");
        assert!((c_err - 0.2).abs() < 1e-9);

        let w_err = wer("Le train arrive", "Le bus arrive");
        assert!((w_err - (1.0 / 3.0)).abs() < 1e-9);
    }
}
