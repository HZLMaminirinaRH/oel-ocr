#!/usr/bin/env python3
"""Résumé comparatif des métriques OCR (train / val / test) depuis les artefacts GitHub Actions."""

import argparse
import json
import re
import sys
from pathlib import Path


def parse_jsonl_metrics(jsonl_path: Path) -> tuple[int, float, float] | None:
    """Calcule (nb_lignes, cer_moyen, wer_moyen) depuis un fichier *-eval.jsonl."""
    cers: list[float] = []
    wers: list[float] = []
    count = 0

    for raw in jsonl_path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line:
            continue
        try:
            rec = json.loads(line)
        except json.JSONDecodeError:
            continue
        if not isinstance(rec, dict):
            continue
        count += 1
        for key in ("cer", "CER", "char_error_rate"):
            if key in rec and isinstance(rec[key], (int, float)):
                cers.append(float(rec[key]))
                break
        for key in ("wer", "WER", "word_error_rate"):
            if key in rec and isinstance(rec[key], (int, float)):
                wers.append(float(rec[key]))
                break

    if count == 0:
        return None
    avg_cer = sum(cers) / len(cers) if cers else float("nan")
    avg_wer = sum(wers) / len(wers) if wers else float("nan")
    return count, avg_cer, avg_wer


def parse_text_summary(text_path: Path) -> tuple[int | None, float, float] | None:
    """Extrait (nb_images, cer, wer) depuis un résumé texte/log si présent."""
    content = text_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(
        r"(\d+)\s+image.*?CER\s*(?:moyen)?\s*[:=]\s*([0-9]+[.,][0-9]+).*?WER\s*(?:moyen)?\s*[:=]\s*([0-9]+[.,][0-9]+)",
        content,
        flags=re.IGNORECASE | re.DOTALL,
    )
    if not m:
        return None
    n = int(m.group(1))
    cer = float(m.group(2).replace(",", "."))
    wer = float(m.group(3).replace(",", "."))
    return n, cer, wer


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
    stem = path.stem.lower()
    for split in ("train", "val", "test"):
        if split in stem:
            return split
    return None


def resolve_target_dir(base_dir: Path, run_id: str | None) -> Path:
    if run_id:
        candidate = base_dir / f"run_{run_id}"
        return candidate if candidate.exists() else base_dir
    runs = sorted(
        [d for d in base_dir.iterdir() if d.is_dir() and d.name.startswith("run_")],
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )
    return runs[0] if runs else base_dir


def main() -> int:
    parser = argparse.ArgumentParser(description="Résume les métriques train/val/test d'oel-ocr.")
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
        help="ID du run GitHub Actions (ex: 45584284541) pour cibler run_<id>",
    )
    args = parser.parse_args()

    if not args.dir.exists():
        print(f"Dossier introuvable : {args.dir}", file=sys.stderr)
        return 1

    target = resolve_target_dir(args.dir, args.run_id)
    metrics: dict[str, dict[str, tuple[int | None, float, float]]] = {}

    for fpath in sorted(target.rglob("*")):
        if not fpath.is_file():
            continue
        split = detect_split(fpath)
        if not split:
            continue
        lang = detect_lang(fpath, target)

        parsed = None
        if fpath.suffix.lower() == ".jsonl":
            parsed = parse_jsonl_metrics(fpath)
        elif fpath.suffix.lower() in {".txt", ".md", ".log"}:
            parsed = parse_text_summary(fpath)

        if parsed is not None:
            metrics.setdefault(lang, {})[split] = parsed

    if not metrics:
        print(f"Aucune métrique train/val/test détectée dans : {target}")
        return 1

    print(f"Source : {target}\n")
    header = f"{'Langue':<8} | {'Train CER / WER (N)':<24} | {'Val CER / WER (N)':<24} | {'Test CER / WER (N)':<24}"
    print(header)
    print("-" * len(header))

    def fmt_cell(entry: tuple[int | None, float, float] | None) -> str:
        if entry is None:
            return "-"
        n, cer, wer = entry
        n_str = str(n) if n is not None else "?"
        return f"{cer:.4f} / {wer:.4f} ({n_str})"

    sorted_langs = sorted(
        metrics.keys(),
        key=lambda lg: metrics[lg].get("test", (0, float("inf"), float("inf")))[1],
    )

    for lang in sorted_langs:
        row = metrics[lang]
        print(
            f"{lang:<8} | "
            f"{fmt_cell(row.get('train')):<24} | "
            f"{fmt_cell(row.get('val')):<24} | "
            f"{fmt_cell(row.get('test')):<24}"
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
