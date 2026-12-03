# Volpiano — estratto geografico di sviluppo

Scaricato il 17 ottobre 2026 tramite Overpass API. Timestamp banca dati: **2026-10-17T05:27:19Z**. Bounding box: sud 45.185, ovest 7.758, nord 45.211, est 7.788. La query esatta e la conversione riproducibile sono in `tools/import_osm.py`.

**© OpenStreetMap contributors**, [copyright e licenza](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). `volpiano.json` è una banca dati derivata: mantenere attribuzione e licenza e, in caso di distribuzione pubblica, renderla disponibile secondo ODbL. I dati originali completi rimangono in `local/volpiano.osm.json`; il file distribuibile omette indirizzi, civici e tag personali.

## Superfici e viabilità — 2 dicembre 2026

Un estratto supplementare [OpenStreetMap](https://www.openstreetmap.org/copyright), scaricato con Overpass e timestamp **2026-12-02T19:54:24Z**, aggiunge 39 aree: parcheggi a cielo aperto e superfici pedonali o pavimentate mappate come way chiuse. Sono esclusi parcheggi sotterranei, multipiano e superfici esplicitamente erbose o non pavimentate. Quando la pavimentazione di un parcheggio non è indicata viene rappresentata con asfalto stimato; relazioni multipoligono e buchi non sono ancora importati. Query, conversione e proiezione sono in `tools/import_osm.py`; `python tools/import_osm.py --download-surfaces` aggiorna il file sorgente locale, e `python tools/import_osm.py` rigenera i dati offline. Stessa attribuzione e licenza ODbL indicate sopra.

Gli edifici vicini alle strade hanno anche una fascia pavimentata illustrativa di 3 m, non rilevata dalla mappa: serve a suggerire cortili e pertinenze, evitando le aree riservate ai modelli di piazza e scuola. I ciuffi automatici vengono esclusi dai piazzali. Le strade di servizio senza larghezza OSM sono stimate a 3,5 m e senza marciapiedi, mentre i marciapiedi esplicitamente mappati sono conservati. Le aree pedonali chiuse non vengono più disegnate come strade lungo il perimetro. Le missioni mantengono un diorama intorno ai percorsi; la guida libera carica l'intero estratto, che resta comunque limitato rispetto al territorio comunale.

## Facciate e Via Trieste

Nel gioco, l'impronta OSM dell'edificio 215468953 interseca la carreggiata semplificata di Via Trieste a nord della scuola. La geometria visiva e di collisione viene ritagliata lungo la strada, con un margine; il dato cartografico originale non viene modificato. La correzione non costituisce un rilievo della facciata o una modifica reale della strada.

Gli edifici lontani dalla missione ricevono facciate procedurali leggere con finestre, porte, persiane e alcuni balconi, e gli edifici privi di altezza censita usano altezze stimate differenti. Lampioni, panchine, fioriere e cestini aggiunti lungo le strade sono arredi illustrativi. La maggiore densità di dettagli aumenta il carico grafico; nella guida libera le facciate leggere sono suddivise per zona e limitate per distanza.

## Guida libera

La modalità carica il rettangolo dell'estratto OSM, da 45.185 a 45.211 N e da 7.758 a 7.788 E, circa 2,35 × 2,89 km. Le strade e gli edifici provengono dallo stesso estratto offline; le geometrie che attraversano il confine e la copertura OSM incompleta limitano la ricostruzione. L'area è delimitata: non include l'intero territorio comunale. Il percorso guidato, le frecce e il traguardo non sono richiesti in questa modalità. Poiché le carreggiate sono larghe 6–7 m per convenzione e non rilevate, le impronte degli edifici che le invadono o le stringono sotto i 5 m fra muro e muro vengono ritagliate nel gioco (stesso criterio di Via Trieste); il dato cartografico non viene modificato e chiesa, municipio, scuola e Piazza Madonna restano con l'impronta originale.

## Conversione e percorso

Origine 45.198 N, 7.773 E; proiezione equirettangolare locale con raggio terrestre 6.371.000 m. X est, Z sud; scala 1 unità Godot = 1 metro. Terreno piano, larghezza stradale convenzionale 6–7 m, bordi pedonali illustrativi. Edifici estrusi dalle impronte OSM con altezza stilizzata variabile, usando i piani mappati quando presenti. Non sono ricostruzioni delle facciate reali. Ponti e livelli non sono ancora modellati in quota; il grafo collega esclusivamente nodi OSM condivisi, senza intersezioni geometriche inventate. Dettagli della Fase 3 e secondo estratto in [TOWN_REFERENCES.md](TOWN_REFERENCES.md).

L'estratto contiene 591 vie, 1985 nodi stradali accessibili e 3593 archi diretti. Il percorso pubblico di esplorazione parte da un nodo di Via Trento e raggiunge Via Brandizzo attraverso Corso Regina Margherita, per circa 455 m. Non rappresenta la partenza privata né l'arrivo scolastico definitivo. L'esplorazione guidata usa un diorama attorno al percorso; la guida libera carica l'intero estratto disponibile.

La ricerca Dijkstra usa segmenti reali e rispetta `oneway=yes`, `oneway=-1`, rotatorie e precedenza dei tag `motorcar`, `motor_vehicle`, `vehicle`, `access`. Esclude accessi privati, destinazione, condizionali e direzioni reversibili. Le vie coinvolte in relazioni di divieto di svolta sono escluse integralmente: scelta conservativa che riduce la connettività, da sostituire con gestione delle singole svolte. Documentazione: [oneway](https://wiki.openstreetmap.org/wiki/Key:oneway), [access](https://wiki.openstreetmap.org/wiki/Key:access), [Overpass](https://wiki.openstreetmap.org/wiki/Overpass_API/Language_Guide).

La guida mostra punti e tappe sul percorso già calcolato; non ricalcola la rotta fuori percorso. Le esclusioni valgono per la navigazione: non sono barriere fisiche che impediscono al giocatore di imboccare una via.

## Scuola e accesso: verifica ancora aperta

- [Istituto Comprensivo: Guglielmo da Volpiano](https://www.icvolpiano.edu.it/luogo/scuola-primaria-guglielmo-da-volpiano/): conferma Via Trieste 1.
- [Relazione tecnica comunale](https://www.comune.volpiano.to.it/it-it/download/relazione-tecnica-illustrativa-42933-2-1209-58ec93f0ca352f412d7fb9ea9a6b658b): descrive l'ingresso principale su Via Trieste e un'uscita sul lato Via Brandizzo. Documento storico, non prova dell'accessibilità odierna in automobile.
- [Segnalazione comunale 37/2026, 10 febbraio 2026](https://www.comune.volpiano.to.it/it-it/servizi-online/segnalazioni/37-10-02-2026-25777-1-e2af2b00d1923dd61dfcd8c7fedfd5fe): richiama divieti durante ingresso e uscita scolastici. È una segnalazione, non l'ordinanza che ne definisce tratto e orari.

Per prudenza Via Trieste è esclusa dal grafo guidabile. Occorre verificare ordinanza vigente, tratto, orari, ingresso corretto e punto di sosta consentito prima di attivare Missione Scuola. Non è dichiarata conclusa la Fase 2.

Aggiornamento della Fase 5: individuato l'avviso comunale del 2022 che descrive il tratto scolastico soggetto a divieti; non equivale alla verifica definitiva della disciplina attuale. È ora giocabile una **versione racconto** che si ferma su Via Brandizzo e narra il seguito a piedi. Percorso, nuova fonte e limiti in [STORY_NOTES.md](../../STORY_NOTES.md). La missione privata definitiva resta subordinata alla verifica della Fase 2.

## Riproduzione

`python tools/import_osm.py` rigenera il JSON dall'estratto locale senza rete. `python tools/import_osm.py --download` aggiorna l'estratto via rete; verificare nuovamente fonti, percorso e timestamp dopo ogni aggiornamento. Il gioco non usa la rete.

Per personalizzare la partenza creare `local/map_config.json` con `origin: [lat, lon]`, `scale: 1.0` ed eventualmente `spawn_lat_lon: [lat, lon]`, quindi eseguire `python tools/import_osm.py --config local/map_config.json`. Viene prodotto esclusivamente `local/volpiano.private.json`, caricato automaticamente se presente. La partenza viene agganciata al nodo accessibile più vicino entro 30 m: verificare manualmente la scelta. L'arrivo rimane quello esplorativo. Rimuovere il file privato per tornare al percorso pubblico; escludere tutta `local/` da ogni distribuzione.
