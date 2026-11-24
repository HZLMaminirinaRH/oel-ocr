#!/usr/bin/env bash
set -euo pipefail

FONT="${PREFIX:-/data/data/com.termux/files/usr}/share/fonts/TTF/DejaVuSans.ttf"

render_split() {
    local split="$1"
    local base_x="$2"
    local step_x="$3"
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
        local dx=$((base_x + ((idx * step_x) % 96)))
        local magick_text="${text//%/%%}"

        magick -size 1200x80 xc:white \
            -font "$FONT" -pointsize "$pt" -fill black \
            -gravity West -annotate "+${dx}+${dy}" "$magick_text" \
            -colorspace Gray -depth 8 \
            "$fpath"

        printf "%s\t%s\n" "$fpath" "$text" >> "$tsv_path"
        idx=$((idx + 1))
    done
}

render_split "train" 20 17 << 'LINES'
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
Le facteur passe vers midi chaque jour.
Nos amis visitent le musée demain matin.
Cette route mène au village voisin.
Les fenêtres donnent sur la cour intérieure.
Le chef vérifie les commandes de la cuisine.
Un train régional part toutes les heures.
Les enfants jouent calmement dans le jardin.
La bibliothèque prête jusqu'à trois livres.
Ce rapport contient des données précises.
Nous devons confirmer la réservation avant jeudi.
Le ciel reste clair malgré le vent frais.
Chaque pièce est numérotée sur la porte.
Le train du matin quitte la ville à sept heures.
Hélène note les horaires sur son carnet.
Les colis sont déposés avant seize heures.
Une lettre recommandée arrive sous deux jours.
Le bureau d'accueil est ouvert tout l'après-midi.
Les passagers gardent leur billet à portée de main.
Le vent souffle fort sur les hauteurs ce matin.
Chaque dossier porte un numéro de référence.
Nous suivons l'itinéraire indiqué sur le plan.
Les travaux durent jusqu'à la fin du mois.
La lumière du jour éclaire la grande salle.
Un nouvel horaire est affiché près de l'entrée.
Les bagages restent près des sièges numérotés.
Le secrétaire classe les feuilles par ordre alphabétique.
Une pause est prévue après deux heures de route.
Le message précise le lieu de rendez-vous.
Les arbres bordent le chemin vers la rivière.
Le contrôleur vérifie chaque titre de transport.
La pluie légère tombe depuis l'aube.
Les archives sont conservées au rez-de-chaussée.
Un panneau indique la sortie vers le parking.
Les élèves écoutent attentivement la consigne.
Le dossier complet est transmis ce matin.
Les portes s'ouvrent dix minutes avant le départ.
Le livreur dépose le paquet sur la table.
Chaque semaine apporte de nouvelles questions.
Le silence règne dans la salle de lecture.
Les montagnes apparaissent au loin sous le soleil.
Le cahier contient les exercices corrigés.
Une réponse claire est attendue avant vendredi.
Le marché s'anime dès les premières heures.
Les billets électroniques sont acceptés à bord.
La route côtière offre une vue dégagée.
Les résultats sont publiés sur le tableau.
Le chauffeur ralentit à l'approche du croisement.
Une lampe éclaire le bureau tard le soir.
Les documents originaux restent au secrétariat.
Le prochain arrêt dessert le centre hospitalier.
Chaque élève prépare son matériel pour demain.
Le registre mentionne la date d'enregistrement.
Les nuages s'éloignent vers l'est cet après-midi.
Un guide accompagne le groupe sur le sentier.
La réunion commence à huit heures trente.
Les notes sont résumées en fin de chapitre.
Le pont enjambe le canal étroit.
Les visiteurs signent le registre à l'arrivée.
Le courrier est trié chaque matin à l'aube.
La page suivante résume les points essentiels.
Le guichet principal délivre les billets de groupe.
Chaque salle dispose d'un tableau propre.
Les horaires du week-end sont légèrement modifiés.
Un agent renseigne les voyageurs sur le quai.
La rue commerçante reste animée jusqu'à tard.
Les notices techniques sont jointes au colis.
Le départ du soir est maintenu sans retard.
Chaque participant reçoit une fiche d'information.
Le chemin forestier rejoint la route départementale.
Les places assises sont réservées aux personnes âgées.
Le règlement intérieur est affiché à l'entrée.
Une vérification rapide suffit avant le départ.
Les dossiers archivés sont classés par année.
Le matin frais annonce une belle journée.
Chaque ligne du tableau correspond à un relevé.
Les bus circulent régulièrement toute la journée.
La salle de conférence est prête pour midi.
Un reçu détaillé est fourni sur demande.
Les fenêtres ouvrent sur un jardin tranquille.
Le rapport final sera remis lundi prochain.
Chaque étape du trajet est clairement indiquée.
Les ouvrages récents sont exposés à droite.
Le service d'assistance répond dès huit heures.
Une alerte signale la fermeture temporaire du quai.
Les élèves préparent leurs cahiers pour la dictée.
Le pont métallique traverse la vallée étroite.
Chaque formule est expliquée avec des exemples.
Les réservations en ligne restent disponibles ici.
La brise du soir rafraîchit la terrasse.
Les documents signés sont envoyés par courrier.
Le train express marque un arrêt à cette gare.
Chaque voyageur conserve son titre de transport.
La lecture attentive évite les erreurs fréquentes.
Les horaires affichés font foi au départ.
Le bureau reste fermé les jours fériés.
Une conclusion brève résume l'ensemble du texte.
Le train arrive à huit heures.
La porte s'ouvre à droite.
Ce billet coûte 18 € ici.
Le matin est frais et calme.
Chaque ligne est vérifiée.
Le dossier est prêt ce soir.
Les élèves lisent à voix haute.
Un reçu est remis au guichet.
Le quai numéro 2 est libre.
La gare reste ouverte la nuit.
Le bus part à neuf heures.
Une fiche est jointe au pli.
Les notes sont claires et brèves.
Le départ a lieu à midi.
Chaque page porte un titre.
Les clés sont sur le bureau.
Le courrier arrive le matin.
Un arrêt est prévu en route.
La salle est calme et claire.
Le rapport est remis lundi.
Chaque billet est contrôlé.
Les horaires sont mis à jour.
Le soir tombe sur la ville.
Une carte est fournie ici.
Le trajet dure trente minutes.
Les fenêtres sont bien fermées.
Le guichet est ouvert à huit heures.
Un message est laissé à l'accueil.
La route est sèche et dégagée.
Les documents sont classés par date.
Le train repart à dix heures.
Une copie est archivée ici.
Le matin se lève sans nuage.
Les places sont numérotées.
Le bureau ferme à dix-huit heures.
Un reçu est valable un mois.
Pourquoi le train a-t-il du retard ce matin ?
Quel guichet délivre les billets réduits ?
Où se situe la sortie de secours ?
Combien coûte ce trajet aller-retour ?
Attention : travaux sur la voie 1 !
Conseil pratique : vérifiez l'heure avant de partir.
Note importante : conservez ce justificatif.
Référence dossier n° 42, section B.
Le tarif réduit s'applique dès 14 ans.
À midi, la cantine sert un plat chaud.
Chloé relit attentivement la consigne.
Noël approche et la place s'illumine.
LINES

render_split "val" 28 21 << 'LINES'
Le café ouvre à neuf heures.
Zoé vérifie la liste des passages.
Le départ est prévu à quatorze heures.
La salle d'attente se trouve au premier étage.
Ce colis pèse 2,5 kg environ.
La poste ferme à dix-huit heures précises.
Les étudiants préparent leur exposé ensemble.
Un panier de fruits frais coûte 12 €.
Le chauffeur attend près de la station.
Une notice explique le fonctionnement de l'appareil.
Les copies sont corrigées avec soin.
Le soir tombe tôt en cette saison.
Chaque question appelle une réponse précise.
Le train de midi arrive sur la voie un.
Les documents sont vérifiés avant l'envoi.
Une nouvelle ligne ouvre au début du mois.
Le matin est calme et clair.
Un billet est remis au guichet.
La porte ferme à dix-neuf heures.
Le courrier est prêt ce matin.
LINES

render_split "test" 24 27 << 'LINES'
N° 27 : départ voie 3.
L'arrivée est annoncée sur le quai B.
Merci de patienter quelques instants.
Le contrôle des billets commence à 8 h 15.
Un reçu est remis après le paiement.
Le quai principal est accessible par l'escalier.
Chaque dossier est vérifié avec soin.
Le prochain départ est à vingt heures.
Les feuilles sont rangées dans le classeur.
Le trajet dure environ quarante minutes.
Une nouvelle édition paraît cet automne.
Le guichet numéro deux est fermé aujourd'hui.
La salle d'étude ouvre à sept heures trente.
Un courrier urgent est parti ce matin.
Les horaires du soir sont mis à jour.
Chaque page porte un numéro distinct.
Le train part à huit heures.
Une note est jointe au dossier.
La salle ouvre à neuf heures.
Le reçu est prêt sur la table.
LINES

echo "Génération terminée : 156 train, 20 val, 20 test."
