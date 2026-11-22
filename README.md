# oel-ocr

**oel-ocr** est un projet expérimental visant à concevoir un moteur OCR en Rust, d’abord pour reconnaître du texte imprimé français à partir d’images de lignes, puis pour traiter des documents PDF page par page.

Le projet est au début de son développement. Il ne reconnaît pas encore le texte et ne traite pas encore les PDF. Son objectif à long terme est d’évaluer un moteur conçu pour ce projet et de comparer ses résultats à ceux d’autres moteurs OCR, notamment Tesseract. Une meilleure précision n’est pas encore démontrée.

## État actuel

Le prototype sait :

- lire des manifestes TSV associant les chemins d’images à leurs transcriptions;
- normaliser et vérifier les caractères du vocabulaire français défini;
- charger des images PNG en niveaux de gris;
- encoder les transcriptions en identifiants de caractères, avec l’indice `0` réservé au blanc CTC;
- répartir le chargement des images entre un nombre configurable de travailleurs;
- écrire les résultats progressivement en JSONL, dans l’ordre du manifeste.

**L’OCR et l’entraînement du modèle ne sont pas encore implémentés.** Les identifiants produits dans le JSONL encodent les transcriptions attendues; ce ne sont pas des prédictions.

## Compiler et lancer

Installez Rust et Cargo, puis compilez :

```bash
cargo build --release

# Lancer le prototype avec deux travailleurs et le manifeste d’entraînement :
cargo run --release -- 2 data/lines/train.tsv data/train-check.jsonl
# La commande prend trois arguments :
oel-ocr <nombre\_de\_travailleurs> <annotations.tsv> <sortie.jsonl>
# Le fichier de sortie est au format JSONL, avec un objet JSON par ligne d’image.

# Format des annotations
# Chaque fichier TSV contient un chemin d’image, une tabulation, puis la transcription exacte :
data/lines/train/0001.png	Bonjour, le train arrive à huit heures.
data/lines/train/0002.png	Élodie prépare déjà le déjeuner.

# Les images de test actuelles sont de petites images synthétiques créées pour valider le chargement et le format des données. Elles ne constituent pas un jeu de données suffisant pour entraîner un modèle utile.

# Organisation des données

data/
└── lines/
    ├── train/
    ├── val/
    ├── test/
    ├── train.tsv
    ├── val.tsv
    └── test.tsv

# Les phrases de validation et de test doivent rester distinctes des phrases utilisées pour l’entraînement, afin d’évaluer le modèle sur des exemples non vus.
# Prochaines étapes
# Prétraitement des images de lignes
# Normaliser les niveaux de gris, redimensionner les images en conservant leurs proportions et préparer les entrées du modèle.
# Enrichissement des données
# Créer un corpus plus vaste et varié de texte imprimé français, avec des transcriptions vérifiées et des ensembles d’entraînement, de validation et de test séparés.
# Modèle de reconnaissance
# Concevoir et entraîner un modèle de reconnaissance de séquences avec une sortie CTC, puis implémenter le décodage des caractères prédits.
# Évaluation
# Mesurer les erreurs de caractères et de mots sur un jeu de test réservé, puis comparer les résultats à d’autres moteurs sur les mêmes images.
# Traitement des documents PDF
# Ajouter la lecture et le rendu page par page, une file de tâches bornée, la reprise après interruption et l’écriture progressive des résultats.
# Limites actuelles
# Aucun texte n’est encore reconnu par le programme.
# Aucun modèle OCR n’est encore entraîné ou intégré.
# Les PDF ne sont pas encore pris en charge.
# Les images et annotations actuelles servent uniquement à valider le pipeline de données.
# Licence
# La licence du projet reste à définir.
