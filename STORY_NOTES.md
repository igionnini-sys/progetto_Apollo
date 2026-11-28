# Fase 5 — storia e missioni

## Avvio e contenuto

**Aggiornamento del 28 novembre 2026 — revisione Missione 1:** monete, banconote, stelle, casse, passanti e soste sono distribuiti lungo la **distanza reale** del percorso (evitando i muri del sottopasso di Via Novara e gli edifici). Il cerchio finale non consente più di aggirare il semaforo rosso o le soste di *Il Parcheggio Perfetto*; dal menu principale sono accessibili direttamente **Le storie di Apollo** e **Il nostro album**. Con `local/home_departure.json` attivo il viaggio comprende **49 segmenti** (85 controlli superati con `tests/story_test.gd -- --with-home`). I dati pubblici descritti sotto si riferiscono alla versione senza configurazione personale.

Dal menu scegliere **Avvia gioco** (oppure **Le storie di Apollo → Missione Scuola**). Leggere l'introduzione illustrata (11 battute su 4 tavole) con **Avanti** fino a **Si parte!**. Mouse, Tab/frecce e Invio oppure il focus UI del controller comandano gli stessi pulsanti.

Il racconto percorre circa **1251 m su 47 segmenti OSM** dalla partenza pubblica di Via Trento attraverso Via Pasubio, Via Novara (sottopasso) e tutta Via Trieste fino alla sosta narrativa vicino alla scuola primaria. Lungo la strada sono distribuiti tre stelle facoltative, una scia di monete, 6 banconote del portafoglio del nonno, casse sfondabili e passanti. Al semaforo rosso occorre arrestarsi vicino al punto guida per un secondo (con indicazione percentuale dell'attesa); il verde consente di proseguire. Non sono previsti tempo limite o penalità irreversibili.

L'arresto finale apre l'epilogo illustrato con il saluto alla scuola, il bilancio del portafoglio (`win` ≥ 95%, `ok` ≥ 60%, `lose` < 60%) e le due gatte che salgono su Apollo per farsi riportare a casa: il tratto conclusivo a piedi viene raccontato, senza simulare la camminata. Terminati i dialoghi, si ricevono la schermata “MISSIONE COMPIUTA!”, il conteggio di stelle, soldi e casse, gli eventuali traguardi del portafoglio e la medaglia **Compagni di viaggio**. Si sblocca **Il Parcheggio Perfetto**: stesso percorso, due soste intermedie (al 30% e 65% della distanza) e una finale, oltre alla sosta al semaforo, con medaglia **Pilota gentile**. Non viene valutata l'orientazione precisa del mezzo: è una sfida introduttiva per bambini.

Dalla Fase 6 medaglie, sblocco e record delle stelle vengono salvati su disco in `user://`. Le stelle della missione si azzerano rigiocando, mentre il record conserva il massimo ottenuto; non sono necessarie per completare la storia. Le stelle dei parchi appartengono alla raccolta separata, anch'essa persistente. La posizione e la tappa corrente non sono salvate.

## Limite geografico della versione racconto

Il punto di partenza non identifica l'abitazione privata. La sosta finale è un obiettivo illustrativo su un nodo di Via Trieste, a circa 30 m in linea d'aria dal punto mappa scolastico; **non è un posto auto censito né un ingresso carrabile verificato**. Il passaggio narrativo a piedi non certifica un percorso pedonale o un cancello utilizzabile oggi.

Il [Comune, avviso del 9 settembre 2022](https://www.comune.volpiano.to.it/it-it/novita/avvisi/2022/viabilita/modifiche-alla-viabilita-negli-orari-di-entrata-e-uscita-scolastica-251675-1-20c1a67f082208876179e82838539976), descrive divieti scolastici su Via Trieste fra Via Brandizzo e Via Fiume e sul piazzale della sala polivalente, nelle fasce 8–9, 12–13 e 16–17, con deroghe. Il documento aiuta a delimitare la ricerca, ma non basta a certificare accessi e sosta attuali. Resta aperta la verifica della Fase 2 prima del tragitto definitivo dalla partenza privata.

`data/map/story_route.json` conserva `preview=true` e `school_vehicle_access_verified=false`. `python tools/build_story_route.py` rigenera il percorso dal grafo pubblico, usando archi accessibili e senza modificare i dati OSM. Il percorso è Via Trento → Via Pasubio → Via Novara a destra → sottopasso → tutta Via Trieste (SP3) fino alla scuola primaria; Via Trieste ora è percorribile nel grafo. Il semaforo è una regola di gioco sul nodo OSM **921141638** (incrocio con Via Fiume), non un impianto censito. Arresto richiesto, colori e tempi sono regole di gioco, non riproduzioni dell'impianto reale.

## Personaggi configurabili

Nonno e nipotina sono moduli seduti separati con viso, capelli, abiti e cinture diagonali e addominali. La cabina è stata adattata per renderli visibili. Il controller del veicolo conserva la stessa interfaccia `animate()` e non dipende dalla geometria dei personaggi.

Impostazioni predefinite in `data/characters/family.json`. Per personalizzare senza modificare i dati distribuiti creare facoltativamente `local/family.json`:

```json
{
  "grandfather": {"name": "Nonno", "skin": "efd0ad", "hair": "d7d9d1", "shirt": "688c9d"},
  "granddaughter": {"name": "Nipotina", "skin": "efd0ad", "hair": "795b48", "shirt": "d58f9f"}
}
```

Sono accettati anche aggiornamenti parziali. Nomi vuoti e colori invalidi mantengono i valori predefiniti; i nomi sono limitati a 24 caratteri. Riavviare il gioco o caricare un altro ambiente per applicare la configurazione. Le forme restano cartoon generiche: non vengono dedotti tratti personali da fotografie non fornite.

## Moduli e gerarchia

```text
Main — scripts/gameplay/main.gd
├── VolpianoOSM — scripts/environment/volpiano_world.gd
│   └── Semaforo narrativo — scripts/environment/story_traffic_light.gd
├── Apollo / Visual — scripts/vehicles/apollo_visual.gd
│   ├── Nonno — scripts/characters/seated_passenger.gd
│   └── Nipotina — scripts/characters/seated_passenger.gd
├── ProvaGuida — scripts/gameplay/story_mission.gd in modalità storia
│   └── Tre stelle — scripts/gameplay/story_star.gd
├── Dialoghi — scripts/gameplay/dialogue_player.gd
├── Camera narrativa temporanea
└── HUD — scripts/ui/hud.gd
```

`family_profile.gd` carica e valida la configurazione; `data/dialogue/school.json` contiene battute italiane, interlocutori ed eventi. La macchina degli stati distingue menu, introduzione, guida, epilogo e completamento. Il mezzo non può muoversi durante i dialoghi; riavviare ricrea stelle e soste, ripristina il rosso e cancella gli eventi già mostrati nel viaggio.

## Verifica riproducibile

```powershell
python tests/story_data_test.py
& '.tools/godot/Godot_v4.6.1-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/story_test.gd
& '.tools/godot/Godot_v4.6.1-stable_win64_console.exe' --path . --script tests/story_capture.gd
```

Quattro test Python verificano continuità e accessibilità del percorso, ordine Via Pasubio → Via Novara → Via Trieste, origine OSM del semaforo e coerenza dei dialoghi. Il test Godot esegue **83 controlli** (85 con `--with-home`), percorrendo fisicamente tutti i segmenti e impostando la direzione alle giunzioni; verifica anche cinture, configurazione, pausa, sottopasso libero, blocco salto semaforo/soste, raccolta, audio pool, movimenti ridotti, epilogo, reset, menu e sblocco. Per la sfida bonus prepara direttamente le soste: non è un secondo giro guidato automaticamente.

`story_capture.gd` cattura rapidamente menu, introduzione e selezione storie. Per catturare anche arrivo e completamento usare `story_test.gd` con renderer reale e `-- --visual-only`: questa modalità sposta il veicolo lungo i segmenti e non sostituisce il test fisico headless. Immagini in `build/verifica/fase5-*.png` esaminate con OpenGL Compatibility su RTX 4080. Non costituiscono un benchmark o una prova con controller fisico.
