use crate::alphabet::{self, CTC_BLANK_ID};
use std::collections::HashMap;

/// Décodage glouton CTC :
/// 1. Fusionne les identifiants identiques consécutifs.
/// 2. Supprime les blancs CTC (`CTC_BLANK_ID == 0`).
/// 3. Convertit chaque identifiant (1..=N) en caractère de `alphabet::symbols()`.
#[allow(dead_code)]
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

#[derive(Clone)]
struct BeamHyp {
    /// Séquence décodée (sans blancs ni répétitions fusionnées).
    seq: Vec<usize>,
    /// Log-probabilité cumulée se terminant par un blanc CTC à l'instant courant.
    p_blank: f64,
    /// Log-probabilité cumulée se terminant par un non-blanc à l'instant courant.
    p_non_blank: f64,
}

impl BeamHyp {
    fn total_log_prob(&self) -> f64 {
        log_sum_exp(self.p_blank, self.p_non_blank)
    }
}

fn log_sum_exp(a: f64, b: f64) -> f64 {
    if a == f64::NEG_INFINITY {
        return b;
    }
    if b == f64::NEG_INFINITY {
        return a;
    }
    let m = a.max(b);
    m + ((a - m).exp() + (b - m).exp()).ln()
}

fn accumulate_blank(map: &mut HashMap<Vec<usize>, (f64, f64)>, prefix: &[usize], lp: f64) {
    let entry = map
        .entry(prefix.to_vec())
        .or_insert((f64::NEG_INFINITY, f64::NEG_INFINITY));
    entry.0 = log_sum_exp(entry.0, lp);
}

fn accumulate_non_blank(map: &mut HashMap<Vec<usize>, (f64, f64)>, prefix: &[usize], lp: f64) {
    let entry = map
        .entry(prefix.to_vec())
        .or_insert((f64::NEG_INFINITY, f64::NEG_INFINITY));
    entry.1 = log_sum_exp(entry.1, lp);
}

/// Décodage par faisceau (CTC Beam Search) sur `log_probs` de forme `[t_steps * num_classes]`.
/// Conserve `greedy_decode` intact et sélectionne la meilleure séquence décodée.
#[allow(dead_code)]
pub fn beam_decode_log_probs(
    log_probs: &[f32],
    t_steps: usize,
    num_classes: usize,
    beam_width: usize,
) -> Result<String, String> {
    beam_decode_log_probs_with_penalty(log_probs, t_steps, num_classes, beam_width, 0.0)
}

/// Variante du beam search CTC avec pénalité optionnelle sur les répétitions émises après un blanc.
#[allow(dead_code)]
pub fn beam_decode_log_probs_with_penalty(
    log_probs: &[f32],
    t_steps: usize,
    num_classes: usize,
    beam_width: usize,
    repeat_penalty: f64,
) -> Result<String, String> {
    beam_decode_log_probs_with_penalties(
        log_probs,
        t_steps,
        num_classes,
        beam_width,
        repeat_penalty,
        0.0,
    )
}

/// Variante du beam search CTC avec pénalités sur :
/// 1) les répétitions émises après un blanc (`blank_repeat_penalty`),
/// 2) les répétitions d'un même caractère séparées par un espace (`spaced_repeat_penalty`).
pub fn beam_decode_log_probs_with_penalties(
    log_probs: &[f32],
    t_steps: usize,
    num_classes: usize,
    beam_width: usize,
    blank_repeat_penalty: f64,
    spaced_repeat_penalty: f64,
) -> Result<String, String> {
    if beam_width == 0 {
        return Err("beam_width doit être supérieur à zéro.".to_string());
    }
    if num_classes == 0 || log_probs.len() != t_steps * num_classes {
        return Err("Dimensions log_probs invalides pour beam_decode_log_probs.".to_string());
    }

    let symbols = alphabet::symbols();
    let mut beams = vec![BeamHyp {
        seq: Vec::new(),
        p_blank: 0.0,
        p_non_blank: f64::NEG_INFINITY,
    }];

    let sym_count = num_classes.saturating_sub(1);

    let space_id: Option<usize> = symbols.iter().position(|&ch| ch == ' ').map(|idx| idx + 1);
    let blank_pen = if blank_repeat_penalty.is_finite() && blank_repeat_penalty > 0.0 {
        blank_repeat_penalty
    } else {
        0.0
    };
    let spaced_pen = if spaced_repeat_penalty.is_finite() && spaced_repeat_penalty > 0.0 {
        spaced_repeat_penalty
    } else {
        0.0
    };

    for t in 0..t_steps {
        let row = &log_probs[t * num_classes..(t + 1) * num_classes];
        let mut next_map: HashMap<Vec<usize>, (f64, f64)> = HashMap::new();

        for hyp in &beams {
            let cur_total = hyp.total_log_prob();

            // 1. Transition vers le blanc CTC
            let lp_blank = row[CTC_BLANK_ID] as f64;
            accumulate_blank(&mut next_map, &hyp.seq, cur_total + lp_blank);

            // 2. Transitions vers les symboles (1..num_classes)
            let last_sym = hyp.seq.last().copied();
            for (c_id, &lp_raw) in row.iter().enumerate().skip(1).take(sym_count) {
                let lp_c = lp_raw as f64;

                if Some(c_id) == last_sym {
                    // Répétition du même caractère :
                    // - depuis p_non_blank, CTC fusionne avec le dernier caractère
                    accumulate_non_blank(&mut next_map, &hyp.seq, hyp.p_non_blank + lp_c);
                    // - depuis p_blank, un nouveau caractère identique est émis après un blanc
                    let mut extended = hyp.seq.clone();
                    extended.push(c_id);
                    accumulate_non_blank(&mut next_map, &extended, hyp.p_blank + lp_c - blank_pen);
                } else {
                    let mut extended = hyp.seq.clone();
                    extended.push(c_id);
                    let is_spaced_repeat = space_id.is_some()
                        && last_sym == space_id
                        && Some(c_id) != space_id
                        && hyp.seq.iter().rev().skip(1).take(3).any(|&sym| sym == c_id);
                    let extra_pen = if is_spaced_repeat { spaced_pen } else { 0.0 };
                    accumulate_non_blank(&mut next_map, &extended, cur_total + lp_c - extra_pen);
                }
            }
        }

        let mut candidates: Vec<BeamHyp> = next_map
            .into_iter()
            .map(|(seq, (p_blank, p_non_blank))| BeamHyp {
                seq,
                p_blank,
                p_non_blank,
            })
            .collect();

        candidates.sort_by(|a, b| {
            b.total_log_prob()
                .partial_cmp(&a.total_log_prob())
                .unwrap_or(std::cmp::Ordering::Equal)
        });
        candidates.truncate(beam_width);
        beams = candidates;
    }

    let best = beams
        .first()
        .ok_or_else(|| "Aucune hypothèse produite par le beam search.".to_string())?;

    let mut decoded = String::with_capacity(best.seq.len());
    for &id in &best.seq {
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
            curr[j + 1] = (prev[j + 1] + 1).min(curr[j] + 1).min(prev[j] + cost);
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
    fn beam_decode_handles_blanks_and_repeated_chars() {
        let target = alphabet::encode("été").unwrap();
        let c = alphabet::symbols().len() + 1;
        let t_steps = 5usize;
        let mut lp = vec![-10.0_f32; t_steps * c];

        let step_1 = c;
        let step_2 = c.saturating_mul(2);
        let step_3 = c.saturating_mul(3);
        let step_4 = c.saturating_mul(4);

        lp[target[0]] = -0.1;
        lp[step_1 + CTC_BLANK_ID] = -0.1;
        lp[step_2 + target[1]] = -0.1;
        lp[step_3 + CTC_BLANK_ID] = -0.1;
        lp[step_4 + target[0]] = -0.1;

        let decoded = beam_decode_log_probs(&lp, t_steps, c, 4).unwrap();
        assert_eq!(decoded, "été");
    }

    #[test]
    fn beam_decode_penalty_reduces_blank_separated_repeats() {
        let target = alphabet::encode("a").unwrap();
        let c = alphabet::symbols().len() + 1;
        let t_steps = 5usize;
        let mut lp = vec![-10.0_f32; t_steps * c];
        // Frame 0: 'a', Frame 1: blank, Frame 2: 'a', Frame 3: blank, Frame 4: 'a'
        lp[target[0]] = -0.2;
        lp[c + CTC_BLANK_ID] = -0.2;
        lp[2 * c + target[0]] = -0.2;
        lp[3 * c + CTC_BLANK_ID] = -0.2;
        lp[4 * c + target[0]] = -0.2;

        let unpenalized = beam_decode_log_probs_with_penalty(&lp, t_steps, c, 4, 0.0).unwrap();
        let penalized = beam_decode_log_probs_with_penalty(&lp, t_steps, c, 4, 0.5).unwrap();
        assert!(!unpenalized.is_empty());
        assert!(penalized.chars().count() <= unpenalized.chars().count());
    }

    #[test]
    fn beam_decode_penalizes_space_separated_char_repeats() {
        let a_id = alphabet::encode("a").unwrap()[0];
        let sp_id = alphabet::encode(" ").unwrap()[0];
        let c = alphabet::symbols().len() + 1;
        let seq_ids = [a_id, sp_id, a_id, sp_id, a_id];
        let t_steps = seq_ids.len();
        let mut lp = vec![-12.0_f32; t_steps * c];
        for (t, &id) in seq_ids.iter().enumerate() {
            lp[t * c + id] = -0.15;
        }

        let low_pen = beam_decode_log_probs_with_penalties(&lp, t_steps, c, 4, 0.25, 0.0).unwrap();
        let high_pen =
            beam_decode_log_probs_with_penalties(&lp, t_steps, c, 4, 0.35, 0.75).unwrap();
        let spaces_low = low_pen.chars().filter(|&ch| ch == ' ').count();
        let spaces_high = high_pen.chars().filter(|&ch| ch == ' ').count();
        assert!(spaces_high <= spaces_low);
    }

    #[test]
    fn beam_decode_penalizes_alternating_spaced_repeats() {
        let k_id = alphabet::encode("K").unwrap()[0];
        let s_id = alphabet::encode("s").unwrap()[0];
        let a_id = alphabet::encode("a").unwrap()[0];
        let sp_id = alphabet::encode(" ").unwrap()[0];
        let c = alphabet::symbols().len() + 1;
        let seq_ids = [k_id, sp_id, s_id, sp_id, a_id, sp_id, s_id, sp_id, a_id];
        let t_steps = seq_ids.len();
        let mut lp = vec![-12.0_f32; t_steps * c];
        for (t, &id) in seq_ids.iter().enumerate() {
            lp[t * c + id] = -0.15;
        }

        let no_spaced_pen =
            beam_decode_log_probs_with_penalties(&lp, t_steps, c, 4, 0.35, 0.0).unwrap();
        let with_window_pen =
            beam_decode_log_probs_with_penalties(&lp, t_steps, c, 4, 0.35, 0.75).unwrap();
        let spaces_no_pen = no_spaced_pen.chars().filter(|&ch| ch == ' ').count();
        let spaces_win_pen = with_window_pen.chars().filter(|&ch| ch == ' ').count();
        assert!(spaces_win_pen <= spaces_no_pen);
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
