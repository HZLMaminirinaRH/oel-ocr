use crate::alphabet::CTC_BLANK_ID;

const NEG_INF: f64 = f64::NEG_INFINITY;

fn log_sum_exp(a: f64, b: f64) -> f64 {
    if a == NEG_INF {
        return b;
    }
    if b == NEG_INF {
        return a;
    }
    let max_val = a.max(b);
    max_val + ((a - max_val).exp() + (b - max_val).exp()).ln()
}

/// Construit la séquence étendue avec blancs : `[blank, y_0, blank, y_1, ..., y_{L-1}, blank]`.
pub fn build_extended_labels(targets: &[usize]) -> Vec<usize> {
    let mut ext = Vec::with_capacity(targets.len() * 2 + 1);
    ext.push(CTC_BLANK_ID);
    for &t in targets {
        ext.push(t);
        ext.push(CTC_BLANK_ID);
    }
    ext
}

/// Calcule la perte CTC négative log-vraisemblance et le gradient `d(loss)/d(log_probs)`.
/// - `log_probs`: slice aplatie de taille `t_steps * num_classes` (ligne `t`, colonne `c`).
/// - `t_steps`: nombre de pas de temps `T`.
/// - `num_classes`: nombre de classes `C` (incluant `CTC_BLANK_ID == 0`).
/// - `targets`: identifiants cibles (`>= 1`).
pub fn ctc_loss_and_grad(
    log_probs: &[f32],
    t_steps: usize,
    num_classes: usize,
    targets: &[usize],
) -> Result<(f64, Vec<f32>), String> {
    if t_steps == 0 || num_classes == 0 {
        return Err("t_steps et num_classes doivent être strictement positifs.".to_string());
    }
    if log_probs.len() != t_steps * num_classes {
        return Err(format!(
            "Taille log_probs invalide : attendu {}, reçu {}.",
            t_steps * num_classes,
            log_probs.len()
        ));
    }
    if targets.is_empty() {
        return Err("La séquence cible ne peut pas être vide.".to_string());
    }

    let ext = build_extended_labels(targets);
    let s_len = ext.len();

    if t_steps < s_len {
        return Err(format!(
            "Séquence trop courte pour CTC : t_steps ({t_steps}) < labels étendus ({s_len})."
        ));
    }

    let lp = |t: usize, c: usize| -> f64 { log_probs[t * num_classes + c] as f64 };

    // Forward pass : log_alpha[t * s_len + s]
    let mut log_alpha = vec![NEG_INF; t_steps * s_len];
    log_alpha[0] = lp(0, ext[0]);
    if s_len > 1 {
        log_alpha[1] = lp(0, ext[1]);
    }

    for t in 1..t_steps {
        for s in 0..s_len {
            let c = ext[s];
            let mut acc = log_alpha[(t - 1) * s_len + s];

            if s >= 1 {
                acc = log_sum_exp(acc, log_alpha[(t - 1) * s_len + (s - 1)]);
            }

            // Transition directe depuis s-2 si ce n'est pas un blanc et pas identique à ext[s-2]
            if s >= 2 && c != CTC_BLANK_ID && ext[s - 2] != c {
                acc = log_sum_exp(acc, log_alpha[(t - 1) * s_len + (s - 2)]);
            }

            log_alpha[t * s_len + s] = acc + lp(t, c);
        }
    }

    let last_t = (t_steps - 1) * s_len;
    let total_log_prob = if s_len > 1 {
        log_sum_exp(log_alpha[last_t + s_len - 1], log_alpha[last_t + s_len - 2])
    } else {
        log_alpha[last_t]
    };

    if !total_log_prob.is_finite() {
        return Err("Probabilité CTC non finie (alignement impossible).".to_string());
    }

    // Backward pass : log_beta[t * s_len + s]
    let mut log_beta = vec![NEG_INF; t_steps * s_len];
    log_beta[last_t + s_len - 1] = 0.0;
    if s_len > 1 {
        log_beta[last_t + s_len - 2] = 0.0;
    }

    for t in (0..(t_steps - 1)).rev() {
        for s in 0..s_len {
            let mut acc = log_beta[(t + 1) * s_len + s] + lp(t + 1, ext[s]);

            if s + 1 < s_len {
                acc = log_sum_exp(
                    acc,
                    log_beta[(t + 1) * s_len + (s + 1)] + lp(t + 1, ext[s + 1]),
                );
            }

            if s + 2 < s_len {
                let next_c = ext[s + 2];
                if next_c != CTC_BLANK_ID && ext[s] != next_c {
                    acc = log_sum_exp(
                        acc,
                        log_beta[(t + 1) * s_len + (s + 2)] + lp(t + 1, next_c),
                    );
                }
            }

            log_beta[t * s_len + s] = acc;
        }
    }

    // Postérieures gamma(t, s) = exp(log_alpha(t, s) + log_beta(t, s) - total_log_prob)
    // Gradient par rapport à log_probs(t, c) : grad = exp(log_probs(t, c)) - sum_{s : ext[s] == c} gamma(t, s)
    let mut grad = vec![0.0_f64; t_steps * num_classes];

    for t in 0..t_steps {
        let mut gamma_by_class = vec![0.0_f64; num_classes];
        for s in 0..s_len {
            let log_gamma = log_alpha[t * s_len + s] + log_beta[t * s_len + s] - total_log_prob;
            if log_gamma > -100.0 {
                gamma_by_class[ext[s]] += log_gamma.exp();
            }
        }

        for c in 0..num_classes {
            let prob_c = lp(t, c).exp();
            grad[t * num_classes + c] = prob_c - gamma_by_class[c];
        }
    }

    let loss = -total_log_prob;
    let grad_f32: Vec<f32> = grad.into_iter().map(|g| g as f32).collect();
    Ok((loss, grad_f32))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ctc_loss_decreases_when_moving_along_gradient() {
        let t_steps = 8;
        let num_classes = 4; // 0 = blank, 1 = 'a', 2 = 'b', 3 = 'c'
        let targets = vec![1, 2]; // "ab"

        // Logits initiaux uniformes -> log_probs = -ln(4)
        let init_lp = -(num_classes as f32).ln();
        let mut log_probs = vec![init_lp; t_steps * num_classes];

        let (loss0, grad0) = ctc_loss_and_grad(&log_probs, t_steps, num_classes, &targets).unwrap();
        assert!(loss0.is_finite() && loss0 > 0.0);

        // Petit pas de descente de gradient + re-normalisation log-softmax par pas de temps
        let lr = 0.2_f32;
        for t in 0..t_steps {
            for c in 0..num_classes {
                let idx = t * num_classes + c;
                log_probs[idx] -= lr * grad0[idx];
            }
            let slice = &mut log_probs[t * num_classes..(t + 1) * num_classes];
            let max_v = slice.iter().copied().fold(f32::NEG_INFINITY, f32::max);
            let sum_exp: f32 = slice.iter().map(|&v| (v - max_v).exp()).sum();
            let log_z = max_v + sum_exp.ln();
            for v in slice.iter_mut() {
                *v -= log_z;
            }
        }

        let (loss1, _) = ctc_loss_and_grad(&log_probs, t_steps, num_classes, &targets).unwrap();
        assert!(loss1 < loss0, "loss1 ({loss1}) devrait être < loss0 ({loss0})");
    }
}
