#!/usr/bin/env python3
"""Génère un rapport complet (console + fichier .txt) des métriques OCR pour la suite de l'entraînement."""

import argparse
import json
import re
import statistics
import sys
from datetime import datetime, timezone
from pathlib import Path


def parse_jsonl_records(jsonl_path: Path) -> list[dict]:
    records: list[dict] = []
    for raw in jsonl_path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line:
            continue
        try:
            rec = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(rec, dict):
            records.append(rec)
    return records


def summarize_records(records: list[dict]) -> dict | None:
    if not records:
        return None
    cers: list[float] = []
    wers: list[float] = []
    samples: list[dict] = []

    for rec in records:
        cer = next((float(rec[k]) for k in ("cer", "CER", "char_error_rate") if isinstance(rec.get(k), (int, float))), None)
        wer = next((float(rec[k]) for k in ("wer", "WER", "word_error_rate") if isinstance(rec.get(k), (int, float))), None)
        if cer is not None:
            cers.append(cer)
        if wer is not None:
            wers.append(wer)
        samples.append({
            "line": rec.get("line"),
            "expected": str(rec.get("expected", "")),
            "predicted": str(rec.get("predicted", "")),
            "cer": cer if cer is not None else float("nan"),
            "wer": wer if wer is not None else float("nan"),
        })

    return {
        "n": len(records),
        "cer_mean": statistics.mean(cers) if cers else float("nan"),
        "cer_median": statistics.median(cers) if cers else float("nan"),
        "cer_min": min(cers) if cers else float("nan"),
        "cer_max": max(cers) if cers else float("nan"),
        "wer_mean": statistics.mean(wers) if wers else float("nan"),
        "samples": samples,
    }


def detect_lang(path: Path, root: Path) -> str:
    rel_parts = path.relative_to(root).parts
    for part in rel_parts:
        m = re.match(r"^oel-ocr-([a-z]{2,3})-eval", part)
        if m:
            return m.group(1)
    for part in rel_parts[:-1]:
        if re.fullmatch(r"[a-z]{2,3}", part):
            return part
    return "unknown"


def detect_split(path: Path) -> str | None:
    name = path.name.lower()
    for split in ("train", "val", "test"):
        if name.startswith(f"{split}-") or name.startswith(f"{split}_") or f"_{split}." in name or f"-{split}." in name:
            return split
    return None


def resolve_target_dir(base_dir: Path, run_id: str | None) -> tuple[Path, str]:
    if run_id:
        candidate = base_dir / f"run_{run_id}"
        return (candidate if candidate.exists() else base_dir), run_id
    runs = sorted(
        [d for d in base_dir.iterdir() if d.is_dir() and d.name.startswith("run_")],
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )
    if runs:
        rid = runs[0].name.removeprefix("run_")
        return runs[0], rid
    return base_dir, "latest"


def diagnose_language(lang: str, splits: dict[str, dict]) -> str:
    tr = splits.get("train", {}).get("cer_mean", float("nan"))
    va = splits.get("val", {}).get("cer_mean", float("nan"))
    te = splits.get("test", {}).get("cer_mean", float("nan"))
    gap = te - tr

    if tr > 0.72:
        return "Sous-apprentissage fort (Train CER > 0.72) : augmenter epochs (ex: 150-200) ou ajuster lr (0.005-0.015)."
    if gap > 0.15:
        return f"Écart de généralisation élevé (Test - Train = +{gap:.4f}) : enrichir les variations de police/bruit ou le volume de train."
    if te > 0.50:
        return "Convergence amorcée mais encore haute : poursuivre l'entraînement ou tester hidden_dim=160/192."
    return "Bonne convergence : prêt pour validation sur cas réels dégradés."


def build_report(target: Path, run_id: str, metrics: dict[str, dict[str, dict]]) -> str:
    lines: list[str] = []
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    lines.append("=" * 96)
    lines.append(f"RAPPORT D'ANALYSE OEL-OCR — RUN {run_id}")
    lines.append(f"Généré le : {now_utc}")
    lines.append(f"Source    : {target}")
    lines.append("=" * 96)
    lines.append("")

    # 1. Tableau global Train / Val / Test
    lines.append("1. SYNTHÈSE GLOBALE (CER / WER MOYENS ET ÉCART DE GÉNÉRALISATION)")
    lines.append("-" * 96)
    header = (
        f"{'Lang':<6} | {'Train CER / WER (N)':<23} | {'Val CER / WER (N)':<23} | "
        f"{'Test CER / WER (N)':<23} | {'Gap Te-Tr':<9}"
    )
    lines.append(header)
    lines.append("-" * len(header))

    def fmt_cell(entry: dict | None) -> str:
        if not entry:
            return "-"
        return f"{entry['cer_mean']:.4f} / {entry['wer_mean']:.4f} ({entry['n']})"

    sorted_langs = sorted(
        metrics.keys(),
        key=lambda lg: metrics[lg].get("test", {}).get("cer_mean", float("inf")),
    )

    for lang in sorted_langs:
        row = metrics[lang]
        tr_cer = row.get("train", {}).get("cer_mean", float("nan"))
        te_cer = row.get("test", {}).get("cer_mean", float("nan"))
        gap_str = f"{te_cer - tr_cer:+.4f}" if tr_cer == tr_cer and te_cer == te_cer else "-"
        lines.append(
            f"{lang:<6} | {fmt_cell(row.get('train')):<23} | {fmt_cell(row.get('val')):<23} | "
            f"{fmt_cell(row.get('test')):<23} | {gap_str:<9}"
        )

    lines.append("")

    # 2. Distribution CER sur Test & Diagnostic pour la suite
    lines.append("2. DISTRIBUTION TEST & DIAGNOSTIC POUR LE PROCHAIN ENTRAÎNEMENT")
    lines.append("-" * 96)
    for lang in sorted_langs:
        te = metrics[lang].get("test")
        diag = diagnose_language(lang, metrics[lang])
        if te:
            lines.append(
                f"[{lang.upper()}] Test CER -> moy: {te['cer_mean']:.4f} | méd: {te['cer_median']:.4f} | "
                f"min: {te['cer_min']:.4f} | max: {te['cer_max']:.4f} | WER moy: {te['wer_mean']:.4f}"
            )
        else:
            lines.append(f"[{lang.upper()}] Données test absentes.")
        lines.append(f"     -> Action recommandée : {diag}")
    lines.append("")

    # 3. Échantillons de prédictions Test (meilleures et pires lignes par langue)
    lines.append("3. ANALYSE QUALITATIVE SUR TEST (MEILLEURE ET PIRE PRÉDICTION PAR LANGUE)")
    lines.append("-" * 96)
    for lang in sorted_langs:
        te = metrics[lang].get("test")
        if not te or not te["samples"]:
            continue
        ordered = sorted(te["samples"], key=lambda s: s["cer"])
        best = ordered[0]
        worst = ordered[-1]
        lines.append(f"--- Langue : {lang.upper()} ---")
        lines.append(f"  [Meilleure | CER={best['cer']:.4f} | WER={best['wer']:.4f}]")
        lines.append(f"    Attendu : {best['expected']}")
        lines.append(f"    Prédit  : {best['predicted']}")
        lines.append(f"  [Pire      | CER={worst['cer']:.4f} | WER={worst['wer']:.4f}]")
        lines.append(f"    Attendu : {worst['expected']}")
        lines.append(f"    Prédit  : {worst['predicted']}")
        lines.append("")

    return "\n".join(lines)



def _levenshtein_chars(a: str, b: str) -> int:
    ca = list(a)
    cb = list(b)
    n, m = len(ca), len(cb)
    if n == 0:
        return m
    if m == 0:
        return n
    prev = list(range(m + 1))
    for i in range(1, n + 1):
        curr = [i] + [0] * m
        ai = ca[i - 1]
        for j in range(1, m + 1):
            cost = 0 if ai == cb[j - 1] else 1
            curr[j] = min(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
        prev = curr
    return prev[m]


def spacing_word_diagnostics(rows: list[dict]) -> dict[str, float]:
    """Calcule des indicateurs ciblés sur l'excès d'espaces/mots et le CER hors espaces."""
    if not rows:
        return {
            "space_delta_mean": 0.0,
            "excess_space_rate": 0.0,
            "word_delta_mean": 0.0,
            "word_inflation_rate": 0.0,
            "nospace_cer_mean": 0.0,
        }

    space_deltas: list[float] = []
    excess_spaces_per_char: list[float] = []
    word_deltas: list[float] = []
    inflated_word_lines = 0
    nospace_cers: list[float] = []

    for row in rows:
        ref = str(
            row.get("target")
            or row.get("reference")
            or row.get("expected")
            or row.get("text")
            or row.get("gt")
            or ""
        )
        pred = str(
            row.get("prediction")
            or row.get("pred")
            or row.get("hypothesis")
            or row.get("hyp")
            or ""
        )

        ref_spaces = ref.count(" ")
        pred_spaces = pred.count(" ")
        sp_delta = float(pred_spaces - ref_spaces)
        space_deltas.append(sp_delta)
        excess_spaces_per_char.append(max(0.0, sp_delta) / max(1, len(ref)))

        ref_words = ref.split()
        pred_words = pred.split()
        w_delta = float(len(pred_words) - len(ref_words))
        word_deltas.append(w_delta)
        if len(pred_words) > max(1, len(ref_words)) * 1.5:
            inflated_word_lines += 1

        ref_nospace = "".join(ref.split())
        pred_nospace = "".join(pred.split())
        if ref_nospace:
            nospace_cers.append(_levenshtein_chars(ref_nospace, pred_nospace) / len(ref_nospace))
        else:
            nospace_cers.append(0.0 if not pred_nospace else 1.0)

    n = float(len(rows))
    return {
        "space_delta_mean": sum(space_deltas) / n,
        "excess_space_rate": sum(excess_spaces_per_char) / n,
        "word_delta_mean": sum(word_deltas) / n,
        "word_inflation_rate": inflated_word_lines / n,
        "nospace_cer_mean": sum(nospace_cers) / n,
    }

def main() -> int:
    parser = argparse.ArgumentParser(description="Produit un résumé complet train/val/test en fichier .txt.")
    parser.add_argument(
        "--dir",
        type=Path,
        default=Path.home() / "storage" / "downloads" / "oel-ocr-metrics",
        help="Dossier racine des artefacts (défaut: ~/storage/downloads/oel-ocr-metrics)",
    )
    parser.add_argument(
        "--run-id",
        type=str,
        default=None,
        help="ID du run GitHub Actions (ex: 45584284541) ou dossier run_<id>",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=None,
        help="Chemin du fichier .txt de sortie (défaut: <dir>/rapport_run_<id>.txt)",
    )
    args = parser.parse_args()

    if not args.dir.exists():
        print(f"Dossier introuvable : {args.dir}", file=sys.stderr)
        return 1

    target, resolved_id = resolve_target_dir(args.dir, args.run_id)
    metrics: dict[str, dict[str, dict]] = {}

    for fpath in sorted(target.rglob("*.jsonl")):
        if not fpath.is_file():
            continue
        split = detect_split(fpath)
        if not split:
            continue
        lang = detect_lang(fpath, target)
        records = parse_jsonl_records(fpath)
        summary = summarize_records(records)
        if summary is not None:
            metrics.setdefault(lang, {})[split] = summary

    if not metrics:
        print(f"Aucune métrique JSONL trouvée dans : {target}", file=sys.stderr)
        return 1

    report_text = build_report(target, resolved_id, metrics)
    out_path = args.output if args.output else (args.dir / f"rapport_run_{resolved_id}.txt")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(report_text + "\n", encoding="utf-8")

    print(report_text)
    print(f"\nRapport enregistré dans : {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())


if __name__ == "__main__":
    import json
    import sys

    for arg in sys.argv[1:]:
        p = Path(arg)
        if p.is_file() and p.suffix == ".jsonl":
            entries = [
                json.loads(line)
                for line in p.read_text(encoding="utf-8", errors="replace").splitlines()
                if line.strip()
            ]
            if entries:
                diag = spacing_word_diagnostics(entries)
                print(
                    f"[DIAG {p.name}] d_espaces={diag['space_delta_mean']:+.2f} "
                    f"tx_esp_exc={diag['excess_space_rate']:.4f} "
                    f"d_mots={diag['word_delta_mean']:+.2f} "
                    f"infl_mots={diag['word_inflation_rate']:.2%} "
                    f"cer_sans_esp={diag['nospace_cer_mean']:.4f}"
                )
