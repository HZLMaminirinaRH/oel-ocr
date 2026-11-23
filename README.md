# oel-ocr

Moteur OCR expérimental en Rust pur pour le texte imprimé français, conçu pour Termux (`aarch64`) sans dépendance C/C++ externe.

## État actuel du projet

- **Fonctionnel et testé (`cargo test` : 7 tests unitaires OK)** :
  - Lecture de manifestes TSV (`chemin_image` + tabulation + `transcription`) et normalisation Unicode NFC.
  - Alphabet français dédié (`src/alphabet.rs`) avec identifiant `0` réservé au blanc CTC (`CTC_BLANK_ID`).
  - Pipeline parallèle à mémoire bornée (`crossbeam-channel`, 2 travailleurs par défaut) avec écriture JSONL ordonnée.
  - Prétraitement des lignes en niveaux de gris, hauteur normalisée à `32 px` avec conservation du ratio et pixels `f32` dans `[0.0, 1.0]`.
  - Perte CTC explicite en log-espace (`src/ctc_loss.rs`), décodage glouton et métriques CER / WER (`src/ctc.rs`).
  - Réseau séquentiel BiGRU + tête CTC et optimiseur Adam avec clipping global en Rust pur (`src/model.rs`), avec sauvegarde/chargement des poids (`.weights`).
- **En cours / à renforcer** :
  - Convergence et généralisation du modèle sur `val` et `test` (actuellement entraîné sur un petit corpus synthétique de 12 lignes ; la précision reste à améliorer avec plus de données/variété).
- **Non encore implémenté** :
  - Évaluation comparative chiffrée (CER, WER, temps, mémoire) face à `tesseract` sur les mêmes jeux d'images.
  - Prise en charge des documents PDF volumineux page par page (file bornée, reprise après interruption, écriture progressive).

## Feuille de route

1. [x] Pipeline parallèle TSV -> PNG -> JSONL ordonné et encodage CTC français.
2. [x] Prétraitement des lignes (niveaux de gris, hauteur `32 px`, ratio conservé, normalisation).
3. [x] Décodage glouton CTC et calcul des métriques CER / WER.
4. [x] Génération d'un premier corpus synthétique français séparé (`train`, `val`, `test` sans chevauchement).
5. [x] Moteur CTC et modèle BiGRU + Adam en Rust pur (entraînement, sauvegarde des poids, évaluation).
6. [ ] Amélioration de la convergence / généralisation et comparaison objective avec Tesseract sur `val` et `test`.
7. [ ] Prise en charge des PDF volumineux page par page.

## Utilisation (Termux / Linux)

```bash
# Lancer les tests unitaires
cargo test

# Entraîner le modèle CTC sur le jeu d'entraînement
cargo run --release -- train 2 data/lines/train.tsv data/model.weights 60 0.008

# Évaluer et produire un rapport JSONL avec CER et WER moyens
cargo run --release -- eval 2 data/lines/val.tsv data/val-eval.jsonl data/model.weights
```
