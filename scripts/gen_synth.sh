#!/usr/bin/env bash
set -euo pipefail

FONT="${PREFIX:-/data/data/com.termux/files/usr}/share/fonts/TTF/DejaVuSans.ttf"

render_split() {
    local split="$1"
    local out_dir="data/lines/$split"
    local tsv_path="data/lines/$split.tsv"
    local idx=1

    rm -rf "$out_dir"
    mkdir -p "$out_dir"
    : > "$tsv_path"

    while IFS= read -r text; do
        [[ -z "$text" ]] && continue
        local fname
        fname=$(printf "%04d.png" "$idx")
        local fpath="$out_dir/$fname"
        local pt=$((25 + (idx % 6)))
        local dy=$(((idx % 5) - 2))
        local magick_text="${text//%/%%}"

        magick -size 1200x80 xc:white \
            -font "$FONT" -pointsize "$pt" -fill black \
            -gravity West -annotate "+24+${dy}" "$magick_text" \
            -colorspace Gray -depth 8 \
            "$fpath"

        printf "%s\t%s\n" "$fpath" "$text" >> "$tsv_path"
        idx=$((idx + 1))
    done
}

render_split "train" << 'LINES'
Bonjour, le train arrive à huit heures.
Élodie prépare déjà le déjeuner.
La gare ouvre à six heures trente.
Nous attendons le prochain bus à droite.
À Paris, l'hiver est parfois très froid.
Ce document coûte 15 € au guichet.
Les élèves révisent leurs leçons ce soir.
Un billet coûte 4,50 % de moins aujourd'hui.
Le guichet ferme à dix-sept heures.
Chaque matin, Paul lit le journal local.
Les voyageurs montent dans la voiture 4.
Une carte d'abonnement est valable un mois.
LINES

render_split "val" << 'LINES'
Le café ouvre à neuf heures.
Zoé vérifie la liste des passages.
Le départ est prévu à quatorze heures.
La salle d'attente se trouve au premier étage.
Ce colis pèse 2,5 kg environ.
LINES

render_split "test" << 'LINES'
N° 27 : départ voie 3.
L'arrivée est annoncée sur le quai B.
Merci de patienter quelques instants.
Le contrôle des billets commence à 8 h 15.
Un reçu est remis après le paiement.
LINES

echo "Génération terminée : 12 train, 5 val, 5 test."
