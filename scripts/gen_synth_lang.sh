#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <es|de|mg|all>"
  exit 1
fi

LANG_ARG="$1"
TMPDIR="${TMPDIR:-/tmp}"
export TMPDIR

resolve_font() {
  for candidate in \
    "${FONT:-}" \
    "${PREFIX:-/data/data/com.termux/files/usr}/share/fonts/TTF/DejaVuSans.ttf" \
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf" \
    "/usr/share/fonts/TTF/DejaVuSans.ttf"; do
    if [[ -n "$candidate" && -f "$candidate" ]]; then
      printf "%s\n" "$candidate"
      return 0
    fi
  done
  echo "Police DejaVuSans.ttf introuvable" >&2
  return 1
}
FONT="$(resolve_font)"

render_lines() {
  local lang="$1"
  local split="$2"
  local base_x="$3"
  local step_x="$4"
  local out_dir="data/lines_${lang}/${split}"
  local tsv_path="data/lines_${lang}/${split}.tsv"
  local idx=1

  rm -rf "$out_dir"
  mkdir -p "$out_dir"
  : > "$tsv_path"

  while IFS= read -r text; do
    [[ -z "$text" ]] && continue
    local fname
    fname=$(printf "%04d.png" "$idx")
    local fpath="$out_dir/$fname"
    local pt=$((24 + (idx % 7)))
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

check_no_overlap() {
  local lang="$1"
  local base="data/lines_${lang}"
  local t_tmp="$TMPDIR/oel_${lang}_train.txt"
  local v_tmp="$TMPDIR/oel_${lang}_val.txt"
  local te_tmp="$TMPDIR/oel_${lang}_test.txt"

  cut -f2- "$base/train.tsv" | sort -u > "$t_tmp"
  cut -f2- "$base/val.tsv"   | sort -u > "$v_tmp"
  cut -f2- "$base/test.tsv"  | sort -u > "$te_tmp"

  if [[ -n "$(comm -12 "$t_tmp" "$v_tmp")" || -n "$(comm -12 "$t_tmp" "$te_tmp")" || -n "$(comm -12 "$v_tmp" "$te_tmp")" ]]; then
    echo "ERREUR : chevauchement détecté entre train, val ou test pour la langue '$lang'."
    rm -f "$t_tmp" "$v_tmp" "$te_tmp"
    exit 1
  fi
  rm -f "$t_tmp" "$v_tmp" "$te_tmp"
}

gen_es() {
  render_lines "es" "train" 20 17 << 'LINES'
¿Dónde está el tren de la mañana, niño?
¡Qué día tan hermoso en Madrid y Córdoba!
Übeda y José revisan el billete número 8.
El autobús sale a las ocho en punto.
La estación abre a las seis y media.
Este documento cuesta 15 € en la taquilla.
Los alumnos repasan sus lecciones esta noche.
Un billete cuesta 4,50 % menos hoy.
La taquilla cierra a las diecisiete horas.
Cada mañana, Pablo lee el periódico local.
Los viajeros suben al coche número 4.
Un abono mensual es válido durante un mes.
El cartero pasa cerca del mediodía.
Nuestros amigos visitan el museo mañana.
Este camino lleva al pueblo vecino.
Las ventanas dan al patio interior.
El cocinero revisa los pedidos de cocina.
Un tren regional sale cada hora.
Los niños juegan con calma en el jardín.
La biblioteca presta hasta tres libros.
Este informe contiene datos precisos.
Debemos confirmar la reserva antes del jueves.
El cielo sigue despejado pese al viento frío.
Cada sala tiene un número en la puerta.
El tren de la mañana sale a las siete.
Elena anota los horarios en su libreta.
Los paquetes se entregan antes de las dieciséis.
Una carta certificada llega en dos días.
La oficina de recepción abre toda la tarde.
Los pasajeros guardan su billete a mano.
El viento sopla fuerte en las alturas.
Cada expediente lleva un número de referencia.
Seguimos la ruta indicada en el plano.
Las obras duran hasta fin de mes.
La luz del día ilumina la gran sala.
Un nuevo horario aparece junto a la entrada.
El equipaje queda cerca de los asientos.
El secretario ordena las hojas por orden.
Una pausa está prevista tras dos horas.
El mensaje indica el lugar de reunión.
Los árboles bordean el camino al río.
El revisor comprueba cada título de viaje.
La lluvia ligera cae desde el amanecer.
Los archivos se guardan en la planta baja.
Un cartel señala la salida al aparcamiento.
Los estudiantes escuchan con atención.
El expediente completo se envía hoy.
Las puertas abren diez minutos antes.
El repartidor deja el paquete en la mesa.
Cada semana trae nuevas preguntas.
El silencio reina en la sala de lectura.
Las montañas se ven a lo lejos al sol.
El cuaderno reúne los ejercicios resueltos.
Se espera una respuesta clara antes del viernes.
El mercado cobra vida a primera hora.
Los billetes electrónicos son válidos a bordo.
La carretera costera ofrece buena vista.
Los resultados se publican en el tablón.
El conductor reduce al llegar al cruce.
Una lámpara ilumina el despacho por la noche.
Los documentos originales quedan en secretaría.
La próxima parada es el hospital central.
Cada alumno prepara su material para mañana.
El registro indica la fecha de entrada.
Las nubes se alejan hacia el este hoy.
Un guía acompaña al grupo por el sendero.
La reunión empieza a las ocho y media.
Las notas se resumen al final del capítulo.
El puente cruza el canal estrecho.
Los visitantes firman el libro al llegar.
El correo se clasifica cada mañana temprano.
La página siguiente resume los puntos clave.
La ventanilla principal emite billetes de grupo.
Cada aula dispone de una pizarra limpia.
Los horarios del fin de semana cambian un poco.
Un agente informa a los viajeros en el andén.
La calle comercial sigue animada hasta tarde.
Las instrucciones técnicas van con el envío.
La salida de la tarde sigue sin retraso.
Cada participante recibe una ficha informativa.
El camino forestal enlaza con la carretera.
Los asientos se reservan para personas mayores.
El reglamento interno figura en la entrada.
Una revisión rápida basta antes de salir.
Los archivos se clasifican por año.
La mañana fresca anuncia un buen día.
Cada fila de la tabla muestra un dato.
Los autobuses circulan todo el día.
La sala de conferencias está lista al mediodía.
Se entrega un recibo detallado si se pide.
Las ventanas abren a un jardín tranquilo.
El informe final se entrega el próximo lunes.
Cada tramo del viaje está bien marcado.
Las obras recientes se muestran a la derecha.
El servicio de ayuda responde desde las ocho.
Un aviso indica el cierre temporal del andén.
Los alumnos preparan sus cuadernos para dictado.
El puente metálico cruza el valle estrecho.
Cada fórmula se explica con ejemplos claros.
Las reservas en línea siguen disponibles aquí.
La brisa de la tarde refresca la terraza.
Los documentos firmados se envían por correo.
El tren rápido para en esta estación.
Cada viajero conserva su billete de viaje.
La lectura atenta evita errores frecuentes.
Los horarios publicados son válidos al salir.
La oficina cierra en días festivos.
Una conclusión breve resume todo el texto.
¿Por qué llega tarde el tren hoy?
¿Qué taquilla vende billetes con descuento?
¿Dónde está la salida de emergencia?
¿Cuánto cuesta este viaje de ida y vuelta?
¡Atención: obras en la vía número 1!
Consejo práctico: revise la hora antes.
Nota importante: guarde este justificante.
Referencia expediente n° 42, sección B.
La tarifa reducida aplica desde 14 años.
Al mediodía, el comedor sirve comida caliente.
LINES

  render_lines "es" "val" 28 21 << 'LINES'
¿Dónde está la cafetería de la estación?
¡Qué buena noticia llega esta mañana!
El paquete pesa 2,5 kg aproximadamente.
La oficina postal cierra a las dieciocho.
Los estudiantes preparan juntos su exposición.
Una cesta de fruta fresca cuesta 12 €.
El conductor espera cerca de la parada.
Un manual explica cómo funciona el equipo.
Los exámenes se corrigen con cuidado.
La noche cae pronto en esta época.
LINES

  render_lines "es" "test" 24 27 << 'LINES'
N° 27: salida desde la vía 3.
La llegada se anuncia en el andén B.
¡Gracias por esperar unos instantes!
El control de billetes empieza a las 8:15.
Se entrega un recibo tras el pago.
El andén principal se sube por la escalera.
Cada informe se revisa con atención.
La próxima salida es a las veinte horas.
Las hojas se guardan en la carpeta.
El trayecto dura unos cuarenta minutos.
LINES

  check_no_overlap "es"
  echo "Corpus ES généré et vérifié sans chevauchement."
}

gen_de() {
  render_lines "de" "train" 20 17 << 'LINES'
Die Straße führt über schöne Brücken und Wälder.
Äpfel, Öl und Übung gehören zum täglichen Plan.
Größe und Maßstab bleiben auf Seite 12 klar.
Der Zug kommt um acht Uhr pünktlich an.
Der Bahnhof öffnet um sechs Uhr dreißig.
Dieses Dokument kostet 15 € am Schalter.
Die Schüler wiederholen heute Abend den Stoff.
Ein Fahrschein kostet heute 4,50 % weniger.
Der Schalter schließt um siebzehn Uhr.
Jeden Morgen liest Paul die Zeitung.
Die Reisenden steigen in Wagen 4 ein.
Eine Monatskarte gilt für einen Monat.
Der Briefträger kommt gegen Mittag vorbei.
Unsere Freunde besuchen morgen das Museum.
Dieser Weg führt zum Nachbardorf.
Die Fenster gehen auf den Innenhof hinaus.
Der Koch prüft die Bestellungen der Küche.
Ein Regionalzug fährt jede Stunde ab.
Die Kinder spielen ruhig im Garten.
Die Bibliothek verleiht bis zu drei Bücher.
Dieser Bericht enthält genaue Messdaten.
Wir müssen den Termin bis Donnerstag bestätigen.
Der Himmel bleibt trotz kühlem Wind klar.
Jeder Raum trägt an der Tür eine Nummer.
Der Morgenzug verlässt die Stadt um sieben.
Helene notiert die Zeiten in ihrem Heft.
Pakete werden vor sechzehn Uhr abgegeben.
Ein Einschreiben kommt in zwei Tagen an.
Der Empfang ist nachmittags durchgehend offen.
Fahrgäste halten ihr Ticket griffbereit.
Auf den Höhen weht heute ein starker Wind.
Jede Akte hat eine eigene Referenznummer.
Wir folgen der Route auf dem Stadtplan.
Die Bauarbeiten dauern bis zum Monatsende.
Tageslicht erhellt den großen Saal.
Ein neuer Fahrplan hängt am Eingang.
Das Gepäck bleibt bei den nummerierten Plätzen.
Die Sekretärin sortiert Blätter alphabetisch.
Nach zwei Stunden Fahrt ist eine Pause geplant.
Die Nachricht nennt den genauen Treffpunkt.
Bäume säumen den Pfad zum Fluss hin.
Der Kontrolleur prüft jeden Fahrschein.
Seit dem Morgen fällt ein leichter Regen.
Die Archive liegen im Erdgeschoss.
Ein Schild zeigt den Weg zum Parkplatz.
Die Schülerinnen und Schüler hören genau zu.
Die vollständige Akte geht heute raus.
Die Türen öffnen zehn Minuten vor Abfahrt.
Der Bote legt das Paket auf den Tisch.
Jede Woche bringt neue Fragen mit sich.
Im Lesesaal herrscht angespannte Ruhe.
In der Ferne zeigen sich Berge im Sonnenschein.
Das Heft enthält die gelösten Aufgaben.
Eine klare Antwort wird bis Freitag erwartet.
Der Markt belebt sich in den frühen Stunden.
Digitale Tickets werden an Bord anerkannt.
Die Küstenstraße bietet eine freie Sicht.
Die Ergebnisse stehen auf der Tafel.
Der Fahrer bremst vor der Kreuzung ab.
Eine Lampe beleuchtet das Büro am Abend.
Originale bleiben im Sekretariat liegen.
Der nächste Halt ist am Klinikum.
Jedes Kind packt heute seine Sachen ein.
Das Register nennt das Datum der Erfassung.
Die Wolken ziehen heute Nachmittag nach Osten.
Ein Führer begleitet die Gruppe auf dem Pfad.
Die Sitzung beginnt um halb neun Uhr.
Am Kapitelende stehen kurze Zusammenfassungen.
Die Brücke überspannt den schmalen Kanal.
Gäste tragen sich bei Ankunft ins Buch ein.
Die Post wird jeden Morgen früh sortiert.
Die nächste Seite fasst die Hauptpunkte zusammen.
Der Hauptschalter gibt Gruppentickets aus.
Jeder Raum hat eine saubere Tafel.
Die Wochenendzeiten sind leicht geändert.
Ein Mitarbeiter hilft Reisenden am Bahnsteig.
Die Einkaufsstraße bleibt bis spät belebt.
Technische Hinweise liegen der Sendung bei.
Die Abendfahrt findet planmäßig statt.
Jeder Teilnehmende erhält ein Merkblatt.
Der Waldweg trifft auf die Landstraße.
Sitzplätze sind für ältere Menschen frei.
Die Hausordnung hängt am Eingang aus.
Eine kurze Prüfung genügt vor der Abfahrt.
Archivierte Akten sind nach Jahren geordnet.
Der kühle Morgen kündigt einen schönen Tag an.
Jede Tabellenzeile entspricht einem Wert.
Die Busse fahren tagsüber regelmäßig.
Der Konferenzraum ist mittags bereit.
Auf Wunsch wird ein Beleg ausgestellt.
Die Fenster öffnen sich zum ruhigen Garten.
Der Abschlussbericht kommt nächsten Montag.
Jeder Abschnitt der Fahrt ist klar markiert.
Neuheiten liegen rechts im Regal aus.
Der Kundendienst antwortet ab acht Uhr.
Ein Hinweis meldet eine Sperrung am Gleis.
Die Kinder legen ihre Hefte für das Diktat bereit.
Die Stahlbrücke quert das enge Tal.
Jede Formel wird mit Beispielen erklärt.
Online-Buchungen sind hier weiterhin möglich.
Die Abendluft kühlt die Terrasse ab.
Unterschriebene Unterlagen gehen per Post raus.
Der Schnellzug hält an diesem Bahnhof.
Jeder Fahrgast behält seinen Fahrschein.
Aufmerksames Lesen vermeidet Flüchtigkeitsfehler.
Aushänge gelten verbindlich bei Abfahrt.
An Feiertagen bleibt das Büro geschlossen.
Ein kurzer Schluss fasst den Text zusammen.
Warum hat der Zug heute Morgen Verspätung?
Welcher Schalter verkauft ermäßigte Karten?
Wo befindet sich der Notausgang?
Was kostet diese Hin- und Rückfahrt?
Achtung: Bauarbeiten auf Gleis 1!
Praktischer Tipp: Zeit vorab prüfen.
Wichtiger Hinweis: Beleg gut aufbewahren.
Aktenzeichen Nr. 42, Abschnitt B.
Ermäßigung gilt ab einem Alter von 14 Jahren.
Mittags gibt es in der Mensa ein warmes Essen.
LINES

  render_lines "de" "val" 28 21 << 'LINES'
Das Café öffnet um neun Uhr morgens.
Schöne Grüße aus der Stadt am Fluss.
Das Paket wiegt ungefähr 2,5 kg.
Die Post schließt punkt um achtzehn Uhr.
Die Studierenden bereiten den Vortrag vor.
Ein Korb mit frischem Obst kostet 12 €.
Der Fahrer wartet in der Nähe der Haltestelle.
Eine Anleitung erklärt den Betrieb des Geräts.
Die Arbeiten werden sorgfältig korrigiert.
Abends wird es zu dieser Jahreszeit früh dunkel.
LINES

  render_lines "de" "test" 24 27 << 'LINES'
Nr. 27: Abfahrt von Gleis 3.
Die Ankunft wird auf Bahnsteig B angesagt.
Vielen Dank für einen kurzen Moment Geduld!
Die Fahrkartenkontrolle beginnt um 8:15 Uhr.
Nach der Zahlung erhalten Sie einen Beleg.
Der Hauptbahnsteig ist über die Treppe erreichbar.
Jeder Vorgang wird genau geprüft.
Die nächste Abfahrt ist um zwanzig Uhr.
Die Blätter liegen sortiert im Ordner.
Die Fahrt dauert etwa vierzig Minuten.
LINES

  check_no_overlap "de"
  echo "Corpus DE généré et vérifié sans chevauchement."
}

gen_mg() {
  render_lines "mg" "train" 20 17 << 'LINES'
Manomboka amin'ny valo ora maraina ny fianarana.
Tonga soa eto Antananarivo sy Toamasina, ry sakaiza!
Voarakitra ao amin'ny boky ny antsipirian'ny raharaha.
Miala amin'ny valo ora maraina ny fiaran-dalamby.
Misokatra amin'ny enina ora sy sasany ny gara.
Mahatanty 15 € ny sarany eto amin'ny birao.
Mamerina ny lesony anio hariva ny mpianatra.
Midina 4,50 % ny vidiny amin'ny androany.
Mikatona amin'ny dimy ora hariva ny birao.
Isan'andro maraina dia mamaky gazety i Paul.
Miakatra ao amin'ny fiara laharana faha-4 ny mpandeha.
Manan-kery mandritra ny iray volana ny karatra.
Mandalina amin'ny antoandro isan'andro ny mpitatitra.
Hitsidika ny tranombakoka rahampitso ny namantsika.
Mankany amin'ny tanàna manodidina ity lalana ity.
Mijery ny tokotany anatiny ny varavarankely.
Mamarina ny baiko ao an-dakozia ny lehiben'ny sakafo.
Miainga isaky ny adiny iray ny lamasinina.
Milalao amim-pilaminana ao an-jaridaina ny ankizy.
Mampindrana boky hatramin'ny telo ny tranomboky.
Mitahiry antontan'isa mazava ity tatitra ity.
Tokony hanamafy ny famandrihana alohan'ny alakamisy isika.
Mazava ny lanitra na dia mangatsiaka aza ny rivotra.
Misy laharana eo am-baravarana ny efitrano tsirairay.
Miala amin'ny fito ora maraina ny fiara maraina.
Mandray an-tsoratra ny ora ao amin'ny kahie i Hélène.
Apetraka alohan'ny amin'ny efatra ora ny entana.
Tonga ao anatin'ny roa andro ny taratasy manokana.
Misokatra mandritra ny tolakandro ny birao fandraisana.
Tazonin'ny mpandeha eo am-pelatanana ny tapakila.
Mitsoka mafy ny rivotra eny amin'ny havoana anio.
Manana laharana fanondroana ny antontan-taratasy tsirairay.
Manaraka ny lalana voasoritra ao amin'ny sarintany isika.
Maharitra hatramin'ny faran'ny volana ny asa.
Manazava ny efitrano malalaka ny hazavan'ny andro.
Apetaka eo akaikin'ny fidirana ny ora vaovao.
Mijanona eo akaikin'ny seza misy laharana ny entana.
Mandamina ny taratasy araka ny abidia ny mpitan-tsoratra.
Misy fiatoana aorian'ny adiny roa an-dalana.
Milaza mazava ny toerana hihaonana ny hafatra.
Mamorona sisin-dalana mankany amin'ny renirano ny hazo.
Mamarina ny tapakila rehetra ny mpanara-maso.
Milatsaka hatramin'ny maraina ny orana malefaka.
Tehirizina any amin'ny rihana voalohany ny tahiry.
Manondro ny fivoahana mankany amin'ny fiantsonana ny soratra.
Mihaino tsara ny toromarika ny mpianatra.
Alefa anio maraina ny antontan-taratasy feno.
Misokatra folo minitra mialoha ny iaingana ny varavarana.
Mametraka ny fonosana eo ambony latabatra ny mpandefa.
Mitondra fanontaniana vaovao isan-kerinandro ny fotoana.
Manjaka ny fahanginana ao amin'ny efitrano famakiana.
Hita eny lavitra eny ny tendrombohitra ambanin'ny masoandro.
Voarakitra ao amin'ny kahie ny fanazavana voavaha.
Andrasana alohan'ny zoma ny valiny mazava.
Velona ny tsena manomboka amin'ny maraina be.
Ekena ao anaty fiara ny tapakila elektronika.
Manome fomba fijery malalaka ny lalana amoron-tsiraka.
Avoaka eo amin'ny solaitrabe ny vokatra.
Mampihena hafainganam-pandeha ny mpamily eo am-pihaonan-dalana.
Manazava ny birao amin'ny alina ny jiro.
Tehirizina ao amin'ny sekreteratera ny taratasy fototra.
Mandalo eo amin'ny hopitaly lehibe ny fiatoana manaraka.
Manomana ny fitaovany ho an'ny rahampitso ny mpianatra.
Mirakitra ny daty nisoratana ny rejisitra.
Miala miantsinanana ny rahona anio tolakandro.
Manaraka ny vondrona eny amin'ny lalana ny mpitari-dalana.
Manomboka amin'ny valo ora sy sasany ny fivoriana.
Fintinina amin'ny faran'ny toko ny fanamarihana.
Mitaingina ny lakandrano tery ny tetezana.
Manao sonia ny rejisitra rehefa tonga ny mpitsidika.
Alamina isan'andro maraina aloha be ny taratasy.
Mamerina ny hevi-dehibe ny pejy manaraka.
Mamoaka tapakila ho an'ny vondrona ny birao lehibe.
Manana solaitrabe madio ny efitrano tsirairay.
Miova kely ny ora amin'ny faran'ny herinandro.
Manazava ny mpandeha eo amin'ny lampihazo ny mpiasa.
Mbola velona hatramin'ny alina ny lalana misy mpivarotra.
Ampiakarina miaraka amin'ny entana ny torolalana ara-teknika.
Tsy misy fahataran'ny fiaingana amin'ny hariva.
Mahazo taratasy fampahafantarana ny mpandray anjara tsirairay.
Mihaona amin'ny lalam-pirenena ny lalana an'ala.
Natokana ho an'ny zokiolona ny seza mipetraka.
Apetaka eo am-pidirana ny fitsipika anatiny.
Ampy ny fisafoana haingana alohan'ny hiaingana.
Alamina araka ny taona ny antontan-taratasy voatahiry.
Manambara andro tsara ny maraina mangatsiaka.
Mifanaraka amin'ny fanamarinana ny andalana tsirairay.
Mandeha tsy tapaka mandritra ny andro ny fiara fitaterana.
Vonona amin'ny antoandro ny efitrano fivoriana.
Omena tapakila feno rehefa angatahina.
Misokatra mankany amin'ny zaridaina mangina ny varavarankely.
Aterina amin'ny alatsinainy manaraka ny tatitra farany.
Voafaritra mazava ny dingana tsirairay amin'ny dia.
Aseho eo ankavanana ny boky vao nivoaka.
Mamaly manomboka amin'ny valo ora ny sampana fanampiana.
Mampandre ny fikatonana vonjimaika ny fampandrenesana.
Manomana ny kahieny ho an'ny tsipelina ny mpianatra.
Mampitohy ny lohasaha tery ny tetezana vy.
Hazavaina amin'ny ohatra ny raikipohy tsirairay.
Mbola azo atao eto ny famandrihana an-tserasera.
Mampangoraka ny tokotany ny rivotra amin'ny hariva.
Alefa amin'ny paositra ny taratasy voasonia.
Mijanona eto amin'ity gara ity ny lamasinina haingana.
Mitahiry ny tapakilany ny mpandeha tsirairay.
Misoroka ny fahadisoana matetika ny famakiana tsara.
Manan-kery amin'ny fiaingana ny ora voasoratra.
Mikatona amin'ny andro tsy fiasana ny birao.
Mamehy ny lahatsoratra manontolo ny famaranana fohy.
Nahoana no tara ny lamasinina anio maraina?
Aiza ny birao manome tapakila mora kokoa?
Aiza no misy ny fivoahana vonjy taitra?
Ohatrinona ny saran'ity dia mandroso sy miverina ity?
Fitandremana: misy asa eo amin'ny lalamby faha-1!
Soso-kevitra: hamarino ny ora alohan'ny hiaingana.
Fanamarihana lehibe: tehirizo ity porofo ity.
Laharam-panondroana antontan-taratasy laharana faha-42, sokajy B.
Mihatra manomboka amin'ny 14 taona ny sora-baventy.
Amin'ny antoandro, manolotra sakafo mafana ny lakantiny.
LINES

  render_lines "mg" "val" 28 21 << 'LINES'
Misokatra amin'ny sivy ora maraina ny kafe.
Mamerina ny lisitry ny fandalovana i Zoé.
Voalahatra amin'ny roa ora tolakandro ny fiaingana.
Eo amin'ny rihana voalohany ny efitrano fiandrasana.
Milanjalanja ho 2,5 kg eo ho eo ity entana ity.
Mikatona amin'ny valo ambin'ny folo ora ny paositra.
Miara-manomana ny famelabelarany ny mpianatra.
Mahatanty 12 € ny harona misy voankazo vaovao.
Miandry eo akaikin'ny fiantsonana ny mpamily.
Manazava ny fiasan'ny fitaovana ny boky torolalana.
LINES

  render_lines "mg" "test" 24 27 << 'LINES'
Laharan'ny fiaingana 27: lalamby faha-3.
Ambara eo amin'ny lampihazo B ny fahatongavana.
Misaotra anao miandry kely aloha!
Manomboka amin'ny 8:15 ny fanamarinana tapakila.
Omena tapakila aorian'ny fandoavana vola.
Azo idirana amin'ny tohatra ny lampihazo lehibe.
Hamarinina tsara ny antontan-taratasy tsirairay.
Amin'ny valo ora alina ny fiaingana manaraka.
Alamina ao anaty fitoeran-taratasy ny taratasy.
Maharitra efa-polo minitra eo ho eo ny dia.
LINES

  check_no_overlap "mg"
  echo "Corpus MG généré et vérifié sans chevauchement."
}

case "$LANG_ARG" in
  es) gen_es ;;
  de) gen_de ;;
  mg) gen_mg ;;
  all)
    gen_es
    gen_de
    gen_mg
    ;;
  *)
    echo "Langue non prise en charge : $LANG_ARG (utiliser es, de, mg ou all)"
    exit 1
    ;;
esac
