#!/usr/bin/env python3
import sys
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import summarize_metrics as sm  # noqa: E402

RUN_IDS = ["45816257886", "45821319305"]
BASE_DIR = Path.home() / "storage" / "downloads" / "oel-ocr-metrics"
OUT_FILE = BASE_DIR / f"compilation_{'_'.join(RUN_IDS)}.txt"


def main() -> int:
    if not BASE_DIR.exists():
        print(f"Dossier introuvable : {BASE_DIR}", file=sys.stderr)
        return 1

    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    out: list[str] = [
        f"COMPILATION OEL-OCR — {', '.join(RUN_IDS)}",
        f"Généré le : {now_utc}",
        f"Source    : {BASE_DIR}",
        "",
    ]

    for rid in RUN_IDS:
        rdir, resolved_id = sm.resolve_target_dir(BASE_DIR, rid)
        out.append("=" * 96)
        out.append(f"RUN ID : {resolved_id} ({rdir})")
        out.append("=" * 96)
        if not rdir.exists():
            out.append("  Dossier introuvable.")
            out.append("")
            continue

        jsonl_files = sorted(rdir.rglob("*.jsonl"))
        if not jsonl_files:
            out.append("  Aucun fichier .jsonl trouvé.")
            out.append("")
            continue

        for jf in jsonl_files:
            records = sm.parse_jsonl_records(jf)
            summary = sm.summarize_records(records)
            diag = sm.spacing_word_diagnostics(records)
            lang = sm.detect_lang(jf, rdir)
            split = sm.detect_split(jf) or jf.stem
            n = summary["n"] if summary else 0
            cer_m = summary["cer_mean"] if summary else float("nan")
            wer_m = summary["wer_mean"] if summary else float("nan")
            out.append(
                f"  [{lang}/{split}] {jf.name} (N={n}) : "
                f"cer={cer_m:.4f} | wer={wer_m:.4f} | "
                f"d_esp={diag['space_delta_mean']:+.2f} | "
                f"d_mots={diag['word_delta_mean']:+.2f} | "
                f"cer_sans_esp={diag['nospace_cer_mean']:.4f}"
            )
        out.append("")

    OUT_FILE.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"Compilation écrite dans : {OUT_FILE}")
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
