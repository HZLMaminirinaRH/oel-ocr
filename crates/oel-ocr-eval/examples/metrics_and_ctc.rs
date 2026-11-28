use oel_ocr_eval::{collapse_ctc_ids, evaluate_line, greedy_decode_ids};

fn main() {
    let reference = "ligne de référence";
    let hypothesis = "ligne de reference";
    let report = evaluate_line(reference, hypothesis);

    let collapsed = collapse_ctc_ids(&[0, 1, 1, 0, 2, 2, 0], 0);
    let text = greedy_decode_ids(&[0, 1, 1, 0, 2, 2, 0], 0, |id| match id {
        1 => Ok('a'),
        2 => Ok('b'),
        _ => Err(format!("id inconnu {id}")),
    })
    .unwrap();

    println!(
        "CER={:.4} WER={:.4} CER_SANS_ESP={:.4} d_mots={} d_esp={} collapsed={:?} decoded={}",
        report.cer, report.wer, report.cer_sans_esp, report.d_mots, report.d_esp, collapsed, text
    );
}
