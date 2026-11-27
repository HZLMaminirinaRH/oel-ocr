#!/usr/bin/env python3
import json
from pathlib import Path
import sys

BASE = Path.home() / "storage" / "downloads" / "oel-ocr-metrics"
P1 = BASE / "run_45816257886" / "oel-ocr-pl-eval-hidden-192" / "test-eval.jsonl"
P2 = BASE / "run_45821319305" / "oel-ocr-pl-eval-hidden-192" / "test-eval.jsonl"
OUT = BASE / "comparaison_test_45816257886_vs_45821319305.txt"


def lev(a: str, b: str) -> int:
    ca, cb = list(a), list(b)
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


def load_jsonl(path: Path) -> list[dict]:
    rows = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.strip():
            rows.append(json.loads(line))
    return rows


def main() -> int:
    for p in (P1, P2):
        if not p.exists():
            print(f"Fichier introuvable : {p}", file=sys.stderr)
            return 1

    r1 = load_jsonl(P1)
    r2 = load_jsonl(P2)
    n = min(len(r1), len(r2))

    out = [
        "COMPARAISON LIGNE PAR LIGNE SUR TEST : 45816257886 (0.65) vs 45821319305 (0.45)",
        f"Lignes comparées : {n} (run1={len(r1)}, run2={len(r2)})",
        "",
    ]

    cer1_list, cer2_list, ns1_list, ns2_list = [], [], [], []
    mismatched_refs = 0

    for i in range(n):
        a, b = r1[i], r2[i]
        ref1 = str(a.get("expected", ""))
        ref2 = str(b.get("expected", ""))
        if ref1 != ref2:
            mismatched_refs += 1

        pred1 = str(a.get("predicted", ""))
        pred2 = str(b.get("predicted", ""))

        cer1 = float(a.get("cer", lev(ref1, pred1) / max(1, len(ref1))))
        cer2 = float(b.get("cer", lev(ref2, pred2) / max(1, len(ref2))))
        wer1 = float(a.get("wer", 0.0))
        wer2 = float(b.get("wer", 0.0))

        ref1_ns = "".join(ref1.split())
        ns1 = lev(ref1_ns, "".join(pred1.split())) / max(1, len(ref1_ns))
        ref2_ns = "".join(ref2.split())
        ns2 = lev(ref2_ns, "".join(pred2.split())) / max(1, len(ref2_ns))

        cer1_list.append(cer1)
        cer2_list.append(cer2)
        ns1_list.append(ns1)
        ns2_list.append(ns2)

        sp_ref = ref1.count(" ")
        sp1, sp2 = pred1.count(" "), pred2.count(" ")
        w_ref = len(ref1.split())
        w1, w2 = len(pred1.split()), len(pred2.split())

        out.extend([
            f"--- Ligne {i + 1} (img={a.get('image', '')}) ---",
            f"  REF        : {ref1!r} [esp={sp_ref}, mots={w_ref}]",
            f"  45816257886: {pred1!r}",
            f"               cer={cer1:.4f} | wer={wer1:.4f} | cer_sans_esp={ns1:.4f} | esp={sp1} (d={sp1-sp_ref:+d}) | mots={w1} (d={w1-w_ref:+d})",
            f"  45821319305: {pred2!r}",
            f"               cer={cer2:.4f} | wer={wer2:.4f} | cer_sans_esp={ns2:.4f} | esp={sp2} (d={sp2-sp_ref:+d}) | mots={w2} (d={w2-w_ref:+d})",
            f"  DELTA (2-1): cer={cer2-cer1:+.4f} | wer={wer2-wer1:+.4f} | cer_sans_esp={ns2-ns1:+.4f}",
            "",
        ])

    out.append("=== SYNTHÈSE TEST ===")
    out.append(f"Références différentes entre runs : {mismatched_refs}")
    out.append(f"CER moyen   : 45816257886={sum(cer1_list)/max(1,n):.4f} -> 45821319305={sum(cer2_list)/max(1,n):.4f} (delta={sum(cer2_list)/max(1,n)-sum(cer1_list)/max(1,n):+.4f})")
    out.append(f"CER_no_sp   : 45816257886={sum(ns1_list)/max(1,n):.4f} -> 45821319305={sum(ns2_list)/max(1,n):.4f} (delta={sum(ns2_list)/max(1,n)-sum(ns1_list)/max(1,n):+.4f})")

    OUT.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"Écrit dans : {OUT}\n")
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
