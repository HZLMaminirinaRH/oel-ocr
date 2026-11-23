mod alphabet;
mod ctc;
mod ctc_loss;
mod model;

use crossbeam_channel::bounded;
use image::{ImageReader, imageops};
use model::CtcLineModel;
use serde::Serialize;
use std::{
    collections::BTreeMap,
    env,
    error::Error,
    fs::File,
    io::{BufRead, BufReader, BufWriter, Write},
    path::{Path, PathBuf},
    sync::Arc,
    thread,
    time::Instant,
};

const TARGET_HEIGHT: u32 = 32;

#[derive(Debug)]
struct Task {
    index: usize,
    path: PathBuf,
    expected: String,
    target_ids: Vec<usize>,
}

struct PreparedSample {
    index: usize,
    target_ids: Vec<usize>,
    prep_width: u32,
    pixels_f32: Vec<f32>,
}

#[derive(Debug, Serialize)]
struct ResultRow {
    line: usize,
    image: String,
    expected: String,
    target_ids: Vec<usize>,
    width: Option<u32>,
    height: Option<u32>,
    prep_width: Option<u32>,
    prep_height: Option<u32>,
    predicted: Option<String>,
    cer: Option<f64>,
    wer: Option<f64>,
    status: String,
}

struct PreprocessedLine {
    width: u32,
    height: u32,
    pixels_f32: Vec<f32>,
}

fn preprocess_line(image: &image::DynamicImage) -> Result<PreprocessedLine, String> {
    let orig_w = image.width();
    let orig_h = image.height();

    if orig_w == 0 || orig_h == 0 {
        return Err("Dimensions d'image invalides (0 px)".to_string());
    }

    let scaled_w = ((orig_w as f64) * (TARGET_HEIGHT as f64) / (orig_h as f64))
        .round()
        .max(1.0) as u32;

    let gray = image.to_luma8();
    let resized = imageops::resize(&gray, scaled_w, TARGET_HEIGHT, imageops::FilterType::Triangle);

    let pixels_f32: Vec<f32> = resized.pixels().map(|p| (p.0[0] as f32) / 255.0).collect();

    Ok(PreprocessedLine {
        width: resized.width(),
        height: resized.height(),
        pixels_f32,
    })
}

fn load_manifest(path: &str) -> Result<Vec<Task>, Box<dyn Error>> {
    let file = File::open(path)?;
    let reader = BufReader::new(file);
    let mut tasks = Vec::new();

    for (index, line) in reader.lines().enumerate() {
        let line = line?;

        if line.trim().is_empty() {
            continue;
        }

        let (image_path, expected_raw) = line
            .split_once('\t')
            .ok_or_else(|| format!("Ligne {} : tabulation manquante", index + 1))?;

        let expected = alphabet::normalize(expected_raw);

        if image_path.is_empty() || expected.is_empty() {
            return Err(format!("Ligne {} : champ vide", index + 1).into());
        }

        let target_ids =
            alphabet::encode(&expected).map_err(|e| format!("Ligne {} : {e}", index + 1))?;

        tasks.push(Task {
            index: tasks.len(),
            path: PathBuf::from(image_path),
            expected,
            target_ids,
        });
    }

    Ok(tasks)
}

fn decode_and_preprocess(path: &Path) -> Result<(u32, u32, PreprocessedLine), String> {
    let image = ImageReader::open(path)
        .map_err(|e| e.to_string())?
        .with_guessed_format()
        .map_err(|e| e.to_string())?
        .decode()
        .map_err(|e| e.to_string())?;

    let orig_w = image.width();
    let orig_h = image.height();
    let prep = preprocess_line(&image)?;
    Ok((orig_w, orig_h, prep))
}

fn process_eval(task: Task, model: Option<&CtcLineModel>) -> ResultRow {
    let Task {
        index,
        path,
        expected,
        target_ids,
    } = task;

    let image_name = path.display().to_string();

    match decode_and_preprocess(&path) {
        Ok((orig_w, orig_h, prep)) => match model {
            Some(m) => match m
                .predict_frame_ids(&prep.pixels_f32, prep.width as usize)
                .and_then(|ids| ctc::greedy_decode(&ids))
            {
                Ok(pred) => {
                    let line_cer = ctc::cer(&expected, &pred);
                    let line_wer = ctc::wer(&expected, &pred);
                    ResultRow {
                        line: index + 1,
                        image: image_name,
                        expected,
                        target_ids,
                        width: Some(orig_w),
                        height: Some(orig_h),
                        prep_width: Some(prep.width),
                        prep_height: Some(prep.height),
                        predicted: Some(pred),
                        cer: Some(line_cer),
                        wer: Some(line_wer),
                        status: "ok".to_string(),
                    }
                }
                Err(inf_err) => ResultRow {
                    line: index + 1,
                    image: image_name,
                    expected,
                    target_ids,
                    width: Some(orig_w),
                    height: Some(orig_h),
                    prep_width: Some(prep.width),
                    prep_height: Some(prep.height),
                    predicted: None,
                    cer: None,
                    wer: None,
                    status: format!("erreur inférence : {inf_err}"),
                },
            },
            None => ResultRow {
                line: index + 1,
                image: image_name,
                expected,
                target_ids,
                width: Some(orig_w),
                height: Some(orig_h),
                prep_width: Some(prep.width),
                prep_height: Some(prep.height),
                predicted: None,
                cer: None,
                wer: None,
                status: "prétraité 32px; modèle CTC non chargé".to_string(),
            },
        },
        Err(error) => ResultRow {
            line: index + 1,
            image: image_name,
            expected,
            target_ids,
            width: None,
            height: None,
            prep_width: None,
            prep_height: None,
            predicted: None,
            cer: None,
            wer: None,
            status: format!("erreur de lecture : {error}"),
        },
    }
}

fn run_eval(
    worker_count: usize,
    manifest_path: &str,
    out_jsonl: &str,
    weights_path: Option<&str>,
) -> Result<(), Box<dyn Error>> {
    let started = Instant::now();
    let model = match weights_path {
        Some(p) => Some(Arc::new(CtcLineModel::load(Path::new(p))?)),
        None => None,
    };

    let tasks = load_manifest(manifest_path)?;
    let total = tasks.len();
    let mut writer = BufWriter::new(File::create(out_jsonl)?);

    let capacity = worker_count.saturating_mul(2).max(1);
    let (task_tx, task_rx) = bounded::<Task>(capacity);
    let (result_tx, result_rx) = bounded::<ResultRow>(capacity);
    let task_rx = Arc::new(task_rx);

    let mut workers = Vec::with_capacity(worker_count);

    for _ in 0..worker_count {
        let rx = Arc::clone(&task_rx);
        let tx = result_tx.clone();
        let m_ref = model.clone();

        workers.push(thread::spawn(move || {
            while let Ok(task) = rx.recv() {
                let row = process_eval(task, m_ref.as_deref());
                if tx.send(row).is_err() {
                    break;
                }
            }
        }));
    }

    drop(task_rx);
    drop(result_tx);

    let producer = thread::spawn(move || {
        for task in tasks {
            if task_tx.send(task).is_err() {
                break;
            }
        }
    });

    let mut waiting = BTreeMap::new();
    let mut next_line = 1usize;
    let mut sum_cer = 0.0_f64;
    let mut sum_wer = 0.0_f64;
    let mut scored_count = 0usize;

    while let Ok(row) = result_rx.recv() {
        waiting.insert(row.line, row);

        while let Some(row) = waiting.remove(&next_line) {
            if let (Some(c), Some(w)) = (row.cer, row.wer) {
                sum_cer += c;
                sum_wer += w;
                scored_count += 1;
            }
            serde_json::to_writer(&mut writer, &row)?;
            writer.write_all(b"\n")?;
            next_line += 1;
        }
    }

    producer.join().map_err(|_| "Le producteur a échoué.")?;
    for worker in workers {
        worker.join().map_err(|_| "Un travailleur a échoué.")?;
    }

    writer.flush()?;

    if next_line != total + 1 {
        return Err(format!(
            "Résultats incomplets : {} sur {} lignes écrites.",
            next_line - 1,
            total
        )
        .into());
    }

    let elapsed_ms = started.elapsed().as_millis();
    if scored_count > 0 {
        println!(
            "{total} image(s) évaluée(s) en {elapsed_ms} ms | CER moyen : {:.4} | WER moyen : {:.4} | sortie : {out_jsonl}",
            sum_cer / (scored_count as f64),
            sum_wer / (scored_count as f64)
        );
    } else {
        println!("{total} image(s) prétraitée(s) en {elapsed_ms} ms; sortie : {out_jsonl}");
    }

    Ok(())
}

fn prepare_dataset_parallel(
    worker_count: usize,
    tasks: Vec<Task>,
) -> Result<Vec<PreparedSample>, Box<dyn Error>> {
    let total = tasks.len();
    let capacity = worker_count.saturating_mul(2).max(1);
    let (task_tx, task_rx) = bounded::<Task>(capacity);
    let (res_tx, res_rx) = bounded::<Result<PreparedSample, String>>(capacity);
    let task_rx = Arc::new(task_rx);

    let mut workers = Vec::with_capacity(worker_count);
    for _ in 0..worker_count {
        let rx = Arc::clone(&task_rx);
        let tx = res_tx.clone();
        workers.push(thread::spawn(move || {
            while let Ok(task) = rx.recv() {
                let item = decode_and_preprocess(&task.path).map(|(_, _, prep)| PreparedSample {
                    index: task.index,
                    target_ids: task.target_ids,
                    prep_width: prep.width,
                    pixels_f32: prep.pixels_f32,
                });
                if tx.send(item).is_err() {
                    break;
                }
            }
        }));
    }

    drop(task_rx);
    drop(res_tx);

    let producer = thread::spawn(move || {
        for task in tasks {
            if task_tx.send(task).is_err() {
                break;
            }
        }
    });

    let mut samples = Vec::with_capacity(total);
    for item in res_rx {
        samples.push(item?);
    }

    producer.join().map_err(|_| "Le producteur a échoué.")?;
    for worker in workers {
        worker.join().map_err(|_| "Un travailleur a échoué.")?;
    }

    samples.sort_by_key(|s| s.index);
    Ok(samples)
}

fn run_train(
    worker_count: usize,
    train_tsv: &str,
    weights_out: &str,
    epochs: usize,
    lr: f32,
) -> Result<(), Box<dyn Error>> {
    let started = Instant::now();
    let tasks = load_manifest(train_tsv)?;
    if tasks.is_empty() {
        return Err("Le manifeste d'entraînement est vide.".into());
    }

    let samples = prepare_dataset_parallel(worker_count, tasks)?;
    let mut model = CtcLineModel::new(128);

    for epoch in 1..=epochs {
        let mut total_loss = 0.0_f64;
        for sample in &samples {
            let loss = model.train_step(
                &sample.pixels_f32,
                sample.prep_width as usize,
                &sample.target_ids,
                lr,
            )?;
            total_loss += loss;
        }

        let avg_loss = total_loss / (samples.len() as f64);
        if epoch == 1 || epoch % 10 == 0 || epoch == epochs {
            let first = &samples[0];
            let pred = model
                .predict_frame_ids(&first.pixels_f32, first.prep_width as usize)
                .and_then(|ids| ctc::greedy_decode(&ids))
                .unwrap_or_default();
            println!(
                "Époque {epoch:>3}/{epochs} | perte CTC moyenne : {avg_loss:.4} | exemple 1 : {:?}",
                pred
            );
        }
    }

    model.save(Path::new(weights_out))?;
    let elapsed_s = started.elapsed().as_secs_f32();
    println!(
        "Entraînement terminé en {elapsed_s:.2} s; poids sauvegardés : {weights_out}"
    );
    Ok(())
}

fn print_usage(bin: &str) {
    eprintln!("Usage :");
    eprintln!("  {bin} <travailleurs> <annotations.tsv> <sortie.jsonl>");
    eprintln!("  {bin} eval <travailleurs> <annotations.tsv> <sortie.jsonl> [poids.bin]");
    eprintln!("  {bin} train <travailleurs> <train.tsv> <poids_sortie.bin> [epochs] [lr]");
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().collect();

    if args.len() < 4 {
        print_usage(&args[0]);
        std::process::exit(2);
    }

    match args[1].as_str() {
        "train" => {
            if args.len() < 5 || args.len() > 7 {
                print_usage(&args[0]);
                std::process::exit(2);
            }
            let worker_count: usize = args[2].parse()?;
            if worker_count == 0 {
                return Err("Le nombre de travailleurs doit être supérieur à zéro.".into());
            }
            let epochs: usize = if args.len() >= 6 { args[5].parse()? } else { 40 };
            let lr: f32 = if args.len() == 7 { args[6].parse()? } else { 0.05 };
            run_train(worker_count, &args[3], &args[4], epochs, lr)
        }
        "eval" => {
            if args.len() < 5 || args.len() > 6 {
                print_usage(&args[0]);
                std::process::exit(2);
            }
            let worker_count: usize = args[2].parse()?;
            if worker_count == 0 {
                return Err("Le nombre de travailleurs doit être supérieur à zéro.".into());
            }
            let weights = args.get(5).map(|s| s.as_str());
            run_eval(worker_count, &args[3], &args[4], weights)
        }
        _ => {
            if args.len() != 4 {
                print_usage(&args[0]);
                std::process::exit(2);
            }
            let worker_count: usize = args[1].parse()?;
            if worker_count == 0 {
                return Err("Le nombre de travailleurs doit être supérieur à zéro.".into());
            }
            run_eval(worker_count, &args[2], &args[3], None)
        }
    }
}
