# oel-ocr

Moteur OCR expérimental en Rust pur pour le texte imprimé français, conçu pour Termux (`aarch64`) sans dépendance C/C++ externe.

## État actuel du projet

- **Fonctionnel et testé (`cargo test` : 8 tests unitaires OK, `rustfmt` et `clippy -D warnings` OK)** :
  - Lecture de manifestes TSV (`chemin_image` + tabulation + `transcription`) et normalisation Unicode NFC.
  - Alphabet français dédié (`src/alphabet.rs`) avec identifiant `0` réservé au blanc CTC (`CTC_BLANK_ID`).
  - Pipeline parallèle à mémoire bornée (`crossbeam-channel`, 2 travailleurs par défaut) avec écriture JSONL ordonnée.
  - Prétraitement des lignes en niveaux de gris, hauteur normalisée à `32 px` avec conservation du ratio et pixels `f32` dans `[0.0, 1.0]`.
  - Perte CTC explicite en log-espace (`src/ctc_loss.rs`), décodage glouton, décodage par faisceau (`beam_decode_log_probs`) et métriques CER / WER (`src/ctc.rs`).
  - Réseau séquentiel BiGRU + tête CTC et optimiseur Adam avec clipping global en Rust pur (`src/model.rs`), avec mélange par époque, décroissance douce du taux d'apprentissage et sauvegarde/chargement des poids (`.weights`).
  - Workflow CI Rust (`.github/workflows/rust.yml`) avec `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test` et `cargo build --release`.
- **Mesures actuelles (`oel-ocr`, corpus 144 train / 20 val / 20 test, 45 époques, `lr = 0.01`, `hidden_dim = 96`, faisceau largeur 4)** :
  - Entraînement : **315,59 s** (perte CTC moyenne de `134,6896` à `75,9858`).
  - `train` (144 images) : **10317 ms** (`CER 0.5661`, `WER 0.8962`).
  - `val` (20 images) : **1552 ms** (`CER 0.6797`, `WER 0.9563`).
  - `test` (20 images) : **1485 ms** (`CER 0.6878`, `WER 0.9492`).
  - Référence Tesseract `5.5.4` (`-l fra --psm 7`) relevée précédemment sur le split initial de 8 images : `val` en **2821 ms** (`CER 0.0000`, `WER 0.0000`) et `test` en **2777 ms** (`CER 0.0000`, `WER 0.0000`).
- **En cours / à renforcer** :
  - Poursuite de l'affinage de la précision française sur `val` et `test` (corpus, entraînement) et comparaison actualisée face à Tesseract.
- **Non encore implémenté** :
  - Prise en charge des documents PDF volumineux page par page (file bornée, reprise après interruption, écriture progressive).

## Feuille de route

1. [x] Pipeline parallèle TSV -> PNG -> JSONL ordonné et encodage CTC français.
2. [x] Prétraitement des lignes (niveaux de gris, hauteur `32 px`, ratio conservé, normalisation).
3. [x] Décodage glouton CTC, décodage par faisceau et calcul des métriques CER / WER.
4. [x] Génération d'un corpus synthétique français séparé (`train`, `val`, `test` sans chevauchement).
5. [x] Moteur CTC et modèle BiGRU + Adam en Rust pur (entraînement, mélange par époque, sauvegarde des poids, évaluation).
6. [ ] Affinement de l'entraînement français, réduction du CER/WER et comparaison actualisée face à Tesseract.
7. [ ] Prise en charge des PDF volumineux page par page.

## Utilisation (Termux / Linux)

```bash
# Vérifier le formatage, Clippy et les tests unitaires
cargo fmt --all -- --check
cargo clippy --all-targets -- -D warnings
cargo test

# Entraîner le modèle CTC sur le jeu d'entraînement (epochs lr hidden_dim)
cargo run --release -- train 2 data/lines/train.tsv data/model.weights 45 0.01 96

# Évaluer et produire un rapport JSONL avec CER et WER moyens
cargo run --release -- eval 2 data/lines/val.tsv data/val-eval.jsonl data/model.weights
```
