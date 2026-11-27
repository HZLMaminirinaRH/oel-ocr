#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <es|de|mg|pl|cs|tr|vi|fr|all>"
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

    local font_cur="$FONT"
    if [[ "$split" == "train" ]]; then
      local alt_fonts=()
      for f in \
        "${PREFIX:-/data/data/com.termux/files/usr}/share/fonts/TTF/LiberationSans-Regular.ttf" \
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf" \
        "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"; do
        [[ -n "$f" && -f "$f" ]] && alt_fonts+=("$f")
      done
      if [[ ${#alt_fonts[@]} -gt 0 && $((idx % 3)) -eq 0 ]]; then
        font_cur="${alt_fonts[$((idx % ${#alt_fonts[@]}))]}"
      fi
    fi

    if [[ "$split" == "train" ]]; then
      local blur_arg=()
      local noise_arg=()
      if [[ $((idx % 4)) -eq 1 ]]; then
        blur_arg=(-blur "0x0.4")
      fi
      if [[ $((idx % 5)) -eq 2 ]]; then
        noise_arg=(-attenuate 0.15 +noise Gaussian)
      fi
      magick -size 1200x80 xc:white \
        -font "$font_cur" -pointsize "$pt" -fill black \
        -gravity West -annotate "+${dx}+${dy}" "$magick_text" \
        "${blur_arg[@]}" \
        "${noise_arg[@]}" \
        -colorspace Gray -depth 8 \
        "$fpath"
    else
      magick -size 1200x80 xc:white \
        -font "$FONT" -pointsize "$pt" -fill black \
        -gravity West -annotate "+${dx}+${dy}" "$magick_text" \
        -colorspace Gray -depth 8 \
        "$fpath"
    fi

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

gen_pl() {
  render_lines "pl" "train" 20 17 << 'LINES'
Pociąg odjeżdża o ósmej rano ze stacji głównej.
Łódź, Gdańsk i Kraków łączą ważne szlaki.
Śnieg i żuraw na niebie zwiastują chłodny poranek.
Źdźbło trawy lśni w słońcu po porannym deszczu.
Żółć i zieleń oznaczają strefy na planie miasta.
Ćwiczenia z języka polskiego są dziś wieczorem.
Nasz kolega Józef sprawdza bilet numer 8.
Autobus rusza punktualnie o godzinie ósmej.
Dworzec otwierają o wpół do siódmej rano.
Ten dokument kosztuje 15 € w kasie biletowej.
Uczniowie powtarzają notatki przed jutrem.
Bilet kosztuje dziś 4,50 % mniej niż zwykle.
Kasa zamyka się o godzinie siedemnastej.
Każdego ranka Paweł czyta lokalną gazetę.
Podróżni wsiadają do wagonu numer 4.
Bilet miesięczny jest ważny przez cały miesiąc.
Listonosz przychodzi około południa.
Nasi znajomi odwiedzają muzeum jutro.
Ta ścieżka prowadzi do sąsiedniej wsi.
Okna wychodzą na spokojny dziedziniec.
Kucharz sprawdza zamówienia w kuchni.
Pociąg regionalny odjeżdża co godzinę.
Dzieci bawią się spokojnie w ogrodzie.
Biblioteka wypożycza do trzech książek.
Ten raport zawiera dokładne pomiary.
Musimy potwierdzić rezerwację przed czwartkiem.
Niebo pozostaje czyste mimo chłodnego wiatru.
Każda sala ma numer na drzwiach.
Poranny pociąg odjeżdża o godzinie siódmej.
Helena zapisuje godziny w swoim notesie.
Paczki są przyjmowane przed szesnastą.
List polecony dociera w ciągu dwóch dni.
Recepcja jest czynna przez całe popołudnie.
Pasażerowie trzymają bilet pod ręką.
Na wzgórzach wieje dziś silny wiatr.
Każda teczka ma własny numer referencyjny.
Idziemy trasą zaznaczoną na planie.
Prace remontowe trwają do końca miesiąca.
Światło dzienne oświetla dużą salę.
Nowy rozkład jazdy wisi przy wejściu.
Bagaż zostaje przy ponumerowanych miejscach.
Sekretarka porządkuje arkusze alfabetycznie.
Po dwóch godzinach jazdy przewidziana jest przerwa.
Wiadomość podaje dokładne miejsce spotkania.
Drzewa rosną wzdłuż ścieżki nad rzekę.
Kontroler sprawdza każdy bilet na trasie.
Od rana pada lekki, spokojny deszcz.
Archiwa znajdują się na parterze budynku.
Tabliczka wskazuje drogę na parking.
Słuchacze uważnie śledzą wykład.
Pełna dokumentacja wychodzi jeszcze dziś.
Drzwi otwierają się dziesięć minut przed odjazdem.
Kurier kładzie paczkę na stole.
Każdy tydzień przynosi nowe pytania.
W czytelni panuje skupiona cisza.
W oddali widać góry w pełnym słońcu.
Zeszyt zawiera rozwiązane zadania.
Jasna odpowiedź jest oczekiwana do piątku.
Targ ożywia się we wczesnych godzinach.
Bilety elektroniczne są honorowane na pokładzie.
Droga nadmorska zapewnia dobry widok.
Wyniki są wywieszone na tablicy.
Kierowca zwalnia przed skrzyżowaniem.
Lampa oświetla gabinet po zmroku.
Oryginały pozostają w sekretariacie.
Następny przystanek to szpital centralny.
Każdy uczeń pakuje przybory na jutro.
Rejestr podaje datę wpisu do ewidencji.
Chmury przesuwają się na wschód po południu.
Przewodnik towarzyszy grupie na szlaku.
Spotkanie zaczyna się o wpół do dziewiątej.
Na końcu rozdziału zamieszczono podsumowanie.
Most przecina wąski kanał wodny.
Goście wpisują się do księgi po przyjeździe.
Korespondencja jest sortowana wczesnym rankiem.
Kolejna strona streszcza główne punkty.
Główna kasa wydaje bilety grupowe.
Każda sala ma czystą tablicę.
Rozkład weekendowy ulega niewielkiej zmianie.
Pracownik pomaga podróżnym na peronie.
Ulica handlowa tętni życiem do późna.
Instrukcje techniczne dołączono do przesyłki.
Wieczorny kurs odbywa się planowo.
Każdy uczestnik otrzymuje kartę informacyjną.
Leśna droga łączy się z szosą.
Miejsca siedzące są wolne dla seniorów.
Regulamin wisi w holu wejściowym.
Krótka kontrola wystarcza przed wyjazdem.
Zarchiwizowane teczki ułożono według lat.
Chłodny poranek zapowiada pogodny dzień.
Każdy wiersz tabeli odpowiada jednej wartości.
Autobusy kursują regularnie przez cały dzień.
Sala konferencyjna jest gotowa w południe.
Na życzenie wystawiane jest potwierdzenie.
Okna otwierają się na cichy ogród.
Raport końcowy trafi do nas w poniedziałek.
Każdy odcinek trasy jest wyraźnie oznaczony.
Nowości leżą po prawej stronie półki.
Dział pomocy odpowiada od godziny ósmej.
Komunikat informuje o zamknięciu toru.
Dzieci przygotowują zeszyty do dyktanda.
Stalowy most przecina wąską dolinę.
Każdy wzór wyjaśniono na prostych przykładach.
Rezerwacje online są nadal dostępne tutaj.
Wieczorny powiew chłodzi taras.
Podpisane dokumenty wysyłamy pocztą.
Pociąg pospieszny zatrzymuje się na tej stacji.
Każdy podróżny zachowuje swój bilet.
Uważne czytanie pozwala uniknąć pomyłek.
Ogłoszenia obowiązują od chwili odjazdu.
W dni świąteczne biuro jest nieczynne.
Krótkie zakończenie podsumowuje cały tekst.
Dlaczego poranny pociąg ma dziś opóźnienie?
Które okienko sprzedaje bilety ulgowe?
Gdzie znajduje się wyjście awaryjne?
Ile kosztuje ten przejazd w obie strony?
Uwaga: roboty drogowe na torze numer 1!
Praktyczna rada: sprawdź godzinę wcześniej.
Ważna uwaga: zachowaj to potwierdzenie.
Sygnatura akt nr 42, sekcja B.
Ulga obowiązuje od 14 roku życia.
W południe stołówka wydaje ciepły posiłek.
Ćma przysiadła na żelaznej poręczy przy schodach.
Łąka za wsią pachnie ziołami po deszczu.
Żołnierz i żeglarz wrócili przed zmrokiem.
Świadectwo ukończenia kursu leży na biurku.
Źródła historyczne potwierdzają ten zapis.
Złóż wniosek w kancelarii do godziny czternastej.
Książka leży na półce obok słownika.
Przystanek autobusowy znajduje się za zakrętem.
Szybka odpowiedź ułatwia dalszą pracę.
Otwarcie nowej sali zaplanowano na wtorek.
Każdy egzemplarz posiada numer seryjny.
Ścieżka rowerowa biegnie wzdłuż brzegu.
Wizyta lekarska odbywa się w gabinecie numer 5.
Notatka zawiera krótkie streszczenie spotkania.
Zespół techniczny sprawdza połączenie sieciowe.
Młody pracownik uczy się obsługi systemu.
Punkt informacyjny pomaga przyjezdnych rano.
Świeże pieczywo trafia do sklepu o świcie.
Ostatni pociąg odjeżdża tuż przed północą.
Zapisz uwagi na odwrocie formularza.
Przejście podziemne prowadzi na peron trzeci.
Krótka notatka przypomina o ważnym terminie.
Ciepły płaszcz przyda się na wieczornym spacerze.
Żywy ruch trwa na ulicy od samego rana.
Mały mostek łączy oba brzegi strumienia.
Łagodny wiatr przesuwa lekkie obłoki.
Odbiór zamówień odbywa się w okienku numer 2.
Każda zmiana harmonogramu jest ogłaszana wcześniej.
Wniosek należy wypełnić czytelnym pismem.
Bilet powrotny zachowuje ważność przez miesiąc.
LINES

  render_lines "pl" "val" 28 21 << 'LINES'
Kawiarnia otwiera się o dziewiątej rano.
Serdeczne pozdrowienia z miasta nad rzeką.
Paczka waży około 2,5 kg.
Poczta zamyka się punktualnie o osiemnastej.
Studenci wspólnie przygotowują prezentację.
Kosz świeżych owoców kosztuje 12 €.
Kierowca czeka w pobliżu przystanku.
Instrukcja wyjaśnia obsługę urządzenia.
Prace są sprawdzane z dużą starannością.
Wieczorem o tej porze roku szybko robi się ciemno.
Łącznik między budynkami jest zamknięty dziś.
Świst wiatru słychać w wysokich koronach drzew.
Źrebak biegnie swobodnie po zielonej łące.
Żegluga po rzece rusza z początkiem wiosny.
Ćwiczenie praktyczne trwa półtorej godziny.
Nasz sąsiad przyniósł świeże jabłka z sadu.
Wiadomości lokalne ukazują się co piątek.
Każdy formularz wymaga podpisu wnioskodawcy.
Trasa objazdu prowadzi przez nową obwodnicę.
Bilet grupowy obejmuje co najmniej dziesięć osób.
Mała kawiarenka przyciąga zapach świeżej kawy.
Stara brama prowadzi na wewnętrzny dziedziniec.
Zestawienie kosztów znajduje się na ostatniej stronie.
Poranna mgła unosi się nad doliną.
Każda prośba jest rozpatrywana po kolei.
LINES

  render_lines "pl" "test" 24 27 << 'LINES'
Nr 27: odjazd z toru numer 3.
Przyjazd jest zapowiadany na peronie B.
Dziękujemy za krótką chwilę cierpliwości!
Kontrola biletów zaczyna się o godzinie 8:15.
Po opłaceniu otrzymasz pokwitowanie.
Na peron główny wejdziesz po schodach.
Każde zgłoszenie jest dokładnie weryfikowane.
Następny odjazd wypada o dwudziestej.
Arkusze leżą posegregowane w teczce.
Przejazd trwa około czterdziestu minut.
Łódź portowa cumuje przy nabrzeżu rano.
Świergot ptaków budzi mieszkańców o świcie.
Źródłowa woda jest chłodna i przejrzysta.
Życie w małym miasteczku płynie spokojnie.
Ćwiczymy czytanie ze zrozumieniem każdego dnia.
Nowy regulamin wchodzi w życie od poniedziałku.
Kasa czynna jest od siódmej do osiemnastej.
Każdy pokój ma osobne wejście z korytarza.
W pociągu obowiązuje całkowity zakaz palenia.
Spis treści znajduje się na początku tomu.
Droga przez las jest teraz przejezdna.
Kierownik zmiany zatwierdza grafik na tydzień.
Małe okienko w dachu wpuszcza dużo światła.
Każdy egzemplarz przechodzi kontrolę jakości.
Wieczorna rozmowa trwała dłużej niż zwykle.
LINES

  check_no_overlap "pl"
  echo "Corpus PL généré et vérifié sans chevauchement."
}

gen_cs() {
  render_lines "cs" "train" 20 17 << 'LINES'
Vlak přijíždí v osm hodin přesně na nástupiště.
Český jazyk používá háčky i čárky nad písmeny.
Řeka teče údolím kolem starého lesa.
Ďábel a ťuknutí jsou v textu pro kontrolu.
Úředník zkontroloval jízdenku číslo 8.
Autobus odjíždí přesně v osm hodin.
Nádraží se otevírá v šest třicet ráno.
Tento doklad stojí 15 € u pokladny.
Žáci si dnes večer opakují látku.
Jízdenka stojí dnes o 4,50 % méně.
Pokladna zavírá v sedmnáct hodin.
Každé ráno čte Pavel místní noviny.
Cestující nastupují do vozu číslo 4.
Měsíční jízdenka platí po celý měsíc.
Pošťák chodí kolem poledne.
Naši přátelé navštíví muzeum zítra.
Tato cesta vede do sousední obce.
Okna míří do klidného vnitrobloku.
Kuchař kontroluje objednávky v kuchyni.
Osobní vlak jezdí každou hodinu.
Děti si klidně hrají na zahradě.
Knihovna půjčuje až tři knihy.
Tato zpráva obsahuje přesné údaje.
Rezervaci musíme potvrdit do čtvrtka.
Obloha zůstává jasná přes chladný vítr.
Každá místnost má na dveřích číslo.
Ranní vlak vyjíždí v sedm hodin.
Helena si zapisuje časy do sešitu.
Balíky se přijímají do šestnácti hodin.
Doporučený dopis dorazí do dvou dnů.
Recepce je otevřená celé odpoledne.
Cestující mají jízdenku po ruce.
Na hřebenech dnes fouká silný vítr.
Každý spis má vlastní evidenční číslo.
Jdeme po trase vyznačené na plánu.
Stavební práce potrvají do konce měsíce.
Denní světlo osvětluje velký sál.
Nový jízdní řád visí u vchodu.
Zavazadla zůstávají u číslovaných míst.
Sekretářka třídí listy podle abecedy.
Po dvou hodinách jízdy je plánovaná pauza.
Zpráva uvádí přesné místo schůzky.
Stromy lemují pěšinu směrem k řece.
Průvodčí kontroluje každý jízdní doklad.
Od rána prší lehký, klidný déšť.
Archivy se nacházejí v přízemí.
Cedule ukazuje směr na parkoviště.
Studenti pozorně poslouchají výklad.
Úplný spis odchází ještě dnes.
Dveře se otevírají deset minut před odjezdem.
Kurýr pokládá balík na stůl.
Každý týden přináší nové otázky.
V čítárně vládne soustředěný klid.
V dálce se rýsují hory na slunci.
Sešit obsahuje vyřešené úlohy.
Jasná odpověď se očekává do pátku.
Trh ožívá v časných ranních hodinách.
Elektronické jízdenky platí ve voze.
Pobřežní silnice nabízí dobrý výhled.
Výsledky jsou vyvěšeny na nástěnce.
Řidič zpomaluje před křižovatkou.
Lampa osvětluje kancelář večer.
Originály zůstávají v sekretariátu.
Další zastávkou je hlavní nemocnice.
Každý žák si chystá pomůcky na zítra.
Rejstřík uvádí datum zápisu.
Mraky se odpoledne přesouvají na východ.
Průvodce doprovází skupinu po stezce.
Porada začíná v půl deváté.
Na konci kapitoly je krátké shrnutí.
Most překlenuje úzký průplav.
Hosté se při příchodu zapisují do knihy.
Pošta se třídí brzy každé ráno.
Další strana shrnuje hlavní body.
Hlavní pokladna vydává skupinové jízdenky.
Každá učebna má čistou tabuli.
Víkendové spoje se mírně liší.
Zaměstnanec pomáhá cestujícím na nástupišti.
Obchodní ulice zůstává rušná až do večera.
Technické pokyny jsou přiloženy k zásilce.
Večerní spoj jede podle plánu.
Každý účastník dostane informační list.
Lesní cesta navazuje na silnici.
Sedadla jsou vyhrazena pro seniory.
Provozní řád visí u vstupu.
Krátká kontrola před odjezdem stačí.
Archivované spisy jsou řazeny podle let.
Chladné ráno slibuje pěkný den.
Každý řádek tabulky odpovídá jedné hodnotě.
Autobusy jezdí během dne pravidelně.
Jednací sál je v poledne připraven.
Na požádání vystavíme potvrzení.
Okna se otevírají do tiché zahrady.
Závěrečná zpráva dorazí příští pondělí.
Každý úsek cesty je jasně označen.
Novinky jsou vystaveny vpravo v regálu.
Linka podpory odpovídá od osmi hodin.
Hlášení upozorňuje na výluku koleje.
Děti si připravují sešity na diktát.
Ocelový most přechází úzké údolí.
Každý vzorec je vysvětlen na příkladech.
Online rezervace jsou zde dál dostupné.
Večerní vánek ochlazuje terasu.
Podepsané dokumenty posíláme poštou.
Rychlík staví v této stanici.
Každý cestující si ponechá svůj doklad.
Pečlivé čtení předchází zbytečným chybám.
Vyhlášky platí při odjezdu.
O svátcích je kancelář zavřená.
Krátký závěr shrnuje celý text.
Proč má ranní vlak dnes zpoždění?
Která přepážka prodává zlevněné jízdenky?
Kde se nachází nouzový východ?
Kolik stojí tato zpáteční cesta?
Pozor: výluka na koleji číslo 1!
Praktický tip: ověřte si čas předem.
Důležitá poznámka: doklad si uschovejte.
Spisová značka č. 42, oddíl B.
Sleva platí od 14 let věku.
V poledne podává jídelna teplé jídlo.
LINES

  render_lines "cs" "val" 28 21 << 'LINES'
Kavárna se otevírá v devět hodin ráno.
Srdečné pozdravy z města u řeky.
Balík váží přibližně 2,5 kg.
Pošta zavírá přesně v osmnáct hodin.
Studenti společně připravují prezentaci.
Košík čerstvého ovoce stojí 12 €.
Řidič čeká poblíž zastávky.
Návod vysvětluje obsluhu přístroje.
Práce se opravují velmi pečlivě.
Večer se v tomto období brzy stmívá.
LINES

  render_lines "cs" "test" 24 27 << 'LINES'
Č. 27: odjezd z koleje číslo 3.
Příjezd se hlásí na nástupišti B.
Děkujeme za krátký okamžik trpělivosti!
Kontrola jízdenek začíná v 8:15.
Po zaplacení obdržíte doklad.
Na hlavní nástupiště se jde po schodech.
Každý podnět se pečlivě prověřuje.
Další odjezd je ve dvacet hodin.
Listy jsou uloženy v pořadači.
Jízda trvá zhruba čtyřicet minut.
LINES

  check_no_overlap "cs"
  echo "Corpus CS généré et vérifié sans chevauchement."
}

gen_tr() {
  render_lines "tr" "train" 20 17 << 'LINES'
Tren sabah sekizde ana istasyondan kalkıyor.
İstanbul, İzmir ve Şanlıurfa önemli şehirlerdir.
Öğretmen ve öğrenci bugün öğleden sonra buluşuyor.
Güneşli sabah ışığı geniş salonu aydınlatıyor.
Görevli bilet numarası 8 için kontrol yapıyor.
Otobüs tam sekizde hareket ediyor.
İstasyon sabah altıda açılıyor.
Bu belge gişede 15 € tutuyor.
Öğrenciler bu akşam derslerini tekrar ediyor.
Bilet bugün yüzde 4,50 daha ucuz.
Gişe saat on yedide kapanıyor.
Her sabah Ahmet yerel gazeteyi okuyor.
Yolcular dördüncü vagona biniyor.
Aylık kart bir ay boyunca geçerli.
Postacı öğle saatlerinde uğruyor.
Arkadaşlarımız müzeyi yarın geziyor.
Bu yol komşu köye çıkıyor.
Pencereler sakin iç avluya bakıyor.
Aşçı mutfaktaki siparişleri kontrol ediyor.
Bölgesel tren her saat kalkıyor.
Çocuklar bahçede sakince oynuyor.
Kütüphane en fazla üç kitap ödünç veriyor.
Bu rapor kesin ölçüm verileri içeriyor.
Rezervasyonu perşembeye kadar onaylamalıyız.
Serin rüzgara rağmen gökyüzü açık kalıyor.
Her odanın kapısında bir numara var.
Sabah treni saat yedide hareket ediyor.
Elif saatleri defterine not ediyor.
Paketler saat on altıya kadar teslim ediliyor.
Taahhütlü mektup iki günde ulaşıyor.
Danışma öğleden sonra sürekli açık.
Yolcular biletlerini el altında tutuyor.
Yüksek kesimlerde bugün sert rüzgar esiyor.
Her dosyanın kendine özgü referans numarası var.
Planda gösterilen güzergahı izliyoruz.
Bakım çalışmaları ay sonuna kadar sürüyor.
Gün ışığı büyük salonu aydınlatıyor.
Yeni tarife girişte asılı duruyor.
Bagaj numaralı koltukların yanında kalıyor.
Sekreter sayfaları alfabetik sıraya koyuyor.
İki saatlik yolculuktan sonra mola planlanıyor.
Mesaj toplantı yerini açıkça belirtiyor.
Ağaçlar nehre inen patikayı çevreliyor.
Görevli her bileti dikkatle inceliyor.
Sabah saatlerinden beri hafif yağmur yağıyor.
Arşivler binanın zemin katında bulunuyor.
Tabela otopark yönünü gösteriyor.
Öğrenciler anlatımı dikkatle dinliyor.
Tam dosya bugün gönderiliyor.
Kapılar kalkıştan on dakika önce açılıyor.
Kurye paketi masanın üzerine bırakıyor.
Her hafta yeni sorular getiriyor.
Okuma salonunda sakin bir sessizlik var.
Uzakta dağlar güneş altında görünüyor.
Defter çözülmüş alıştırmaları içeriyor.
Net yanıt cumaya kadar bekleniyor.
Pazar yeri erken saatlerde canlanıyor.
Dijital biletler araçta kabul ediliyor.
Sahil yolu güzel bir manzara sunuyor.
Sonuçlar panoda yayımlanıyor.
Sürücü kavşaktan önce hızını azaltıyor.
Lamba akşamları çalışma odasını aydınlatıyor.
Asıl belgeler sekreterlikte saklanıyor.
Sonraki durak merkez hastanesi.
Her öğrenci yarın için eşyalarını hazırlıyor.
Kayıt defteri giriş tarihini gösteriyor.
Bulutlar öğleden sonra doğuya doğru ilerliyor.
Rehber gruba patikada eşlik ediyor.
Toplantı sekiz buçukta başlıyor.
Bölüm sonunda kısa bir özet yer alıyor.
Köprü dar kanalı geçiyor.
Ziyaretçiler gelince defteri imzalıyor.
Posta her sabah erken saatlerde ayrılıyor.
Sonraki sayfa ana noktaları özetliyor.
Ana gişe grup bileti veriyor.
Her derslikte temiz bir tahta var.
Hafta sonu seferleri biraz değişiyor.
Görevli perondaki yolculara yardımcı oluyor.
Çarşı caddesi geç saatlere kadar hareketli.
Teknik bilgiler gönderiye ekleniyor.
Akşam seferi planlandığı gibi yapılıyor.
Her katılımcıya bilgilendirme formu veriliyor.
Orman yolu anayola bağlanıyor.
Koltuklar yaşlı yolcular için ayrılıyor.
İç tüzük giriş kapısında asılı duruyor.
Hareketten önce kısa bir kontrol yeterli.
Arşivlenen dosyalar yıllara göre sıralanıyor.
Serin sabah güzel bir gün habercisi.
Tablodaki her satır bir değere karşılık geliyor.
Otobüsler gün boyunca düzenli çalışıyor.
Toplantı salonu öğlen hazır oluyor.
İstek üzerine alındı belgesi veriliyor.
Pencereler sessiz bahçeye açılıyor.
Son rapor pazartesi teslim ediliyor.
Yolculuğun her bölümü net işaretleniyor.
Yeni kitaplar rafın sağında duruyor.
Destek hattı sekizden itibaren yanıt veriyor.
Duyuru hattaki geçici kapanmayı bildiriyor.
Çocuklar dikte için defterlerini hazırlıyor.
Çelik köprü dar vadiden geçiyor.
Her formül basit örneklerle açıklanıyor.
Çevrimiçi rezervasyonlar burada sürüyor.
Akşam esintisi terası serinletiyor.
İmzalı evraklar posta ile gönderiliyor.
Hızlı tren bu istasyonda duruyor.
Her yolcu biletini yanında saklıyor.
Dikkatli okuma sık hataları önlüyor.
Duyurular kalkış anında geçerli sayılıyor.
Resmi tatillerde büro kapalı kalıyor.
Kısa sonuç tüm metni özetliyor.
Sabah treni bugün neden gecikti?
Hangi gişe indirimli bilet satıyor?
Acil çıkış nerede bulunuyor?
Bu gidiş dönüş yolculuğu ne kadar?
Dikkat: 1 numaralı hatta çalışma var!
Pratik öneri: saati önceden kontrol edin.
Önemli not: bu belgeyi saklayın.
Dosya no 42, bölüm B.
İndirim 14 yaşından itibaren geçerli.
Öğlen yemekhanede sıcak yemek çıkıyor.
LINES

  render_lines "tr" "val" 28 21 << 'LINES'
Kafe sabah dokuzda açılıyor.
Nehir kıyısındaki şehirden içten selamlar.
Paket yaklaşık 2,5 kg geliyor.
Postane tam on sekizde kapanıyor.
Öğrenciler sunumu birlikte hazırlıyor.
Taze meyve sepeti 12 € tutuyor.
Şoför durağın yakınında bekliyor.
Kılavuz cihazın kullanımını anlatıyor.
Ödevler özenle kontrol ediliyor.
Akşamları bu mevsimde erken kararıyor.
LINES

  render_lines "tr" "test" 24 27 << 'LINES'
No 27: 3 numaralı hattan kalkış.
Varış B peronunda anons ediliyor.
Kısa bir süre beklediğiniz için teşekkürler!
Bilet kontrolü saat 8:15'te başlıyor.
Ödeme sonrası makbuz veriliyor.
Ana perona merdivenden çıkılıyor.
Her başvuru dikkatle inceleniyor.
Sonraki kalkış saat yirmide.
Sayfalar dosyada düzenli duruyor.
Yolculuk yaklaşık kırk dakika sürüyor.
LINES

  check_no_overlap "tr"
  echo "Corpus TR généré et vérifié sans chevauchement."
}

gen_vi() {
  render_lines "vi" "train" 20 17 << 'LINES'
Tàu khởi hành lúc tám giờ sáng từ ga chính.
Đà Nẵng, Huế và Cần Thơ là những đô thị lớn.
Thầy giáo và học sinh ôn bài vào buổi tối.
Ánh nắng sớm chiếu sáng căn phòng rộng rãi.
Nhân viên kiểm tra vé số 8 tại quầy.
Xe buýt xuất phát đúng tám giờ sáng.
Nhà ga mở cửa lúc sáu giờ rưỡi sáng.
Hồ sơ này có giá 15 € tại phòng vé.
Học sinh xem lại bài học tối nay.
Giá vé hôm nay giảm 4,50 % so với trước.
Phòng vé đóng cửa lúc mười bảy giờ.
Mỗi sáng Minh đọc báo địa phương.
Hành khách lên toa số 4 đúng giờ.
Vé tháng có hiệu lực trong suốt một tháng.
Nhân viên bưu điện ghé qua vào buổi trưa.
Bạn bè chúng tôi thăm bảo tàng vào ngày mai.
Con đường này dẫn tới ngôi làng lân cận.
Các ô cửa sổ nhìn ra sân trong yên tĩnh.
Đầu bếp kiểm tra đơn đặt hàng trong bếp.
Tàu địa phương khởi hành mỗi giờ một chuyến.
Trẻ em chơi đùa yên bình trong khu vườn.
Thư viện cho mượn tối đa ba cuốn sách.
Báo cáo này chứa số liệu đo lường chính xác.
Chúng ta cần xác nhận đặt chỗ trước thứ năm.
Bầu trời vẫn quang đãng dù gió se lạnh.
Mỗi phòng đều có số gắn trên cánh cửa.
Chuyến tàu sáng khởi hành lúc bảy giờ.
Lan ghi chép các khung giờ vào sổ tay.
Bưu kiện được nhận trước mười sáu giờ.
Thư bảo đảm đến nơi trong vòng hai ngày.
Quầy lễ tân mở cửa suốt buổi chiều.
Hành khách giữ sẵn vé trong tầm tay.
Trên vùng cao hôm nay gió thổi khá mạnh.
Mỗi hồ sơ có mã tham chiếu riêng.
Chúng ta đi theo lộ trình ghi trên bản đồ.
Công việc sửa chữa kéo dài đến cuối tháng.
Ánh sáng ban ngày chiếu sáng hội trường lớn.
Bảng giờ mới được treo ngay gần lối vào.
Hành lý đặt gọn cạnh các ghế đánh số.
Thư ký sắp xếp tài liệu theo thứ tự.
Sau hai giờ di chuyển có một quãng nghỉ.
Thông báo nêu rõ địa điểm cuộc họp.
Hàng cây chạy dọc lối đi ra bờ sông.
Nhân viên soát vé kiểm tra từng vé đi tàu.
Mưa nhẹ rơi đều từ lúc rạng sáng.
Kho lưu trữ nằm ở tầng trệt của tòa nhà.
Biển chỉ dẫn hướng ra bãi đỗ xe.
Học viên chăm chú lắng nghe bài giảng.
Hồ sơ đầy đủ được gửi đi ngay hôm nay.
Cửa mở mười phút trước giờ khởi hành.
Người giao hàng đặt kiện hàng lên bàn.
Mỗi tuần đều mang đến những câu hỏi mới.
Phòng đọc giữ sự yên tĩnh tập trung.
Xa xa, dãy núi hiện rõ dưới ánh nắng.
Vở bài tập ghi lại các bài đã giải.
Câu trả lời rõ ràng được chờ trước thứ sáu.
Khu chợ nhộn nhịp từ sáng sớm.
Vé điện tử được chấp nhận trên chuyến đi.
Đường ven biển mang lại tầm nhìn thoáng đãng.
Kết quả được niêm yết trên bảng thông báo.
Tài xế giảm tốc độ khi tới ngã tư.
Đèn bàn chiếu sáng phòng làm việc buổi tối.
Bản gốc được lưu giữ tại văn phòng.
Điểm dừng tiếp theo là bệnh viện trung tâm.
Mỗi học sinh chuẩn bị dụng cụ cho ngày mai.
Sổ đăng ký ghi nhận ngày tiếp nhận.
Mây trôi về hướng đông vào buổi chiều.
Hướng dẫn viên đi cùng đoàn trên đường mòn.
Cuộc họp bắt đầu lúc tám giờ rưỡi.
Cuối chương có phần tóm tắt ngắn gọn.
Cây cầu bắc qua con kênh hẹp.
Khách đến ký tên vào sổ lưu niệm.
Thư từ được phân loại vào mỗi sáng sớm.
Trang tiếp theo tóm lược các ý chính.
Quầy chính phát hành vé theo nhóm.
Mỗi lớp học đều có bảng viết sạch sẽ.
Lịch chạy cuối tuần thay đổi đôi chút.
Nhân viên hỗ trợ hành khách trên sân ga.
Phố mua sắm nhộn nhịp đến khuya.
Hướng dẫn kỹ thuật đi kèm kiện hàng.
Chuyến buổi chiều chạy đúng lịch trình.
Mỗi người tham gia nhận một tờ thông tin.
Đường rừng nối liền với quốc lộ.
Ghế ngồi ưu tiên dành cho người lớn tuổi.
Nội quy được treo ngay tại cửa ra vào.
Kiểm tra nhanh trước khi đi là đủ.
Hồ sơ lưu trữ được xếp theo từng năm.
Buổi sáng mát mẻ báo hiệu ngày đẹp trời.
Mỗi dòng trong bảng ứng với một giá trị.
Xe buýt hoạt động đều đặn suốt cả ngày.
Phòng họp sẵn sàng vào lúc buổi trưa.
Biên nhận chi tiết được cấp khi yêu cầu.
Các cửa sổ mở ra khu vườn yên tĩnh.
Báo cáo cuối cùng nộp vào thứ hai tới.
Mỗi chặng hành trình đều được đánh dấu rõ.
Sách mới đặt ở bên phải giá sách.
Bộ phận hỗ trợ trực từ tám giờ sáng.
Thông báo nêu việc tạm đóng một đoạn ray.
Học sinh chuẩn bị vở để viết chính tả.
Cầu thép bắc qua thung lũng hẹp.
Mỗi công thức đều có ví dụ minh họa.
Đặt chỗ trực tuyến vẫn mở tại đây.
Gió chiều làm mát khoảng sân hiên.
Tài liệu đã ký được gửi qua đường bưu điện.
Tàu nhanh có dừng tại nhà ga này.
Mỗi hành khách tự giữ vé của mình.
Đọc kỹ giúp tránh những lỗi thường gặp.
Thông báo có hiệu lực từ lúc khởi hành.
Văn phòng nghỉ vào các ngày lễ.
Phần kết ngắn gọn tóm tắt toàn bộ bài.
Vì sao chuyến tàu sáng nay bị trễ?
Quầy nào bán vé có mức giá ưu đãi?
Lối thoát hiểm nằm ở vị trí nào?
Chuyến đi khứ hồi này tốn bao nhiêu?
Chú ý: đang thi công trên đường ray số 1!
Lời khuyên thực tế: kiểm tra giờ trước.
Lưu ý quan trọng: giữ lại giấy xác nhận.
Số hồ sơ 42, khu vực B.
Mức ưu đãi áp dụng từ 14 tuổi.
Buổi trưa, nhà ăn phục vụ bữa ăn nóng.
LINES

  render_lines "vi" "val" 28 21 << 'LINES'
Quán cà phê mở cửa lúc chín giờ sáng.
Lời chào thân ái từ thành phố bên sông.
Kiện hàng nặng khoảng 2,5 kg.
Bưu điện đóng cửa đúng mười tám giờ.
Sinh viên cùng chuẩn bị bài thuyết trình.
Giỏ trái cây tươi có giá 12 €.
Tài xế đang đợi gần điểm dừng xe.
Tài liệu hướng dẫn cách vận hành thiết bị.
Bài làm được chấm chữa rất cẩn thận.
Buổi tối vào mùa này trời mau tối.
LINES

  render_lines "vi" "test" 24 27 << 'LINES'
Số 27: khởi hành từ đường ray số 3.
Thông báo đến ga được phát tại sân ga B.
Cảm ơn bạn đã kiên nhẫn chờ trong giây lát!
Soát vé bắt đầu lúc 8:15 sáng.
Biên lai được trao sau khi thanh toán.
Lối lên sân ga chính đi bằng cầu thang.
Mỗi hồ sơ đều được rà soát kỹ lưỡng.
Chuyến tiếp theo khởi hành lúc hai mươi giờ.
Các tờ tài liệu xếp gọn trong bìa hồ sơ.
Chuyến đi kéo dài khoảng bốn mươi phút.
LINES

  check_no_overlap "vi"
  echo "Corpus VI généré et vérifié sans chevauchement."
}

gen_fr() {
  render_lines "fr" "train" 20 17 << 'LINES'
Où est le train du matin, enfant ?
Quel beau jour à Paris et à Lyon !
Élodie, Zoé et François vérifient le billet numéro 8.
L'autobus part à huit heures précises.
La gare ouvre à six heures et demie.
Ce document coûte 15 € au guichet.
Les élèves révisent leurs leçons ce soir.
Un billet coûte 4,50 % moins cher aujourd'hui.
Le guichet ferme à dix-sept heures.
Chaque matin, Paul lit le journal local.
Les voyageurs montent dans la voiture numéro 4.
Un abonnement mensuel est valable pendant un mois.
Le facteur passe vers midi.
Nos amis visitent le musée demain.
Ce chemin mène au village voisin.
Les fenêtres donnent sur la cour intérieure.
Le cuisinier vérifie les commandes en cuisine.
Un train régional part toutes les heures.
Les enfants jouent calmement dans le jardin.
La bibliothèque prête jusqu'à trois livres.
Ce rapport contient des données précises.
Nous devons confirmer la réservation avant jeudi.
Le ciel reste dégagé malgré le vent frais.
Chaque salle porte un numéro sur la porte.
Le train du matin part à sept heures.
Hélène note les horaires dans son carnet.
Les colis sont remis avant seize heures.
Une lettre recommandée arrive en deux jours.
Le bureau d'accueil est ouvert tout l'après-midi.
Les passagers gardent leur billet à portée de main.
Le vent souffle fort sur les hauteurs aujourd'hui.
Chaque dossier porte un numéro de référence.
Nous suivons l'itinéraire indiqué sur le plan.
Les travaux durent jusqu'à la fin du mois.
La lumière du jour éclaire la grande salle.
Un nouvel horaire est affiché près de l'entrée.
Les bagages restent près des sièges numérotés.
La secrétaire classe les feuilles par ordre.
Une pause est prévue après deux heures de route.
Le message indique le lieu de réunion.
Les arbres bordent le sentier vers la rivière.
Le contrôleur vérifie chaque titre de transport.
Une pluie légère tombe depuis l'aube.
Les archives sont conservées au rez-de-chaussée.
Un panneau indique la sortie vers le parking.
Les étudiants écoutent avec attention.
Le dossier complet est envoyé aujourd'hui.
Les portes ouvrent dix minutes avant le départ.
Le livreur pose le colis sur la table.
Chaque semaine apporte de nouvelles questions.
Le calme règne dans la salle de lecture.
Au loin, les montagnes apparaissent au soleil.
Le cahier rassemble les exercices corrigés.
Une réponse claire est attendue avant vendredi.
Le marché s'anime dès les premières heures.
Les billets électroniques sont acceptés à bord.
La route côtière offre une belle vue.
Les résultats sont affichés sur le tableau.
Le conducteur ralentit à l'approche du carrefour.
Une lampe éclaire le bureau le soir venu.
Les originaux restent au secrétariat.
Le prochain arrêt est l'hôpital central.
Chaque élève prépare son matériel pour demain.
Le registre indique la date d'enregistrement.
Les nuages s'éloignent vers l'est cet après-midi.
Un guide accompagne le groupe sur le sentier.
La réunion commence à huit heures et demie.
Les notes sont résumées à la fin du chapitre.
Le pont franchit le canal étroit.
Les visiteurs signent le registre à l'arrivée.
Le courrier est trié tôt chaque matin.
La page suivante résume les points essentiels.
Le guichet principal délivre les billets de groupe.
Chaque salle dispose d'un tableau propre.
Les horaires du week-end changent légèrement.
Un agent renseigne les voyageurs sur le quai.
La rue commerçante reste animée tard le soir.
Les notices techniques accompagnent l'envoi.
Le départ de l'après-midi part sans retard.
Chaque participant reçoit une fiche d'information.
Le chemin forestier rejoint la route principale.
Les places assises sont réservées aux personnes âgées.
Le règlement intérieur figure à l'entrée.
Un contrôle rapide suffit avant le départ.
Les archives sont classées par année.
Le matin frais annonce une belle journée.
Chaque ligne du tableau affiche une donnée.
Les bus circulent toute la journée.
La salle de conférence est prête à midi.
Un reçu détaillé est remis sur demande.
Les fenêtres s'ouvrent sur un jardin paisible.
Le rapport final est remis lundi prochain.
Chaque étape du trajet est clairement balisée.
Les nouveautés sont placées à droite sur l'étagère.
Le service d'aide répond dès huit heures.
Un avis signale la fermeture temporaire de la voie.
Les élèves préparent leurs cahiers pour la dictée.
Le pont métallique traverse la vallée étroite.
Chaque formule est expliquée par des exemples clairs.
Les réservations en ligne restent disponibles ici.
La brise du soir rafraîchit la terrasse.
Les documents signés sont envoyés par courrier.
Le train rapide s'arrête dans cette gare.
Chaque voyageur conserve son billet de transport.
Une lecture attentive évite les erreurs fréquentes.
Les horaires affichés s'appliquent au départ.
Le bureau est fermé les jours fériés.
Une brève conclusion résume l'ensemble du texte.
Pourquoi le train du matin a-t-il du retard ?
Quel guichet vend des billets à tarif réduit ?
Où se trouve la sortie de secours ?
Combien coûte cet aller-retour ?
Attention : travaux sur la voie numéro 1 !
Conseil pratique : vérifiez l'heure à l'avance.
Note importante : conservez ce justificatif.
Référence dossier n° 42, section B.
Le tarif réduit s'applique dès 14 ans.
À midi, la cantine sert un repas chaud.
LINES

  render_lines "fr" "val" 28 21 << 'LINES'
Le café ouvre à neuf heures du matin.
Sincères salutations de la ville au bord du fleuve.
Le colis pèse environ 2,5 kg.
Le bureau de poste ferme à dix-huit heures.
Les étudiants préparent ensemble leur exposé.
Un panier de fruits frais coûte 12 €.
Le chauffeur attend près de l'arrêt.
Un manuel explique le fonctionnement de l'appareil.
Les copies sont corrigées avec soin.
Le soir tombe tôt en cette saison.
LINES

  render_lines "fr" "test" 24 27 << 'LINES'
N° 27 : départ depuis la voie 3.
L'arrivée est annoncée sur le quai B.
Merci de patienter un court instant !
Le contrôle des billets débute à 8 h 15.
Un reçu est remis après le paiement.
L'accès au quai principal se fait par l'escalier.
Chaque demande est examinée attentivement.
Le prochain départ est à vingt heures.
Les feuilles sont rangées dans le classeur.
Le trajet dure environ quarante minutes.
LINES

  check_no_overlap "fr"
  echo "Corpus FR généré et vérifié sans chevauchement."
}

case "$LANG_ARG" in
  es) gen_es ;;
  de) gen_de ;;
  mg) gen_mg ;;
  pl) gen_pl ;;
  cs) gen_cs ;;
  tr) gen_tr ;;
  vi) gen_vi ;;
  fr) gen_fr ;;
  all)
    gen_es
    gen_de
    gen_mg
    gen_pl
    gen_cs
    gen_tr
    gen_vi
    gen_fr
    ;;
  *)
    echo "Langue non prise en charge : $LANG_ARG (utiliser es, de, mg, pl, cs, tr, vi, fr ou all)"
    exit 1
    ;;
esac
