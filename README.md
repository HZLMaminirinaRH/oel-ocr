# oel-ocr

Moteur OCR expérimental en Rust pur pour le texte imprimé français, conçu pour Termux (`aarch64`) sans dépendance C/C++ externe.

## État actuel du projet

- **Fonctionnel et testé (`cargo test` : 8 tests unitaires OK, `rustfmt` et `clippy -D warnings` OK)** :
  - Lecture de manifestes TSV (`chemin_image` + tabulation + `transcription`) et normalisation Unicode NFC.
  - Alphabet français dédié (`src/alphabet.rs`) avec identifiant `0` réservé au blanc CTC (`CTC_BLANK_ID`).
  - Pipeline parallèle à mémoire bornée (`crossbeam-channel`, 2 travailleurs par défaut en local) avec écriture JSONL ordonnée.
  - Prétraitement des lignes en niveaux de gris, hauteur normalisée à `32 px` avec conservation du ratio et pixels `f32` dans `[0.0, 1.0]`.
  - Perte CTC explicite en log-espace (`src/ctc_loss.rs`), décodage glouton, décodage par faisceau (`beam_decode_log_probs`) et métriques CER / WER (`src/ctc.rs`).
  - Réseau séquentiel BiGRU + tête CTC et optimiseur Adam avec clipping global en Rust pur (`src/model.rs`), avec mélange par époque, décroissance douce du taux d'apprentissage, reprise depuis un fichier `.weights` existant (`load_or_new`) et sauvegarde/chargement des poids.
  - Workflows GitHub Actions : `.github/workflows/rust.yml` (`fmt`, `clippy -D warnings`, `test`, `build --release`) et `.github/workflows/train-fr.yml` (entraînement français paramétrable déclenché manuellement via `workflow_dispatch`).
- **Mesures actuelles (`oel-ocr`, corpus 156 train / 20 val / 20 test, reprise 25 époques, `lr = 0.005`, `hidden_dim = 96`, faisceau largeur 4)** :
  - Reprise d'entraînement : **190,78 s** (perte CTC moyenne passant de `44,6073` à `36,4554` sur cette passe).
  - `train` (156 images) : **7968 ms** (`CER 0.2032`, `WER 0.6492`).
  - `val` (20 images) : **1017 ms** (`CER 0.2722`, `WER 0.7256`).
  - `test` (20 images) : **1010 ms** (`CER 0.2871`, `WER 0.7382`).
  - Référence Tesseract `5.5.4` (`-l fra --psm 7`) relevée précédemment sur le split initial de 8 images : `val` en **2821 ms** (`CER 0.0000`, `WER 0.0000`) et `test` en **2777 ms** (`CER 0.0000`, `WER 0.0000`).
- **En cours / à renforcer** :
  - Poursuite de l'affinage de la précision française sur `val` et `test` (corpus, entraînement / reprise) et comparaison actualisée face à Tesseract.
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

# Entraîner ou reprendre l'entraînement depuis data/model.weights si présent (epochs lr hidden_dim)
cargo run --release -- train 2 data/lines/train.tsv data/model.weights 25 0.005 96

# Évaluer et produire un rapport JSONL avec CER et WER moyens
cargo run --release -- eval 2 data/lines/val.tsv data/val-eval.jsonl data/model.weights
## Stratégie d'entraînement et feuille de route

* **Langues actives (`es`, `de`, `pl`, `cs`, `tr`, `vi`, `fr`) :** l'entraînement est piloté manuellement via `workflow_dispatch` à chaque évolution du corpus, de la boucle d'entraînement ou des hyperparamètres (`epochs`, `lr`, `hidden_dim`).
* **Planification automatique (`schedule`) :** différée tant que les hyperparamètres ne sont pas stabilisés (CER/WER encore élevés sur `val`/`test`), afin d'éviter des exécutions répétées coûteuses en minutes CI. Une fréquence espacée (hebdomadaire ou quotidienne légère) ne sera envisagée qu'après stabilisation.
* **Métriques et rapports :** les artefacts des runs sont téléchargés dans `~/storage/downloads/oel-ocr-metrics` et synthétisés en rapport `.txt` via `python3 scripts/summarize_metrics.py --run-id <id>`.
* **Étape 7 (PDF) :** volontairement reportée jusqu'à l'obtention de résultats probants sur l'ensemble des langues d'entraînement actuelles.

## Feuille de route & Benchmarks

### Avancées acquises
- **Arrêt anticipé & checkpointing (`--val`, `--patience`)** : implémentés dans `src/main.rs` et activés dans `.github/workflows/train-multi.yml`, avec sauvegarde automatique des poids sur le meilleur `Val CER` et arrêt anticipé dès que la validation cesse de progresser.
- **Pipeline d'entraînement et d'évaluation en Rust** : entraînement CTC / GRU bidirectionnelle en pur Rust (`cargo run --release -- train ...`) et agrégation des métriques via `scripts/summarize_metrics.py` vers `~/storage/downloads/oel-ocr-metrics`.
- **Benchmarks de référence (`lr=0.005`)** :
  - **`vi` (`hidden_dim=256`, run `45638710235`, `epochs=160`, arrêt anticipé à l'époque 105/160)** : meilleur `Val CER = 0.7038` atteint dès l'époque 5, `Train CER = 0.7065`, `Test CER = 0.7169`, `Test WER = 1.0619`, écart `Test - Train = +0.0104`.
  - **`vi` (`hidden_dim=192`, run `45733183856`, `epochs=60`)** : `Train CER = 0.5514`, `Val CER = 0.6831`, `Test CER = 0.7038`, `Test WER = 1.0786`, écart `Test - Train = +0.1524`.
  - **`es` (`hidden_dim=256`, run `45650542423`, `epochs=80`)** : `Train CER = 0.6761`, `Val CER = 0.6985`, `Test CER = 0.6941`, `Test WER = 1.9437`, écart `Test - Train = +0.0180`.
  - **`es` (`hidden_dim=160`, run `45709848350`, `epochs=60`)** : `Train CER = 0.5108`, `Val CER = 0.6895`, `Test CER = 0.6952`, `Test WER = 1.1133`, écart `Test - Train = +0.1844`.
  - **`es` (`hidden_dim=192`, run `45714264169`, `epochs=60`)** : `Train CER = 0.5446`, `Val CER = 0.7037`, `Test CER = 0.6889`, `Test WER = 1.0220`, écart `Test - Train = +0.1443`.
  - **`fr` (`hidden_dim=192`, run `45722733051`, `epochs=60`)** : `Train CER = 0.7044`, `Val CER = 0.6808`, `Test CER = 0.6891`, `Test WER = 1.5304`, écart `Test - Train = -0.0153`.
  - **`fr` (`hidden_dim=256`, run `45726517517`, `epochs=80`)** : `Train CER = 0.7527`, `Val CER = 0.7304`, `Test CER = 0.7520`, `Test WER = 1.4123`, écart `Test - Train = -0.0008` (sous-apprentissage marqué par rapport à `hidden_dim=192`).
- **Diagnostic qualitatif** : `hidden_dim=192` (`epochs=60`, `lr=0.005`) s'impose comme le compromis le plus régulier sur `es`, `fr` et `vi` (`Test CER` entre `0.6889` et `0.7038`), mais des répétitions de motifs courts persistent en fin de séquence (`"a a aaa..."`, `"Le e e e..."`, `"t ti ti ti g."`).

### Étapes logiques à suivre
1. **Enchaîner les langues restantes (`de`, `pl`, `cs`, `tr`) avec `hidden_dim=192`, `epochs=60`, `lr=0.005`** : collecter les métriques de référence sur chaque langue manquante pour établir un bilan complet des 7 langues.
2. **Traiter les répétitions de motifs & l'écart de généralisation** : ajuster la régularisation / diversité des données synthétiques et le décodage CTC une fois la base des 7 langues posée.
3. **Support direct des PDF (étape 7)** : strictement reporté tant que la convergence au niveau ligne n'est pas probante sur l'ensemble des langues d'entraînement actuelles.

