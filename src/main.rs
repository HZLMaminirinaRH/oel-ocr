mod alphabet;

use crossbeam_channel::bounded;
use image::ImageReader;
use serde::Serialize;
use std::{
    collections::BTreeMap,
    env,
    error::Error,
    fs::File,
    io::{BufRead, BufReader, BufWriter, Write},
    path::PathBuf,
    sync::Arc,
    thread,
};
use unicode_normalization::UnicodeNormalization;

#[derive(Debug)]
struct Task {
    index: usize,
    path: PathBuf,
    expected: String,
    target_ids: Vec<usize>,
}

#[derive(Debug, Serialize)]
struct ResultRow {
    line: usize,
    image: String,
    expected: String,
    target_ids: Vec<usize>,
    width: Option<u32>,
    height: Option<u32>,
    status: String,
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

        let (image_path, expected) = line
            .split_once('\t')
            .ok_or_else(|| format!("Ligne {} : tabulation manquante", index + 1))?;

        let expected: String = expected.nfc().collect();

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

fn process(task: Task) -> ResultRow {
    let Task {
        index,
        path,
        expected,
        target_ids,
    } = task;

    let image_name = path.display().to_string();

    let decoded = ImageReader::open(&path)
        .map_err(|e| e.to_string())
        .and_then(|reader| {
            reader
                .with_guessed_format()
                .map_err(|e| e.to_string())?
                .decode()
                .map_err(|e| e.to_string())
        });

    match decoded {
        Ok(image) => ResultRow {
            line: index + 1,
            image: image_name,
            expected,
            target_ids,
            width: Some(image.width()),
            height: Some(image.height()),
            status: "image chargée; OCR pas encore connecté".to_string(),
        },
        Err(error) => ResultRow {
            line: index + 1,
            image: image_name,
            expected,
            target_ids,
            width: None,
            height: None,
            status: format!("erreur de lecture : {error}"),
        },
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().collect();

    if args.len() != 4 {
        eprintln!(
            "Usage: {} <travailleurs> <annotations.tsv> <sortie.jsonl>",
            args[0]
        );
        std::process::exit(2);
    }

    let worker_count: usize = args[1].parse()?;

    if worker_count == 0 {
        return Err("Le nombre de travailleurs doit être supérieur à zéro.".into());
    }

    let tasks = load_manifest(&args[2])?;
    let total = tasks.len();
    let mut writer = BufWriter::new(File::create(&args[3])?);

    let capacity = worker_count.saturating_mul(2).max(1);
    let (task_tx, task_rx) = bounded::<Task>(capacity);
    let (result_tx, result_rx) = bounded::<ResultRow>(capacity);
    let task_rx = Arc::new(task_rx);

    let mut workers = Vec::with_capacity(worker_count);

    for _ in 0..worker_count {
        let rx = Arc::clone(&task_rx);
        let tx = result_tx.clone();

        workers.push(thread::spawn(move || {
            while let Ok(task) = rx.recv() {
                if tx.send(process(task)).is_err() {
                    break;
                }
            }
        }));
    }

    // Ferme le récepteur détenu par le thread principal.
    drop(task_rx);
    drop(result_tx);

    let producer = thread::spawn(move || {
        for task in tasks {
            if task_tx.send(task).is_err() {
                break;
            }
        }
    });

    // Les travailleurs peuvent finir dans un ordre différent de celui
    // du manifeste; on tamponne donc les résultats jusqu'à leur tour.
    let mut waiting = BTreeMap::new();
    let mut next_line = 1usize;

    while let Ok(row) = result_rx.recv() {
        waiting.insert(row.line, row);

        while let Some(row) = waiting.remove(&next_line) {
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

    println!("{total} image(s) chargée(s); sortie : {}", args[3]);
    Ok(())
}
