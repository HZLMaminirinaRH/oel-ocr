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
- **Variations synthétiques ciblées sur `train` (`scripts/gen_synth_lang.sh`)** : repli de police optionnel et légères perturbations visuelles (flou léger, bruit gaussien atténué) réservées au split `train` tout en conservant `val` et `test` intacts.
- **Décodage CTC & plancher LR (`src/ctc.rs`, `src/main.rs`)** : ajout de `beam_decode_log_probs_with_penalties` (`0.35` après blanc, `0.65` sur répétition espacée sur une fenêtre de 3 symboles précédents) et relèvement du plancher de `eff_lr` (`1.0 - 0.5 * progress`).
- **Base complète des 7 langues (`hidden_dim=192`, `epochs=60`, `lr=0.005`)** :
  - **`de` (run `45736952835`)** : `Train CER = 0.1762` (`WER = 0.6199`), `Val CER = 0.2572` (`WER = 0.7508`), `Test CER = 0.2758` (`WER = 0.8071`), écart `Test - Train = +0.0996`.
  - **`fr` (run `45722733051`)** : `Train CER = 0.7044` (`WER = 1.3671`), `Val CER = 0.6808` (`WER = 1.4298`), `Test CER = 0.6891` (`WER = 1.5304`), écart `Test - Train = -0.0153`.
  - **`es` (run `45714264169`)** : `Train CER = 0.5446` (`WER = 1.0401`), `Val CER = 0.7037` (`WER = 1.1452`), `Test CER = 0.6889` (`WER = 1.0220`), écart `Test - Train = +0.1443`.
  - **`vi` (run `45733183856`)** : `Train CER = 0.5514` (`WER = 1.0335`), `Val CER = 0.6831` (`WER = 1.1556`), `Test CER = 0.7038` (`WER = 1.0786`), écart `Test - Train = +0.1524`.
  - **`tr` (run `45749549902`)** : `Train CER = 0.6554` (`WER = 1.1405`), `Val CER = 0.6871` (`WER = 1.1550`), `Test CER = 0.7352` (`WER = 1.0250`), écart `Test - Train = +0.0797`.
  - **`cs` (run `45746455787`)** : `Train CER = 0.5274` (`WER = 0.9621`), `Val CER = 0.7434` (`WER = 1.0500`), `Test CER = 0.7832` (`WER = 1.0033`), écart `Test - Train = +0.2558`.
  - **`pl` (run `45744680088`)** : `Train CER = 0.8082` (`WER = 1.0078`), `Val CER = 0.7955` (`WER = 1.0000`), `Test CER = 0.8220` (`WER = 1.0000`), écart `Test - Train = +0.0138`.
- **Suivi post-ajustements (`hidden_dim=192`)** :
  - **`cs` (run `45756533850`, `lr=0.005`)** : `Train CER = 0.6664` (`WER = 0.9600`), `Val CER = 0.7730` (`WER = 1.0300`), `Test CER = 0.7861` (`WER = 1.0083`), écart `Test - Train = +0.1197`.
  - **`pl` (run `45759693319`, `epochs=80`, `lr=0.005`)** : `Train CER = 0.8478` (`WER = 1.0160`), `Val CER = 0.8578` (`WER = 1.0000`), `Test CER = 0.8449` (`WER = 1.0000`), écart `Test - Train = -0.0029`.
  - **`pl` (run `45798875921`, `epochs=80`, `lr=0.01`, pén. `0.25`)** : `Train CER = 0.7766` (`WER = 1.8098`), `Val CER = 0.7731` (`WER = 1.7200`), `Test CER = 0.7881` (`WER = 1.7340`), écart `Test - Train = +0.0115`.
  - **`pl` (run `45809291425`, `epochs=80`, `lr=0.01`, pén. `0.35` / `0.65`, index `-2`)** : `Train CER = 0.7687` (`WER = 2.5130`), `Val CER = 0.7627` (`WER = 2.5450`), `Test CER = 0.7758` (`WER = 2.6474`), écart `Test - Train = +0.0071`.
  - **`pl` (run `45816257886`, `epochs=80`, `lr=0.01`, pén. `0.35` / `0.65`, fenêtre `3`)** : `Train CER = 0.7231` (`WER = 0.9831`), `Val CER = 0.7635` (`WER = 1.1000`), `Test CER = 0.8122` (`WER = 1.0424`), écart `Test - Train = +0.0891` (`WER` ramené à `1.0424`, mais `Test CER` remonté de `0.7758` à `0.8122`).

### Étapes logiques à suivre
1. **Affiner l'équilibre `CER` / `WER` sur `pl` (et tester l'impact sur `fr` ou `cs`)** : assouplir légèrement la pénalité espacée (ex. `0.45` au lieu de `0.65` sur la fenêtre de 3 symboles) pour conserver un `WER` proche de `1.0` sans dégrader le `Test CER` (`0.7758` -> viser `<= 0.78`).
2. **Consolider la convergence sur les langues à diacritiques (`pl`, `cs`, `vi`, `tr`)** sans dégrader `de`.
3. **Support direct des PDF (étape 7)** : strictement reporté tant que la convergence au niveau ligne n'est pas probante sur l'ensemble des langues d'entraînement actuelles.

