use crate::ctc_loss;
use oel_ocr_core::alphabet;
use std::{
    fs::File,
    io::{BufReader, BufWriter, Read, Write},
    path::Path,
};

/// Nombre de pas de temps en sortie : largeur prétraitée / 4 (au moins 1).
pub fn output_time_steps(prep_width: usize) -> usize {
    (prep_width / 4).max(1)
}

/// Nombre total de classes CTC : `0` (blanc) + symboles de `alphabet::symbols()`.
pub fn num_classes() -> usize {
    alphabet::symbols().len() + 1
}

#[inline]
fn sigmoid(x: f32) -> f32 {
    if x >= 0.0 {
        1.0 / (1.0 + (-x).exp())
    } else {
        let e = x.exp();
        e / (1.0 + e)
    }
}

/// Cellule GRU unidirectionnelle de dimension d'entrée `in_dim` et état caché `hidden_dim`.
#[derive(Debug, Clone)]
struct GruLayer {
    in_dim: usize,
    hidden_dim: usize,
    w_ih: Vec<f32>,
    w_hh: Vec<f32>,
    b_ih: Vec<f32>,
    b_hh: Vec<f32>,
}

struct GruStepCache {
    z: Vec<f32>,
    r: Vec<f32>,
    n: Vec<f32>,
    hh_n: Vec<f32>,
    h_prev: Vec<f32>,
}

struct GruGrads<'a> {
    w_ih: &'a mut [f32],
    w_hh: &'a mut [f32],
    b_ih: &'a mut [f32],
    b_hh: &'a mut [f32],
}

impl GruLayer {
    fn new(in_dim: usize, hidden_dim: usize, seed: u64) -> Self {
        let mut s = seed.wrapping_add(0x9E3779B97F4A7C15);
        let mut next_f32 = |scale: f32| -> f32 {
            s ^= s << 13;
            s ^= s >> 7;
            s ^= s << 17;
            let u = ((s >> 40) as f32) / 16777216.0;
            (u * 2.0 - 1.0) * scale
        };

        let scale_ih = (1.0 / in_dim as f32).sqrt() * 0.5;
        let scale_hh = (1.0 / hidden_dim as f32).sqrt() * 0.5;

        let w_ih = (0..(3 * hidden_dim * in_dim))
            .map(|_| next_f32(scale_ih))
            .collect();
        let w_hh = (0..(3 * hidden_dim * hidden_dim))
            .map(|_| next_f32(scale_hh))
            .collect();
        let b_ih = vec![0.0; 3 * hidden_dim];
        let b_hh = vec![0.0; 3 * hidden_dim];

        Self {
            in_dim,
            hidden_dim,
            w_ih,
            w_hh,
            b_ih,
            b_hh,
        }
    }

    fn forward_seq(&self, x_seq: &[f32], t_steps: usize) -> (Vec<f32>, Vec<GruStepCache>) {
        let h_dim = self.hidden_dim;
        let mut h_out = vec![0.0_f32; t_steps * h_dim];
        let mut caches = Vec::with_capacity(t_steps);
        let mut h_prev = vec![0.0_f32; h_dim];

        for t in 0..t_steps {
            let x = &x_seq[t * self.in_dim..(t + 1) * self.in_dim];
            let mut z = vec![0.0_f32; h_dim];
            let mut r = vec![0.0_f32; h_dim];
            let mut n = vec![0.0_f32; h_dim];
            let mut hh_n = vec![0.0_f32; h_dim];
            let mut h_next = vec![0.0_f32; h_dim];

            for j in 0..h_dim {
                let mut gz = self.b_ih[j] + self.b_hh[j];
                let w_ih_z = &self.w_ih[j * self.in_dim..(j + 1) * self.in_dim];
                let w_hh_z = &self.w_hh[j * h_dim..(j + 1) * h_dim];
                for i in 0..self.in_dim {
                    gz += w_ih_z[i] * x[i];
                }
                for k in 0..h_dim {
                    gz += w_hh_z[k] * h_prev[k];
                }
                z[j] = sigmoid(gz);

                let jr = h_dim + j;
                let mut gr = self.b_ih[jr] + self.b_hh[jr];
                let w_ih_r = &self.w_ih[jr * self.in_dim..(jr + 1) * self.in_dim];
                let w_hh_r = &self.w_hh[jr * h_dim..(jr + 1) * h_dim];
                for i in 0..self.in_dim {
                    gr += w_ih_r[i] * x[i];
                }
                for k in 0..h_dim {
                    gr += w_hh_r[k] * h_prev[k];
                }
                r[j] = sigmoid(gr);

                let jn = 2 * h_dim + j;
                let mut ih_n = self.b_ih[jn];
                let w_ih_n = &self.w_ih[jn * self.in_dim..(jn + 1) * self.in_dim];
                for i in 0..self.in_dim {
                    ih_n += w_ih_n[i] * x[i];
                }

                let mut hhn = self.b_hh[jn];
                let w_hh_n = &self.w_hh[jn * h_dim..(jn + 1) * h_dim];
                for k in 0..h_dim {
                    hhn += w_hh_n[k] * h_prev[k];
                }
                hh_n[j] = hhn;
                n[j] = (ih_n + r[j] * hhn).tanh();

                h_next[j] = (1.0 - z[j]) * n[j] + z[j] * h_prev[j];
            }

            h_out[t * h_dim..(t + 1) * h_dim].copy_from_slice(&h_next);
            caches.push(GruStepCache {
                z,
                r,
                n,
                hh_n,
                h_prev: h_prev.clone(),
            });
            h_prev = h_next;
        }

        (h_out, caches)
    }

    fn backward_seq(
        &self,
        x_seq: &[f32],
        caches: &[GruStepCache],
        d_h_out: &[f32],
        grads: &mut GruGrads<'_>,
    ) {
        let t_steps = caches.len();
        let h_dim = self.hidden_dim;
        let mut dh_next = vec![0.0_f32; h_dim];

        for t in (0..t_steps).rev() {
            let c = &caches[t];
            let x = &x_seq[t * self.in_dim..(t + 1) * self.in_dim];
            let dh_ext = &d_h_out[t * h_dim..(t + 1) * h_dim];

            let mut dh = vec![0.0_f32; h_dim];
            for j in 0..h_dim {
                dh[j] = dh_ext[j] + dh_next[j];
            }

            let mut dz = vec![0.0_f32; h_dim];
            let mut dr = vec![0.0_f32; h_dim];
            let mut dn_pre = vec![0.0_f32; h_dim];
            let mut dhh_n = vec![0.0_f32; h_dim];

            for j in 0..h_dim {
                let dn = dh[j] * (1.0 - c.z[j]);
                dn_pre[j] = dn * (1.0 - c.n[j] * c.n[j]);

                let dz_raw = dh[j] * (c.h_prev[j] - c.n[j]);
                dz[j] = dz_raw * c.z[j] * (1.0 - c.z[j]);

                let dr_raw = dn_pre[j] * c.hh_n[j];
                dr[j] = dr_raw * c.r[j] * (1.0 - c.r[j]);

                dhh_n[j] = dn_pre[j] * c.r[j];
            }

            let mut dh_prev = vec![0.0_f32; h_dim];
            for j in 0..h_dim {
                dh_prev[j] += dh[j] * c.z[j];

                grads.b_ih[j] += dz[j];
                grads.b_hh[j] += dz[j];
                let gw_ih_z = &mut grads.w_ih[j * self.in_dim..(j + 1) * self.in_dim];
                for i in 0..self.in_dim {
                    gw_ih_z[i] += dz[j] * x[i];
                }
                let gw_hh_z = &mut grads.w_hh[j * h_dim..(j + 1) * h_dim];
                let w_hh_z = &self.w_hh[j * h_dim..(j + 1) * h_dim];
                for k in 0..h_dim {
                    gw_hh_z[k] += dz[j] * c.h_prev[k];
                    dh_prev[k] += dz[j] * w_hh_z[k];
                }

                let jr = h_dim + j;
                grads.b_ih[jr] += dr[j];
                grads.b_hh[jr] += dr[j];
                let gw_ih_r = &mut grads.w_ih[jr * self.in_dim..(jr + 1) * self.in_dim];
                for i in 0..self.in_dim {
                    gw_ih_r[i] += dr[j] * x[i];
                }
                let gw_hh_r = &mut grads.w_hh[jr * h_dim..(jr + 1) * h_dim];
                let w_hh_r = &self.w_hh[jr * h_dim..(jr + 1) * h_dim];
                for k in 0..h_dim {
                    gw_hh_r[k] += dr[j] * c.h_prev[k];
                    dh_prev[k] += dr[j] * w_hh_r[k];
                }

                let jn = 2 * h_dim + j;
                grads.b_ih[jn] += dn_pre[j];
                grads.b_hh[jn] += dhh_n[j];
                let gw_ih_n = &mut grads.w_ih[jn * self.in_dim..(jn + 1) * self.in_dim];
                for i in 0..self.in_dim {
                    gw_ih_n[i] += dn_pre[j] * x[i];
                }
                let gw_hh_n = &mut grads.w_hh[jn * h_dim..(jn + 1) * h_dim];
                let w_hh_n = &self.w_hh[jn * h_dim..(jn + 1) * h_dim];
                for k in 0..h_dim {
                    gw_hh_n[k] += dhh_n[j] * c.h_prev[k];
                    dh_prev[k] += dhh_n[j] * w_hh_n[k];
                }
            }

            dh_next = dh_prev;
        }
    }

    fn save_to(&self, w: &mut BufWriter<File>) -> Result<(), String> {
        write_f32_vec(w, &self.w_ih)?;
        write_f32_vec(w, &self.w_hh)?;
        write_f32_vec(w, &self.b_ih)?;
        write_f32_vec(w, &self.b_hh)?;
        Ok(())
    }

    fn load_from(
        r: &mut BufReader<File>,
        in_dim: usize,
        hidden_dim: usize,
    ) -> Result<Self, String> {
        let w_ih = read_f32_vec(r)?;
        let w_hh = read_f32_vec(r)?;
        let b_ih = read_f32_vec(r)?;
        let b_hh = read_f32_vec(r)?;
        Ok(Self {
            in_dim,
            hidden_dim,
            w_ih,
            w_hh,
            b_ih,
            b_hh,
        })
    }
}

/// Modèle séquentiel BiGRU + tête CTC en Rust pur avec optimiseur Adam intégré.
#[derive(Debug, Clone)]
pub struct CtcLineModel {
    pub in_dim: usize,
    pub hidden_dim: usize,
    pub num_classes: usize,
    gru_fwd: GruLayer,
    gru_bwd: GruLayer,
    w_out: Vec<f32>,
    b_out: Vec<f32>,
    adam_step: u64,
    m_state: Vec<f32>,
    v_state: Vec<f32>,
}

pub struct ForwardCache {
    pub t_steps: usize,
    x_fwd: Vec<f32>,
    x_bwd: Vec<f32>,
    caches_fwd: Vec<GruStepCache>,
    caches_bwd: Vec<GruStepCache>,
    bi_h: Vec<f32>,
    pub log_probs: Vec<f32>,
}

fn write_f32_vec(writer: &mut BufWriter<File>, data: &[f32]) -> Result<(), String> {
    let len = data.len() as u64;
    writer
        .write_all(&len.to_le_bytes())
        .map_err(|e| e.to_string())?;
    for &v in data {
        writer
            .write_all(&v.to_le_bytes())
            .map_err(|e| e.to_string())?;
    }
    Ok(())
}

fn read_u64(reader: &mut BufReader<File>) -> Result<usize, String> {
    let mut buf = [0u8; 8];
    reader.read_exact(&mut buf).map_err(|e| e.to_string())?;
    Ok(u64::from_le_bytes(buf) as usize)
}

fn read_f32_vec(reader: &mut BufReader<File>) -> Result<Vec<f32>, String> {
    let len = read_u64(reader)?;
    let mut out = Vec::with_capacity(len);
    let mut buf = [0u8; 4];
    for _ in 0..len {
        reader.read_exact(&mut buf).map_err(|e| e.to_string())?;
        out.push(f32::from_le_bytes(buf));
    }
    Ok(out)
}

impl CtcLineModel {
    pub fn new(hidden_dim: usize) -> Self {
        let stride_x = 4usize;
        let context_bands = 1usize;
        let patch_w = stride_x * (1 + 2 * context_bands);
        let in_dim = 32 * patch_w;
        let c = num_classes();

        let gru_fwd = GruLayer::new(in_dim, hidden_dim, 101);
        let gru_bwd = GruLayer::new(in_dim, hidden_dim, 202);

        let bi_dim = 2 * hidden_dim;
        let mut s = 303_u64.wrapping_add(0x9E3779B97F4A7C15);
        let scale_out = (1.0 / bi_dim as f32).sqrt() * 0.25;
        let mut w_out = Vec::with_capacity(c * bi_dim);
        for _ in 0..(c * bi_dim) {
            s ^= s << 13;
            s ^= s >> 7;
            s ^= s << 17;
            let u = ((s >> 40) as f32) / 16777216.0;
            w_out.push((u * 2.0 - 1.0) * scale_out);
        }
        let b_out = vec![0.0_f32; c];

        let mut model = Self {
            in_dim,
            hidden_dim,
            num_classes: c,
            gru_fwd,
            gru_bwd,
            w_out,
            b_out,
            adam_step: 0,
            m_state: Vec::new(),
            v_state: Vec::new(),
        };
        let total_params = model.param_count();
        model.m_state = vec![0.0_f32; total_params];
        model.v_state = vec![0.0_f32; total_params];
        model
    }

    fn param_count(&self) -> usize {
        self.gru_fwd.w_ih.len()
            + self.gru_fwd.w_hh.len()
            + self.gru_fwd.b_ih.len()
            + self.gru_fwd.b_hh.len()
            + self.gru_bwd.w_ih.len()
            + self.gru_bwd.w_hh.len()
            + self.gru_bwd.b_ih.len()
            + self.gru_bwd.b_hh.len()
            + self.w_out.len()
            + self.b_out.len()
    }

    pub fn build_sequence(
        &self,
        pixels_f32: &[f32],
        prep_width: usize,
    ) -> Result<(usize, Vec<f32>), String> {
        let h = 32usize;
        if pixels_f32.len() != h * prep_width || prep_width == 0 {
            return Err(format!(
                "Dimensions prétraitées invalides : len={}, width={prep_width}",
                pixels_f32.len()
            ));
        }

        let stride_x = 4usize;
        let t_steps = output_time_steps(prep_width);
        let mut x_seq = vec![0.0_f32; t_steps * self.in_dim];

        for t in 0..t_steps {
            let center_x = (t * stride_x) as isize;
            let mut feat_idx = 0usize;

            for band in -1_isize..=1 {
                for dx in 0..(stride_x as isize) {
                    let x = center_x + band * (stride_x as isize) + dx;
                    for y in 0..h {
                        let ink = if x >= 0 && (x as usize) < prep_width {
                            let p = pixels_f32[y * prep_width + (x as usize)];
                            (1.0 - p).clamp(0.0, 1.0)
                        } else {
                            0.0
                        };
                        x_seq[t * self.in_dim + feat_idx] = ink;
                        feat_idx += 1;
                    }
                }
            }
        }

        Ok((t_steps, x_seq))
    }

    pub fn forward(&self, pixels_f32: &[f32], prep_width: usize) -> Result<ForwardCache, String> {
        let (t_steps, x_fwd) = self.build_sequence(pixels_f32, prep_width)?;

        let mut x_bwd = vec![0.0_f32; t_steps * self.in_dim];
        for t in 0..t_steps {
            let src = &x_fwd[(t_steps - 1 - t) * self.in_dim..(t_steps - t) * self.in_dim];
            let dst = &mut x_bwd[t * self.in_dim..(t + 1) * self.in_dim];
            dst.copy_from_slice(src);
        }

        let (h_fwd, caches_fwd) = self.gru_fwd.forward_seq(&x_fwd, t_steps);
        let (h_bwd_rev, caches_bwd) = self.gru_bwd.forward_seq(&x_bwd, t_steps);

        let h_dim = self.hidden_dim;
        let bi_dim = 2 * h_dim;
        let mut bi_h = vec![0.0_f32; t_steps * bi_dim];
        let mut log_probs = vec![0.0_f32; t_steps * self.num_classes];

        for t in 0..t_steps {
            let hf = &h_fwd[t * h_dim..(t + 1) * h_dim];
            let hb = &h_bwd_rev[(t_steps - 1 - t) * h_dim..(t_steps - t) * h_dim];
            let row = &mut bi_h[t * bi_dim..(t + 1) * bi_dim];
            row[..h_dim].copy_from_slice(hf);
            row[h_dim..].copy_from_slice(hb);

            let mut logits = vec![0.0_f32; self.num_classes];
            for c_idx in 0..self.num_classes {
                let mut sum = self.b_out[c_idx];
                let w_row = &self.w_out[c_idx * bi_dim..(c_idx + 1) * bi_dim];
                for j in 0..bi_dim {
                    sum += w_row[j] * row[j];
                }
                logits[c_idx] = sum;
            }

            let max_l = logits.iter().copied().fold(f32::NEG_INFINITY, f32::max);
            let sum_exp: f32 = logits.iter().map(|&v| (v - max_l).exp()).sum();
            let log_z = max_l + sum_exp.ln();

            let lp_row = &mut log_probs[t * self.num_classes..(t + 1) * self.num_classes];
            for c_idx in 0..self.num_classes {
                lp_row[c_idx] = logits[c_idx] - log_z;
            }
        }

        Ok(ForwardCache {
            t_steps,
            x_fwd,
            x_bwd,
            caches_fwd,
            caches_bwd,
            bi_h,
            log_probs,
        })
    }

    pub fn train_step(
        &mut self,
        pixels_f32: &[f32],
        prep_width: usize,
        targets: &[usize],
        lr: f32,
    ) -> Result<f64, String> {
        let cache = self.forward(pixels_f32, prep_width)?;
        let (loss, grad_lp) = ctc_loss::ctc_loss_and_grad(
            &cache.log_probs,
            cache.t_steps,
            self.num_classes,
            targets,
        )?;

        let h_dim = self.hidden_dim;
        let bi_dim = 2 * h_dim;
        let t_steps = cache.t_steps;

        let mut g_w_out = vec![0.0_f32; self.w_out.len()];
        let mut g_b_out = vec![0.0_f32; self.b_out.len()];
        let mut d_h_fwd = vec![0.0_f32; t_steps * h_dim];
        let mut d_h_bwd_rev = vec![0.0_f32; t_steps * h_dim];

        for t in 0..t_steps {
            let lp_row = &cache.log_probs[t * self.num_classes..(t + 1) * self.num_classes];
            let g_lp_row = &grad_lp[t * self.num_classes..(t + 1) * self.num_classes];
            let bi_row = &cache.bi_h[t * bi_dim..(t + 1) * bi_dim];

            let mut dot_pg = 0.0_f32;
            for c_idx in 0..self.num_classes {
                dot_pg += lp_row[c_idx].exp() * g_lp_row[c_idx];
            }

            let mut d_logits = vec![0.0_f32; self.num_classes];
            for c_idx in 0..self.num_classes {
                let p = lp_row[c_idx].exp();
                let dl = g_lp_row[c_idx] - p * dot_pg;
                d_logits[c_idx] = dl;
                g_b_out[c_idx] += dl;

                let gw_row = &mut g_w_out[c_idx * bi_dim..(c_idx + 1) * bi_dim];
                for j in 0..bi_dim {
                    gw_row[j] += dl * bi_row[j];
                }
            }

            let df = &mut d_h_fwd[t * h_dim..(t + 1) * h_dim];
            let db = &mut d_h_bwd_rev[(t_steps - 1 - t) * h_dim..(t_steps - t) * h_dim];
            for c_idx in 0..self.num_classes {
                let dl = d_logits[c_idx];
                let w_row = &self.w_out[c_idx * bi_dim..(c_idx + 1) * bi_dim];
                for j in 0..h_dim {
                    df[j] += dl * w_row[j];
                    db[j] += dl * w_row[h_dim + j];
                }
            }
        }

        let mut gf_w_ih = vec![0.0_f32; self.gru_fwd.w_ih.len()];
        let mut gf_w_hh = vec![0.0_f32; self.gru_fwd.w_hh.len()];
        let mut gf_b_ih = vec![0.0_f32; self.gru_fwd.b_ih.len()];
        let mut gf_b_hh = vec![0.0_f32; self.gru_fwd.b_hh.len()];
        self.gru_fwd.backward_seq(
            &cache.x_fwd,
            &cache.caches_fwd,
            &d_h_fwd,
            &mut GruGrads {
                w_ih: &mut gf_w_ih,
                w_hh: &mut gf_w_hh,
                b_ih: &mut gf_b_ih,
                b_hh: &mut gf_b_hh,
            },
        );

        let mut gb_w_ih = vec![0.0_f32; self.gru_bwd.w_ih.len()];
        let mut gb_w_hh = vec![0.0_f32; self.gru_bwd.w_hh.len()];
        let mut gb_b_ih = vec![0.0_f32; self.gru_bwd.b_ih.len()];
        let mut gb_b_hh = vec![0.0_f32; self.gru_bwd.b_hh.len()];
        self.gru_bwd.backward_seq(
            &cache.x_bwd,
            &cache.caches_bwd,
            &d_h_bwd_rev,
            &mut GruGrads {
                w_ih: &mut gb_w_ih,
                w_hh: &mut gb_w_hh,
                b_ih: &mut gb_b_ih,
                b_hh: &mut gb_b_hh,
            },
        );

        let mut norm_sq = 0.0_f64;
        for slice in [
            &gf_w_ih[..],
            &gf_w_hh[..],
            &gf_b_ih[..],
            &gf_b_hh[..],
            &gb_w_ih[..],
            &gb_w_hh[..],
            &gb_b_ih[..],
            &gb_b_hh[..],
            &g_w_out[..],
            &g_b_out[..],
        ] {
            for &g in slice {
                norm_sq += (g as f64) * (g as f64);
            }
        }
        let norm = norm_sq.sqrt() as f32;
        let clip_scale = if norm > 5.0 { 5.0 / norm } else { 1.0 };

        self.adam_step += 1;
        let beta1 = 0.9_f32;
        let beta2 = 0.999_f32;
        let eps = 1e-8_f32;
        let bc1 = 1.0 - beta1.powi(self.adam_step as i32);
        let bc2 = 1.0 - beta2.powi(self.adam_step as i32);

        let mut offset = 0usize;
        let mut apply_adam = |params: &mut [f32], grads: &[f32]| {
            for i in 0..params.len() {
                let g = grads[i] * clip_scale;
                let idx = offset + i;
                self.m_state[idx] = beta1 * self.m_state[idx] + (1.0 - beta1) * g;
                self.v_state[idx] = beta2 * self.v_state[idx] + (1.0 - beta2) * g * g;
                let m_hat = self.m_state[idx] / bc1;
                let v_hat = self.v_state[idx] / bc2;
                params[i] -= lr * m_hat / (v_hat.sqrt() + eps);
            }
            offset += params.len();
        };

        apply_adam(&mut self.gru_fwd.w_ih, &gf_w_ih);
        apply_adam(&mut self.gru_fwd.w_hh, &gf_w_hh);
        apply_adam(&mut self.gru_fwd.b_ih, &gf_b_ih);
        apply_adam(&mut self.gru_fwd.b_hh, &gf_b_hh);
        apply_adam(&mut self.gru_bwd.w_ih, &gb_w_ih);
        apply_adam(&mut self.gru_bwd.w_hh, &gb_w_hh);
        apply_adam(&mut self.gru_bwd.b_ih, &gb_b_ih);
        apply_adam(&mut self.gru_bwd.b_hh, &gb_b_hh);
        apply_adam(&mut self.w_out, &g_w_out);
        apply_adam(&mut self.b_out, &g_b_out);

        Ok(loss)
    }

    /// Retourne `(log_probs, t_steps, num_classes)` pour le décodage par faisceau ou glouton.
    pub fn predict_log_probs(
        &self,
        pixels_f32: &[f32],
        prep_width: usize,
    ) -> Result<(Vec<f32>, usize, usize), String> {
        let cache = self.forward(pixels_f32, prep_width)?;
        Ok((cache.log_probs, cache.t_steps, self.num_classes))
    }

    #[allow(dead_code)]
    pub fn predict_frame_ids(
        &self,
        pixels_f32: &[f32],
        prep_width: usize,
    ) -> Result<Vec<usize>, String> {
        let cache = self.forward(pixels_f32, prep_width)?;
        let mut ids = Vec::with_capacity(cache.t_steps);
        for t in 0..cache.t_steps {
            let row = &cache.log_probs[t * self.num_classes..(t + 1) * self.num_classes];
            let mut best_c = 0usize;
            let mut best_val = f32::NEG_INFINITY;
            for (c_idx, &val) in row.iter().enumerate() {
                if val > best_val {
                    best_val = val;
                    best_c = c_idx;
                }
            }
            ids.push(best_c);
        }
        Ok(ids)
    }

    pub fn save(&self, path: &Path) -> Result<(), String> {
        let file = File::create(path).map_err(|e| e.to_string())?;
        let mut w = BufWriter::new(file);

        w.write_all(&(self.in_dim as u64).to_le_bytes())
            .map_err(|e| e.to_string())?;
        w.write_all(&(self.hidden_dim as u64).to_le_bytes())
            .map_err(|e| e.to_string())?;
        w.write_all(&(self.num_classes as u64).to_le_bytes())
            .map_err(|e| e.to_string())?;
        self.gru_fwd.save_to(&mut w)?;
        self.gru_bwd.save_to(&mut w)?;
        write_f32_vec(&mut w, &self.w_out)?;
        write_f32_vec(&mut w, &self.b_out)?;
        w.flush().map_err(|e| e.to_string())?;
        Ok(())
    }

    pub fn load_or_new(path: &Path, hidden_dim: usize) -> Result<(Self, bool), String> {
        if path.exists() {
            let loaded = Self::load(path)?;
            let expected = Self::new(hidden_dim);
            if loaded.in_dim != expected.in_dim || loaded.num_classes != expected.num_classes {
                return Err(format!(
                    "Incompatibilité des dimensions des poids existants ({}, {}) avec le modèle courant ({}, {}).",
                    loaded.in_dim, loaded.num_classes, expected.in_dim, expected.num_classes
                ));
            }
            if loaded.hidden_dim != hidden_dim {
                return Err(format!(
                    "Incompatibilité hidden_dim des poids existants ({}) avec la valeur demandée ({hidden_dim}).",
                    loaded.hidden_dim
                ));
            }
            Ok((loaded, true))
        } else {
            Ok((Self::new(hidden_dim), false))
        }
    }

    pub fn load(path: &Path) -> Result<Self, String> {
        let file = File::open(path).map_err(|e| e.to_string())?;
        let mut r = BufReader::new(file);

        let in_dim = read_u64(&mut r)?;
        let hidden_dim = read_u64(&mut r)?;
        let num_classes = read_u64(&mut r)?;
        let gru_fwd = GruLayer::load_from(&mut r, in_dim, hidden_dim)?;
        let gru_bwd = GruLayer::load_from(&mut r, in_dim, hidden_dim)?;
        let w_out = read_f32_vec(&mut r)?;
        let b_out = read_f32_vec(&mut r)?;

        let mut model = Self {
            in_dim,
            hidden_dim,
            num_classes,
            gru_fwd,
            gru_bwd,
            w_out,
            b_out,
            adam_step: 0,
            m_state: Vec::new(),
            v_state: Vec::new(),
        };
        let total = model.param_count();
        model.m_state = vec![0.0_f32; total];
        model.v_state = vec![0.0_f32; total];
        Ok(model)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn model_train_step_lowers_ctc_loss() {
        let mut model = CtcLineModel::new(16);
        let w = 64usize;
        let pixels = vec![0.5_f32; 32 * w];
        let targets = vec![1usize, 2usize];

        let loss0 = model.train_step(&pixels, w, &targets, 0.01).unwrap();
        let mut loss_last = loss0;
        for _ in 0..8 {
            loss_last = model.train_step(&pixels, w, &targets, 0.01).unwrap();
        }
        assert!(
            loss_last < loss0,
            "loss_last ({loss_last}) devrait être < loss0 ({loss0})"
        );
    }
}
