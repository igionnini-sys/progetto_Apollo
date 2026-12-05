# Registro modifiche

## 5 dicembre 2026 — Ottimizzazioni Android a parità di immagine

- **Ombre della città a blocchi da 80 m** (`town_batch.gd`, solo profilo mobile): le istanze dei gruppi grandi sono copiate in nodi «solo ombra» più piccoli e i blocchi visibili da 240 m non proiettano più. Il passaggio d'ombra (60 m attorno alla camera) non ridisegna più interi blocchi lontani: primitive d'ombra 1,47 M → 0,50 M per fotogramma a Volpiano.
- **LOD automatici per Apollo e Gino** (`mesh_merge.gd`): le mesh fuse ricevono livelli semplificati calcolati in un thread dopo il caricamento; Apollo alla distanza della camera di guida passa da circa 306.000 a 68.000 primitive, anche nell'ombra.
- **Sfere e vasi più leggeri** sul mobile (sfere 120 triangoli invece di 224, vasi a 16 lati invece di 28); una sola mesh per forma condivisa da tutti i blocchi.
- **MSAA 2× su Android** (`Quality.MOBILE_MSAA`, `msaa_3d.mobile=1`; prima nessun antialiasing): bordi dei tetti non più scalettati e linee sottili (fessure delle porte, targa) che non spariscono più con il 3D a 900p. Costo atteso basso sulle GPU a tile, non misurato sul telefono.
- **Risultato sul PC** con il renderer di Android: primitive totali −37% (3,64 M → 2,30 M), chiamate di disegno +4%, immagine invariata (differenza media 0,013 livelli su 255). Costruzione della città +0,4 s. Nessuna misura sul telefono; dettagli e proposte da provare in `PERFORMANCE.md`.
- **Test**: `mobile_profile_test` controlla MSAA, copie d'ombra e LOD; superati anche `smoke`, `town`, `realism`, `volpiano`, `christmas`, `vehicle_detail`, `graphics_levels` (Vulkan e OpenGL), `free_roam`.

## 5 dicembre 2026 — Sottopasso di Via Novara scavato, cielo notturno di Natale e luci posteriori

- **Sottopasso vero** (`scripts/environment/novara_underpass.gd`): la strada scende sotto il piano di Volpiano fino a 4,6 m, con rampa nord di circa 50 m (circa 10%), fondo sotto il ponte e risalita di circa 110 m verso Via Trieste; raccordi parabolici dove cambia la pendenza. Prima il mondo era piatto e la «trincea» erano due muri alti ai lati di una strada in quota.
- **Muri senza fessure**: carreggiata, segnaletica, muri e collisioni sono mesh continue costruite sulle stesse sezioni ogni 2 m (prima conci rettilinei da 4 m che in curva lasciavano passare la luce). Sommità dei muri a filo del prato, balaustra e steccato sul coronamento, giunti dei pannelli ogni 4 m; lo shader dei muri (`building.gdshader`, nuovi parametri `height_from_uv` e `brick_chips`) misura umidità e schizzi dall'asfalto e non mostra mattoni.
- **Prato ritagliato** sopra la trincea (`build_ground`, stessa mesh per vista e collisione) e campagna esterna come cornice attorno al diorama, che non copre più la trincea. Ponte ferroviario e cartello 3,60 m seguono la nuova quota; tappe, frecce dorate, monete e banconote della Missione 1 stanno sull'asfalto in fondo alla trincea. La camera non passa più dietro i muri (braccio con collisione anche sul livello 2). Sulle rampe la spinta di Apollo segue il piano del fondo (`apollo.gd`): il furgone è un blocco rigido che non s'inclina e in salita si piantava col muso; in piano nulla cambia.
- **Ponte ferroviario rifatto**: prima l'impalcato correva quasi parallelo alla strada (direzione stimata) e finiva a metà trincea, sospeso. Ora la ferrovia attraversa con 15° di obliquità, l'impalcato (14 m, con travi sotto) poggia sul prato oltre i due muri e il binario prosegue al piano verso ovest con massicciata, traversine e linea aerea; si ferma prima di strade ed edifici. La direzione resta una stima: nei dati OSM la ferrovia non c'è.
- **Nessuna scritta nel mondo**: tolte le targhe stradali di Volpiano, le scritte «Via Pasubio», «Via Trieste» e «SP3» sull'asfalto e i graffiti sui muri del sottopasso.
- **Cielo notturno nella missione di Natale** (`sky.gdshader`, parametro `night`): prima era il cielo del giorno scurito. Ora blu notte con stelle fisse di colori diversi, Via Lattea appena visibile, luna piena con mari e alone (bassa sull'orizzonte, sullo stesso azimut della luce lunare, così si vede anche dalla camera di guida), nuvole rade e scure, Alpi in ombra, bagliore caldo della città all'orizzonte e nessun disco del sole. Luce lunare più bassa (30°). `christmas_capture.gd` ha due viste del cielo.
- **Luci posteriori di Apollo**: la retromarcia si accende solo quando il furgone arretra davvero (prima bastava il comando indietro, anche frenando in marcia avanti); il settore rosso alto dei fanali è luce di posizione accesa con i fari e più intensa in frenata (`tail_material`); il terzo stop resta solo per la frenata. Test: `tests/apollo_lights_test.gd`.
- **Frecce della missione di Natale come nelle altre**: prima comparivano solo i 65 m successivi fino al prossimo pacco, e le altre spuntavano man mano. Ora si vede subito tutta l'andata e, raggiunta la metà del giro, tutto il ritorno (le due metà si incrociano in centro e non vengono mostrate insieme).
- **Fine della missione di Natale al cancello**: per concludere bisognava passare entro 1,3 m dal punto guida sulla mezzeria di Via Trento; curvando stretti dal lato del cancello Apollo entrava nel cortile ma la missione restava aperta. Ora, a giro concluso e oggetti raccolti, entrare nel cortile (entro 6,5 m dal posto auto) basta e resta solo da fermarsi. Test con guida fisica da entrambi i lati: `tests/christmas_gate_test.gd` (richiede `-- --with-home`).
- **Test**: `story_test` percorre la Missione 1 con guida fisica anche in discesa e in risalita; `volpiano_test` controlla con raggi fisici quota del fondo e continuità dei muri; `town_test` verifica che non ci siano targhe; `novara_capture` ha viste in fondo alla trincea.

## 5 dicembre 2026 — Livelli grafici del computer e texture fotografiche

- **Qualità grafica: Bassa, Media, Alta, Ultra** (`scripts/utilities/graphics_levels.gd`). Il selettore è in Impostazioni → «Qualità grafica, schermo e risoluzione», solo sul computer, e sostituisce l'interruttore «Grafica avanzata» (convertito: attivo → Alta, spento → Media). Ogni livello regola ombre del sole, antialiasing, SSAO/SSIL, glow, riflessi del cielo e ottave di rumore degli shader (parametro globale `apollo_detail` in `project.godot`). Alta coincide con la grafica precedente. «Ombre del sole» resta separato; Android invariato.
- **Texture fotografiche CC0** (Poly Haven, 2K) per asfalto, intonaco, prato, pavimentazione e coppi, da Media in su, solo con Forward+ (`assets/textures/pc/`, `assets/shaders/photo.gdshaderinc`, `Materials.PHOTOS`). Proiezione nel mondo in scala reale; la tinta procedurale resta (la foto entra in modo relativo). Filtro anisotropico 16×. Escluse dall'export Android. Crediti in `ASSET_CREDITS.md`.
- **Ultra**: illuminazione globale SDFGI (con il cielo reso più neutro solo per la GI, spenta nelle scene notturne), nebbia volumetrica leggera, riflessi SSR, bloom più ampio, fari e retromarcia di Apollo e Gino con ombre, sonda di riflessione nella vetrina, seconda lettura delle foto contro la ripetizione. I veicoli sono dinamici per la GI. Il faro di Apollo è spostato 11 cm avanti, fuori dal modello.
- **Costo** su RTX 4080, Volpiano 1080p: Bassa 2,5 ms, Media 3,0, Alta 3,9–4,1 (prima 3,8), Ultra 8,8–9,2 ms. Tabelle a 1080p e 1440p in `PERFORMANCE.md`.
- **Test**: nuovo `tests/graphics_levels_test.gd` (32 controlli, Vulkan e OpenGL). Aggiornati `mobile_profile_test`, `display_options_test`; opzioni `--graphics`, `--no-photos`, `--size` in `realism_capture.gd` e `performance_capture.gd`. Superati anche `phase6`, `smoke`, `fps_counter`, `adaptive_resolution`, `gino_lights`, `gino_model`, `vehicle_detail`, `christmas`, `realism`, `town`, `volpiano`.

## 4 dicembre 2026 — Prestazioni su Android, contatore FPS, schermo intero e upscaling

- **Profilo mobile** (`scripts/utilities/quality.gd`): su Android un solo livello grafico leggero. 3D a 900 px di lato corto, 60 FPS al massimo, una sola cascata d'ombra entro 60 m, niente glow; arredi e cordoli della città divisi in blocchi da 240 m (così Godot li scarta fuori campo), parti fisse di Apollo e Gino fuse in una mesh per materiale (469 → 97 e 441 → 104 parti) e shader procedurali più leggeri solo con OpenGL. Misure e limiti in `PERFORMANCE.md`: nessuna misura sul dispositivo. Test: `tests/mobile_profile_test.gd`.
- **Contatore FPS** (`scripts/ui/fps_counter.gd`): Impostazioni → «Contatore FPS», spento di default (`show_fps`). Mostra FPS, tempo medio e fotogramma più lento negli ultimi 0,5 s, sopra HUD e menu, anche in pausa. Test: `tests/fps_counter_test.gd`.
- **Schermo, risoluzione e upscaling** (`scripts/utilities/display_options.gd`): nuova pagina delle impostazioni con *Schermo intero* (solo computer), *Risoluzione* (lato corto del 3D: 540p–2160p o Nativa; in finestra imposta anche la finestra, su Android sostituisce la risoluzione automatica da 900p) e *Upscaling* (Bilineare, FSR 1.0, FSR 2.2; solo con Vulkan/Direct3D 12: con OpenGL resta il bilineare). DLSS non è disponibile in Godot 4.7. Chiavi salvate `fullscreen`, `resolution`, `upscaler`, validate come interi. Test: `tests/display_options_test.gd` e `tests/display_window_test.gd` (finestra reale).
- **Risoluzione adattiva** (`scripts/utilities/adaptive_resolution.gd`, chiave `adaptive`, accesa di partenza solo su dispositivi mobili): se gli FPS restano bassi il 3D scende di livello (−15% ciascuno, fino al 45% dello schermo), poi prova a risalire con attesa crescente; si ferma da sola se abbassare la risoluzione non fa guadagnare FPS (CPU). Il contatore FPS mostra «3D 650p» quando il 3D è ridotto. Test: `tests/adaptive_resolution_test.gd`; prova in tempo reale con carico simulato descritta in `PERFORMANCE.md`, nessuna prova su dispositivo.
- La pagina delle impostazioni costruiva la griglia di focus con indici fissi: su Android «Aiuto con Gino» compariva due volte. Ora la griglia si costruisce dagli interruttori creati.

## 4 dicembre 2026 — Revisione e restyling dei menu

- **Sfondo e scheda dei menu**: nascosti automaticamente i pannelli HUD di guida (`0 km/h`, tappe, dialoghi, `Pausa`) dietro i menu sfocati e ripristinati alla chiusura dell'overlay; affinati velatura calda dello shader `menu_backdrop.gdshader`, ombreggiatura, margini e filetto divisorio dorato sotto le intestazioni.
- **Menu principale e Pausa**: missioni organizzate in griglia 2×2 allineata al pixel, `Guida libera` in evidenza, righe dedicate per `Il nostro album` / `Apollo da vicino` (vetrina 3D del Ducato nuovamente raggiungibile) e `Impostazioni` / `Esci`. Stato di **Pausa** distinto con titolo e attività in corso; suggerimenti comandi dinamici (tastiera, controller o touch).
- **Navigazione nei sottomenu**: `Esc` (`pause`) e `B` del controller (`ui_cancel`) chiudono `Album`, `Impostazioni` (salvando) e `Apollo da vicino` tornando al menu senza perdere la partita in pausa (`resume_ok`). `resume_game()` chiude sempre eventuale vetrina aperta.
- **Il nostro album**: riepilogo in schede affiancate per *Missione 1* (stelle e medaglia) e *Missione 2* (stelle e miglior tempo con Gino) più griglia a 2 colonne per i 6 traguardi.
- **Impostazioni, Vetrina, Intro e Caricamento**: manopole circolari dorate sugli slider e valori allineati a destra; interruttori `CheckButton` illuminati quando attivi; selettore `‹ Aiuto con Gino ›` distinto da `Salva e torna` in arancio primario; vista attiva evidenziata in `Apollo da vicino`; restyling coordinato per `LoadingScreen` e per il pulsante `Salta intro ›`.

## 3 dicembre 2026 — Guida libera: colonna sonora dedicata

- La guida libera (**Esplora Volpiano**) usa `assets/audio/songs/FreeRoaming Theme.mp3` (2:57,92, stereo 48 kHz) come sottofondo, al posto del brano della Missione 1 che prima ereditava. Costante `Audio.FREE_ROAM_MUSIC_PATH`, scelta in `main.gd` come per le missioni. Ciclo continuo, dissolvenza e cursore **Impostazioni > Musica** invariati; menu e pausa restano sul tema di avvio, e la guida libera non ha epilogo.
- `tests/music_test.gd` verifica il brano, il loop e la ripresa dopo la pausa anche per la guida libera; `tests/music_data_test.py` decodifica il nuovo MP3. Aggiornato `assets/audio/CREDITS.md`. Il file `.mp3.import` generato da Godot va versionato insieme all'MP3, come per gli altri brani.

## 3 dicembre 2026 — Guida libera: strade libere dagli edifici

Le impronte OSM e la carreggiata convenzionale (6–7 m) non coincidono: nella guida libera 574 edifici su 3252 coprivano l'asfalto disegnato (alcuni lo nascondevano del tutto, come lungo Via Carlo Alberto) e in 27 strade i muri lasciavano meno di 4 m fra loro, a volte poco più di uno, mentre Apollo è largo 2,05 m. Misure sul gioco reale con raggi perpendicolari dall'asse di 24.804 punti stradali: **1888 punti con il muro dentro l'asfalto e 357 passaggi sotto i 4,8 m** prima, **0 e 0** dopo.

- Solo in guida libera, ogni carreggiata (non sentieri né tracce) ha un corridoio libero di mezza larghezza più 0,5 m, e comunque di almeno 2,5 m per lato (muro-muro almeno 5 m). Le impronte vengono ritagliate sul corridoio come già avveniva per Via Trieste: pareti, tetti, facciate, arredi e collisioni seguono la nuova sagoma; i dati OSM non cambiano. Frammenti sotto 1 m di spessore o 2 m² spariscono.
- 677 edifici ritagliati, nessuno eliminato. Chiesa, municipio, scuola e gli edifici di Piazza Madonna conservano l'impronta originale perché i loro modelli sono costruiti su di essa; restano loro eventuali sporgenze minime sulla strada.
- Costo di caricamento: circa 70 ms (`world.free_road_stats`). Missioni e percorsi guidati non cambiano; `wash_route_clearance_test` e `race_clearance_test` invariati.
- Nuovi `tests/free_roam_clearance_test.gd` (campionamento con raggi sulla fisica reale) e `tests/free_roam_clearance_capture.gd` (viste prima/dopo in `build/verifica/guida-libera/`). Superati anche `free_roam_test`, `town_test`, `volpiano_test`, `smoke_test` e `tests/map_test.py`.

## 2 dicembre 2026 — Fiorino di Gino: grafica al livello di Apollo

Confronto fra le catture di studio e in gioco (`tests/gino_capture.gd`, `build/verifica/consegne-*.png`): rispetto ad Apollo mancavano materiali evoluti, ruote credibili e vetri che lasciassero vedere l'interno.

- **Vernice** (`fiorino_paint.gdshader`, nuovo): strato trasparente lucido come Apollo, buccia d'arancia e scaglie visibili solo da vicino, schiaritura sul tetto, polvere sulle superfici orizzontali, fango e schizzi in basso, rosso più profondo. Lo sportello carburante e le nervature del tetto, prima bianchi per un colore dei vertici mancante, ora sono rossi.
- **Plastiche e gomma**: guarnizioni, paraurti e specchietti con lo shader granuloso delle plastiche di Apollo; pneumatici con il suo shader del battistrada.
- **Ruote**: cerchio in lamiera stampata con canale, piatto con cinque fori di aerazione, calotta e dadi esagonali, valvola, disco e pinza del freno (le barrette nere piatte sono sparite); cerchio in acciaio verniciato, non più uno specchio azzurro del cielo.
- **Passaruota**: macchia scura con fodera più chiara e bordo svasato a sezione arrotondata che segue l'arco. Quello posteriore stava dietro la fiancata della cassa (più larga della cabina) e non si vedeva: ora è appoggiato sulla cassa; paraspruzzi dietro le ruote posteriori.
- **Cabina vuota**: il blocco pieno rosso sotto i vetri è stato sostituito da un tetto sottile, montanti e pavimento e pareti interne scure. I vetri (come quelli di Apollo) lasciano vedere sedili, plancia e **Gino alla guida**; il montante A è una fascia verniciata unica. Vetri di cassa e portellone fumé quasi opachi. Luce targa.
- **Figura di Gino** (`scripts/characters/gino_figure.gd`, nuova): al posto del passeggero di Apollo rimpicciolito, un personaggio dedicato con capelli ricci scuri, baffi, sopracciglia, occhi, naso, guance e sorriso (niente occhiali), camicia rossa con maniche rimboccate e colletto, grembiule beige con bretelle e taschino, pantaloni scuri, scarpe e mani sul volante. Proporzioni raccolte per la cabina bassa, a scala reale (prima era un modello ridotto a 0,36). La testa segue lo sterzo.
- Test nuovo `tests/gino_model_test.gd` (12 controlli); `gino_lights_test`, `delivery_test`, `delivery_logic_test` e `race_clearance_test` superati. In gioco il Fiorino resta visibile da lontano come prima (rosso, cassette sul tetto): il dettaglio si nota da vicino, nelle inquadrature laterali e agli arrivi.

## 2 dicembre 2026 — Luce di retromarcia di Apollo

- Andando in retromarcia (comando indietro premuto o furgone che arretra) si accende la luce bianca nel fanale posteriore, una lente per lato nel settore basso della zona trasparente, e due fasci illuminano la strada dietro al furgone. Da fermo, in marcia avanti e durante le sequenze (veicolo non attivo) restano spente; fari e stop non cambiano.
- Anche il Fiorino di Gino: i due riquadri «Retromarcia» dei fanali sono diventati lenti luminose con due fasci a terra (accesi con velocità negativa passata a `animate()`, spenti da `reset_visual()`). Gli stop non si accendono più mentre arretra a velocità costante: la frenata ora si misura sul modulo della velocità. L'IA di Gino non va mai indietro (segue il percorso solo in avanti), quindi in partita la luce resta spenta finché non gli verrà affidata una manovra in retro; verificata con `tests/gino_lights_test.gd` e `tests/gino_capture.gd` (`gino-notte-retro-*.png`).
- `ApolloVisual.animate()` accetta un sesto parametro `reversing` (facoltativo, quindi studio e test esistenti non cambiano). `vehicle_detail_test` ha cinque controlli nuovi; `vehicle_capture` salva `apollo-realistico-notte-retro-*.png`.

## 2 dicembre 2026 — Revisione grafica: più realismo e più dettaglio

Verifica con catture reali Forward+/Vulkan (`tests/realism_capture.gd`, viste in `build/verifica/realismo/`: `base-*` prima, `v13-*` dopo) e interventi su materiali, luce e dettagli. Tutto resta procedurale (nessuna texture esterna) e solo visivo: nessuna collisione o regola di gioco cambiata. Backup dei file sostituiti in `build/backup/realismo-20261202/`.

**Problemi trovati**: prato verde uniforme e piatto; crepe dell'asfalto come serpenti neri spessi; intonaci puliti e quasi bianchi sulle facciate più chiare (ACES bruciava le alte luci); marciapiedi senza sporco; chiome degli alberi a sfere sfaccettate e ciuffi d'erba a coni; tetti piani senza dettaglio; due asfalti di tono diverso che disegnavano un cerchio di raccordo ai nodi stradali; segnaletica perfetta.

- **Prato** (`ground.gdshader`): macchie di colore a tre scale, zone secche e di terra battuta, fili d'erba a grana fine vicino alla camera, trifoglio, margherite minuscole, micro-rilievo; campi con solchi e capezzagne. Le siepi di confine usano coordinate verticali.
- **Ciuffi d'erba veri** (`Meshes.tuft`): nove fili rastremati e incurvati con vento, al posto dei coni. Seconda passata, più fitta, solo lungo strade di dettaglio e tragitto; blocchi da 80 m con distanza di visibilità 150 m. Fiori con stelo e corolla piccola, fioriture sui cespugli come tanti fiorellini.
- **Alberi**: chiome con contorno sfrangiato, ammassi di foglie in luce/ombra, normali arrotondate e luce in controluce (`foliage.gdshader`); cinque chiome per pianta con rami, pioppo oltre al cipresso, tronchi con corteccia (`bark.gdshader`).
- **Asfalto** (`asphalt.gdshader`): inerti a due scale, rappezzi morbidi, polvere, macchie d'olio, pelle di coccodrillo solo nelle zone ammalorate e sigillature di bitume di larghezza fisica costante (prima erano chiazze). Tinta unica per tutte le strade.
- **Usura sovrapposta** (`road_wear.gdshader`, `UsuraStrada`): tracce delle ruote, rappezzi di scavo trasversali e lungo la corsia, tombini in ghisa e caditoie, su quad semitrasparenti appena sopra l'asfalto; deterministica dall'id della strada, nessuna collisione. Segnaletica orizzontale e strisce pedonali consumate (`road_paint.gdshader`).
- **Facciate** (`building.gdshader`): ridipinture a zone, frattazzo a rilievo, colature sotto i marcapiani, umidità di risalita con efflorescenze, schizzi alla base, lacune d'intonaco che lasciano vedere il laterizio nelle zone vecchie.
- **Pavimentazioni** (`paving.gdshader`): lastre con tono e usura propri, fughe con muschio ed erbe, umido e polvere a chiazze, gomme masticate. **Tetti** (`roof.gdshader`): file sfalsate, tegole rifatte e vecchie, licheni, colature; i terrazzi piani ora hanno pianelle e sporco. Antenne TV e parabole sui colmi vicino al percorso.
- **Cielo e luce**: nuvole con lato in ombra e bordo luminoso, cirri, foschia e bagliore del sole; tonemapper AgX con contrasto e saturazione ritoccati; luce solare 1,45, ambiente dal cielo; nebbia e colore sotto l'orizzonte coincidono. Cambiano solo gli ambienti con `realistic` (Volpiano e missioni); il circuito resta in stile cartoon.
- Nuovi controlli: `tests/realism_test.gd` (struttura e determinismo) e `tests/realism_capture.gd` (inquadrature mirate: asfalto, erba, albero, tetti). `tests/town_test.gd` aggiornato per i ciuffi in blocchi.

**Verifiche**: `realism_test` (nuovo), `town_test`, `volpiano_test`, `smoke_test`, `wash_test`, `christmas_test`, `delivery_test`, `story_test`, `parks_test`, `phase6_test`, `race_clearance_test`, `wash_route_clearance_test`, `home_departure_test`, `touch_test` e `dialogue_layout_test` superati; catture reali di città, consegne, scuola e Natale senza errori di shader. `trento_reference_test` continua a fallire su un solo controllo («Rifinitura fotografica conserva impronte, nodi e rotta OSM»): fallisce identico sulla copia con i file precedenti a questa revisione, quindi dipende dalle modifiche ai dati/mondo già presenti nell'albero di lavoro, non dalla grafica. **Costo**: Volpiano a 1080p su RTX 4080, due serie A/B alternate, 5,7–5,8 ms → 6,1–6,2 ms per frame (circa +6%, 171–176 → 162–163 FPS); la differenza resta più piccola della variazione del circuito (non modificato) tra serie. Dettagli in `PERFORMANCE.md`.

## 1 dicembre 2026 — Rifinitura Missione 1 (Missione Scuola)

- Raccolta monete e banconote più affidabile in curva (zig-zag dolce con controllo `clear_roadside` e raggio 2,9 m): recuperabile il 100% del portafoglio anche con partenza da casa (`--with-home`).
- Istruzioni di guida: retromarcia dal cortile adattata a tastiera/controller/touch (`Controls.reverse_hint()`); ultimo segmento con freccia direzionale, distanza in metri ed ellissi tipografica.
- Dialoghi e HUD: avviso `arrival` prioritario rispetto alla coda di `say()`; errori di salvataggio non più sovrascritti durante la guida; cliccare *Missione 1* dalla pausa non ricarica l'intera mappa; rimosso `!!` in `ending_lose`.
- Schermata finale allineata a Missione 2 e 3: pulsante diretto per *Missione 2 - Le consegne di Gino*, record stelle, totale casse e indicazione di nuovi traguardi/medaglie.
- Accessibilità: *Movimenti ridotti* applicato anche ai passanti e alle casse sfondate.
- Aggiornati `STORY_NOTES.md` e i test automatici (`story_test.gd`, `story_arrival_test.gd`, `touch_test.gd`).

## 1 dicembre 2026 — Revisione dello Speciale Natale

- Il regalo per Apollo compare nel finale: Babbo Natale annuncia «quattro gomme nuove, con tanto di fiocco» e un'inquadratura 3D mostra lui e la pila di gomme. Le gomme si posano accanto a lui nel primo punto libero da muri, cancello e furgone; la vista resta sul regalo nella schermata finale, con il pannello di lato.
- Babbo Natale ricompare in giardino quando Apollo, al ritorno, è a 60 m da casa (prima appariva solo dopo la sosta). Con entrambe le partenze resta a 3,8 m dalla strada.
- Schermata finale: avviso se il salvataggio non riesce e annuncio del traguardo «Aiutante di Babbo Natale» (solo la prima volta), come nelle altre missioni.
- A metà giro il nonno dice «siamo a metà» invece di «abbiamo quasi finito»; tolto il doppio «Evviva» nel finale; apostrofi e puntini uniformati agli altri dialoghi.

## 1 dicembre 2026 — Revisione dell'autolavaggio di Apollo

- Introduzione: l'immagine con sapone, spugna, secchio e asciugamano ora accompagna la battuta in cui la nipotina li elenca, non quella in cui il nonno dice che sono spariti.
- Schermata finale: la battuta usa il nome del profilo e «Hai sbloccato l'adesivo» compare solo la prima volta; rigiocando si legge che l'adesivo è già nell'album.
- Battute: «nonna angela» sostituito dal segnaposto della nonna; tolte le ripetizioni «Oh no!» e «Abbiamo tutto!»; «ci manca solo una cosa» dopo il secchio; corretti «c'è», «chissà», «Apollo», «mangiare» e la punteggiatura.
- `wash_test` aggiornato alle cutscene illustrate del 30 novembre (quattro immagini nell'introduzione, tre nell'epilogo): falliva già prima di questa revisione.

## 1 dicembre 2026 — Revisione delle consegne di Gino

- Finale: la nipotina scopre Apollo sporco di pomodoro («una cassetta si è rotta sul tetto») e annuncia «Prossima missione: laviamo Apollo!». Prima la battuta era del nonno ma rivolta al nonno, e parlava di una cassetta dimenticata anche quando era stata consegnata.
- Gino non dice più «la cassetta è davanti a noi» (è dietro di lui): ora «davanti a voi».
- Il limite per la terza stella si fissa alla partenza; attivare la guida tranquilla in pausa durante il giro non lo allarga più.
- Record di tempo separati per livello di aiuto e guida tranquilla; il record assoluto resta nel salvataggio per compatibilità.
- Risultati: «1 stella» al singolare e tempi con la virgola (95,3 s).
- Battute dell'introduzione e della scia riallineate alle immagini e agli eventi; corretti refusi e maiuscole («Apollo», «Gino», «così», «riusciamo», «però», «davanti»).
- La partenza lanciata resta spiegata nel pannello del conto alla rovescia; `delivery_test` controlla lì il tasto mostrato.

## 1 dicembre 2026 — Revisione della Missione Scuola

- Il finale «fino all'ultimo centesimo» e il traguardo «Nemmeno un centesimo perso» richiedono ora tutto il denaro (prima bastava il 95%). Il test di guida verifica che restando sulla strada si recuperi tutto.
- Epilogo riordinato: arrivo, risultato del portafoglio, saluto alla nipotina, poi le gatte. Prima la nipotina parlava dopo essere entrata a scuola.
- La medaglia Compagni di viaggio viene assegnata all'arrivo, anche tornando al menu durante l'epilogo.
- Titoli delle cutscene con i segnaposto della famiglia: nella versione pubblica non compare più «Ludo». Lo stesso per una battuta di Natale e una del lavaggio.
- Nome di chi parla sempre con l'iniziale maiuscola («Le gatte»); evitato «a le gatte» nel finale parziale.
- Durante la guida ogni battuta resta leggibile almeno 3 secondi; le successive aspettano il proprio turno.
- Album: il totale dei traguardi deriva dall'elenco (6), non più fisso a 5.
- Corretti refusi nelle battute (cinture, più, qualità, «L'ho», «Su, salite,») e aggiornati test e documenti rimasti al semaforo e al Parcheggio Perfetto.

## 27 novembre 2026 — Comandi e dialoghi Android

- Ingranditi comandi e aree tattili, centrati i testi e aumentate le dimensioni dei pulsanti nelle cutscene.
- Durante la guida **Nascondi comandi / Mostra comandi** nasconde e ripristina i pulsanti, rilasciando quelli premuti. Nelle cutscene **Nascondi testo / Mostra testo** libera l'immagine senza far avanzare la battuta.

## 27 novembre 2026 — Finale delle consegne di Gino

- Due immagini per il finale: Gino, il nonno e Ludovica condividono una mela; Apollo è sporco di pomodoro e il nonno propone di lavarlo nella prossima missione.
- Dialoghi con avanzamento manuale per entrambi gli esiti; risultati e musica del menu dopo l'ultima battuta. Stelle e traguardi salvati già all'arrivo.
- Illustrazioni generate con lo strumento integrato `image_gen` usando come riferimento gli asset del gioco; controlli su dati, dialoghi e risultati in `tests/cutscene_data_test.py` e `tests/cutscene_test.gd`.

## 21 novembre 2026 - Brani generati dall'utente

- Sostituiti i sottofondi procedurali con i quattro MP3 originali in `assets/audio/songs/`, senza modificare i file audio.
- Brano di avvio per menu, pausa e risultati; prima missione per Scuola e Parcheggio Perfetto; seconda missione per Gino; alternativa per guida libera e parchi. Le scene narrative mantengono la musica della missione.
- Conservati loop, dissolvenze anche in pausa e volume indipendente dagli effetti; aggiornati controlli e crediti. I precedenti Ogg e MIDI restano nell'archivio non attivo.

## 21 novembre 2026 — Valzer brillante e menu arcade

- La guida usa «Valzer delle campanelle»: 128 battute in 3/4 a 172 BPM, circa 2:14 di pianoforte con accenti di valzer, salti ampi e note acute ripetute. Composizione originale ispirata al carattere virtuosistico della Campanella e del Mephisto Waltz.
- Menu, pausa e risultati usano «Apollo Arcade»: 64 battute in 4/4 a 132 BPM, circa 1:56 di melodia chiptune, arpeggi, basso triangolare e percussioni sintetiche. Entrambi generati offline, senza campioni esterni.
- Passaggio automatico fra i temi con dissolvenza di 0,45 secondi, funzionante anche in pausa; volume Musica e mute condivisi, indipendenti dagli effetti. Il precedente notturno resta negli asset come alternativa non attiva.
- Aggiunti Ogg, MIDI, partiture degli eventi, anteprime di 24 secondi e generatore riproducibile `tools/generate_soundtrack.py`. Verificati audio, loop, menu/guida/pausa/ripresa/risultati e impostazioni.

## 21 novembre 2026 — Notturno originale per pianoforte

- Sostituito il sottofondo di otto secondi con «Notturno per Apollo»: 64 battute e circa 2:50 di pianoforte romantico, melodia cantabile, arpeggi e rubato, ispirato al linguaggio di Rachmaninov e Liszt.
- Composizione e sintesi procedurali offline; Ogg stereo in streaming, code sonore raccordate fra fine e inizio. Volume controllato dal cursore Musica, indipendente dagli effetti; riproduzione attiva anche nei menu e in pausa.
- Inclusi MIDI modificabile, note e provenienza, generatore riproducibile e controlli su integrità audio, raccordo, volume e integrazione. Anteprima WAV in `build/verifica/notturno-apollo-anteprima.wav`.

## 21 novembre 2026 — Piazza Madonna dalle fotografie

- Ricostruiti santuario e campanile sull'impronta OSM: portico a tre archi, cimasa curva, nicchie, coppi, quattro quadranti, campane e cupola verde.
- Piazza in autobloccanti con fasce chiare, alberi verdi e porpora, aiuole, lampioni, dissuasori e stalli; due palazzi con balconi continui, ringhiere e tende verdi.
- Area giochi sul perimetro mappato, con recinto in legno, castello rosso/arancio, ponte, scivolo, tubo e altalena. Visibile sia nella gita sia esplorando la città.
- Conservati dati OSM, avvicinamento, ricerca della stella e ricompense. Catture riproducibili in `tests/madonna_capture.gd`; verifiche su città, parchi e catalogo.

## 21 novembre 2026 — Scuola ricostruita dalle fotografie

- Rifatto il modello del plesso di Via Trieste: portico e pilastri, mattoni a vista, vetrate con grate, finestre alte a nastro e falde metalliche aggraffate sull'impronta esistente.
- Piazzale con recinzione a onde, pannelli verde lime traforati, insegna curva «BENVENUTI», rampa, murale e stallo accessibile. Rimosso l'arcobaleno sospeso; esclusi gli arredi e la vegetazione automatici davanti all'ingresso.
- Aggiornate entrambe le cutscene dell'epilogo alle foto della scuola, mantenendo personaggi, furgone, gatte e dialoghi. Prompt e cronologia conservati; precedenti immagini salvate in locale.
- Controlli sulla geometria e sul piazzale in `tests/town_test.gd`; viste dell'ingresso e del portico in `tests/school_capture.gd`, anche in OpenGL.

## 21 novembre 2026 — Saluto a Ludo e passaggio alle gatte

- Epilogo della Missione Scuola illustrato in due immagini: il nonno saluta Ludo al cancello, poi le due gatte salgono su Apollo dalla portiera passeggero per tornare a casa.
- Tre nuove battute dopo il risultato del portafoglio, presenti con tutti gli esiti; avanzamento con **Avanti** e ricompensa dopo l'ultima battuta. Contatore immagini adattato alla lunghezza della cutscene.
- Illustrazioni create con `image_gen`, coerenti con personaggi e gatte esistenti; prompt e risoluzioni native in `assets/cutscenes/GENERATION.json`. Verifiche dati, tre esiti e catture con i test cutscene.

## 14 novembre 2026 — Consegne di Gino: fisica e grafica

- **Gino a terra:** era posizionato 23 cm sopra l'asfalto (quota fissa +0,15 m). Ora un raggio verso il basso lo appoggia sul terreno come Apollo (gomme 2 cm sopra il collider). Tutto il percorso del livello (strisce turbo, cassette, cerchi dei clienti) è alla quota dell'asfalto visibile invece che 7–14 cm sopra.
- **Niente scatti in curva:** Gino seguiva la polilinea spigolosa e nella curva a 116° dei 190 m saltava di lato di 2 m in un frame. Ora asse e direzione sono levigati (`race_track.gd`: `smooth_position`, `smooth_direction`, `lane_point`).
- **Niente compenetrazione:** il contatto usava 4,2 × 1,75 m invece delle misure reali (4,68 × 1,82 m) e Apollo poteva entrare dentro Gino fino al prossimo urto. Ora il contatto è calcolato nel sistema di Gino e i due furgoni vengono separati a ogni frame; chi tampona rallenta alla velocità dell'altro.
- **Gino più vivo:** ruote anteriori che sterzano in curva, luci di stop in frenata, sobbalzo con le cassette sul tetto che saltano quando prende una buca (attenuato con «Movimenti ridotti»).
- **Scenografia:** buca visibile sull'asfalto per ogni cassetta che cade, nuvoletta di polvere all'atterraggio, clienti con bancarella e tendone a strisce nel colore della frutta, cerchio con fondo colorato che pulsa e scritta «Consegna qui, piano!» quando a bordo c'è la frutta giusta.
- Test: nuovi controlli in `tests/delivery_test.gd` (gomme sull'asfalto, passaggio in curva, sterzo, sovrapposizione massima, buche); catture ravvicinate in `tests/delivery_capture.gd`.

## 14 novembre 2026 — Supporto al controller

- Grilletto destro accelera e sinistro fa retromarcia (analogici; A e B restano); stick destro su/giù regola la distanza della camera. Sterzo analogico con zona morta 0,18 già presente.
- I suggerimenti a schermo (barra in basso, menu, «tieni premuto…» del conto alla rovescia, «fermati con…») cambiano tra tastiera e controller in base all'ultimo dispositivo usato (`Controls.note_event`).
- Vibrazione su turbo, urti, cassette raccolte e consegne, disattivata con «Movimenti ridotti» (`Controls.rumble`).
- Il pulsante «Pausa» a schermo non prende più il focus, così A (accelera) non lo preme per errore.
- Test: `tests/controller_test.gd` (eventi simulati, 30 controlli, compresa una guida con grilletto e stick).

## 14 novembre 2026 — Il livello 2 diventa «Le consegne di Gino»

- La gara contro Gino è sostituita da un livello cooperativo: Gino fa strada sul Fiorino (resta 22–34 m davanti e aspetta se Apollo resta indietro) e sulle buche perde dal tetto cinque cassette di frutta (arance, mele, pomodori, banane, uva). Apollo le raccoglie passandoci sopra (al massimo tre, visibili sul tetto) e le consegna a cinque clienti lungo Via Trento → Corso Regina Margherita → Via Pinetti: si entra nel cerchio giallo andando piano, con la frutta giusta. Un cliente superato senza consegna «lo fa Gino»: nessuna sconfitta.
- Restano conto alla rovescia con partenza lanciata, strisce turbo, scia e urti morbidi. Rimossi oggetti da lanciare, posizioni, rivincita, schizzi sul parabrezza e il tasto E (`use_item`).
- Stelle: 1 con almeno 3 consegne, 2 con tutte, 3 con tutte entro il tempo (Più aiuto 150 s, Normale 120 s, Sfida 100 s; più largo in Guida tranquilla). «Aiuto con Gino» regola ritmo di Gino, velocità massima per consegnare (9 / 7,5 / 6 m/s) e raggio del cerchio.
- Salvataggio: `gino_results` (giri, migliori stelle e consegne, record valido solo con tutte le consegne) e traguardi **Aiutante di Gino** e **Consegna lampo** al posto di «Battuto Gino» e «Gara pulita», che vengono scartati dai vecchi salvataggi.
- Nuovi moduli: `delivery_mission.gd`, `gino_driver.gd` (al posto di `race_mission.gd` e `rival_driver.gd`), `fruit_crate.gd`, `delivery_stop.gd`; dialoghi in `data/dialogue/gino.json`; clienti e cassette generati da `tools/build_race_route.py` in `data/levels/level2_race.json` (nome del file invariato). Cutscene `level2_outro_all` / `level2_outro_some`.
- Test: `tests/delivery_logic_test.gd`, `tests/delivery_test.gd` (con giro automatico completo: 5 consegne su 5 in circa 81 s), catture `tests/delivery_capture.gd`.

## 8 novembre 2026 — Posa di Gino nella cutscene di presentazione

- Corretta `level2-01-gino.png`: Gino saluta in piedi sulla strada accanto alla portiera anteriore aperta del Fiorino. Ricostruiti parabrezza integro e cabina libera; eliminata la posa che faceva attraversare il vetro al personaggio. Volti del nonno e di Ludovica conservati.

## 8 novembre 2026 — Fiorino di Gino più fotorealistico

- `gino_fiorino.gd` rifatto con la stessa interfaccia (`wheels`, `animate`) e geometria sempre originale: vernice con clearcoat, fango e sbiadimento nei colori dei vertici, ruote tornite con battistrada e cerchi in lamiera con dadi e feritoie, passaruota con pozzetto scuro e bordo svasato.
- Fari a più strati (guscio, cornice cromata, riflettore, lente), griglia con stemma, paraurti con fendinebbia e frecce d'angolo, fanali posteriori con stop, freccia e retromarcia, targhe con fascia blu, guarnizioni di vetri e montanti, specchietti con vetro, cerniere e maniglie, protezioni laterali, marmitta e balestre.
- Cassa con spigoli raccordati e fascia crema con scritta «GINO – Frutta e verdura»; portapacchi con cassette di legno a listelli, frutta lucida di quattro varietà e cinghie. Interno visibile con volante, sedili e cruscotto.

## 8 novembre 2026 — Volto del nonno dalle nuove fotografie

- Ritoccato il volto del nonno nelle otto illustrazioni usando un riferimento frontale, di tre quarti e di profilo derivato dalle nuove foto fornite dall'utente: proporzioni del viso più naturali, naso meno caricaturale, occhi e sopracciglia meno esagerati, baffi e pizzetto grigi con parti più scure, neo sulla guancia sinistra.
- Conservati Ludovica, abiti, veicoli, ambienti e proporzioni corrette nella scena delle gatte. Prompt e cronologia delle revisioni nel manifesto degli asset; copie precedenti in `build/verifica/nonno-somiglianza-20261108/`.

## 8 novembre 2026 — Proporzioni nella scena delle gatte

- Corretta `level1-03-portafoglio.png`: nonno e Ludovica ora sono a figura intera dentro il cancello, in scala con recinzione, casa e furgone. Rimossi i busti fuori scala sopra il muretto; conservati aspetto dei personaggi, gatte e portafoglio in primo piano.

## 7 novembre 2026 — Somiglianza nelle cutscene dalle foto di famiglia

- Riviste le otto illustrazioni dei capitoli 1 e 2: Ludovica con caschetto castano, camicia, cravatta e cardigan; nonno calvo con baffi e pizzetto bianchi, neo sulla guancia e maglia verde oliva. Identità coerenti anche nelle viste attraverso i vetri.
- Nelle scene di casa sostituita la villa generica con facciata arancione, scala esterna, persiane marroni, cancello grigio con pilastri in mattoni e palme, ispirati alla foto fornita.
- Conservati stile d'animazione, azioni, veicoli e disposizione dei dialoghi. Corretto il lato del guidatore nella vista frontale della griglia. Prompt della revisione nel manifesto degli asset; originali conservati nella cartella locale di verifica.

## 7 novembre 2026 — Slideshow illustrati dei capitoli 1 e 2

- Otto immagini narrative in `assets/cutscenes/`, quattro per capitolo, generate con `image_gen`. Risoluzione nativa effettiva 1672×941; prompt e provenienza in `GENERATION.json`.
- Introduzioni sincronizzate con le battute, dissolvenza di 0,35 s, titolo di capitolo e contatore immagini. Dialoghi in basso e HUD di guida nascosto durante lo slideshow, ripristinato alla partenza. Con movimenti ridotti il cambio immagine è immediato.
- Il lettore di cutscene accetta il campo facoltativo `image`; mantiene le camere 3D per epiloghi, parcheggio e risorse mancanti. Verifica dei PNG e delle transizioni nei test delle cutscene.

## 7 novembre 2026 — Cutscene dei livelli 1 e 2 (prima versione)

- Nuovo sistema `scripts/gameplay/cutscene_player.gd`: camera 3D su "binari" (posizione e sguardo interpolati con easing), bande cinematografiche sottili, inquadrature relative a un'àncora (Apollo, Gino, griglia di partenza, scuola). Due modalità: `lines` (l'inquadratura cambia con la battuta) e `timed` (le inquadrature si susseguono da sole). Con "Movimenti ridotti" la camera resta ferma. Funziona anche a gioco in pausa.
- Dati in `data/cutscenes/level1.json` e `level2.json`; aggiungere o ritoccare un'inquadratura non richiede codice. Il formato è descritto in `CUTSCENES.md`.
- Livello 1: introduzione in 4 inquadrature (Apollo assonnato, cabina, strada davanti, cinture), epilogo in 4 (scuola dall'alto, Apollo davanti alla scuola, pull-back, cabina per le battute sul portafoglio) e finale del Parcheggio Perfetto in 2.
- Livello 2: presentazione di Gino in 7 inquadrature sincronizzate con le 7 battute e arrivo della gara in due versioni (vittoria/sconfitta) a tempo, sotto la schermata dei risultati.
- `main.gd`: rimosse le camere improvvisate (`show_race_intro`, tween dell'epilogo, `story_reveal`); `play_cutscene()`, `end_cutscene()` e `cutscene_anchors()` le sostituiscono. `show_cabin()` resta per le catture.
- Test: `tests/cutscene_data_test.py` (4 test sui dati) e `tests/cutscene_test.gd` (23 controlli); catture `tests/cutscene_capture.gd`.

## 6 novembre 2026 — Livello 2: la sfida con Gino

- Nuova gara a sprint contro Gino da Via Trento a Via Pinetti passando per Corso Regina Margherita (SP40/SP39), 1033 m, generata da `tools/build_race_route.py` in `data/levels/level2_race.json`. Menu: "Sfida con Gino".
- Moduli: `race_mission.gd` (conto alla rovescia, partenza lanciata, strisce, scia, urti, classifica), `race_track.gd`, `rival_driver.gd` (IA di Gino), `vehicle_effects.gd`, `boost_pad.gd`, `item_system.gd`, `item_pickup.gd`, `gino_fiorino.gd` (modello originale). Nuova azione `use_item` (tasto E / click stick sinistro).
- Guida: 3 strisce turbo sulle rette, mini-turbo con W negli ultimi 0,9 s del conto, scia dietro Gino, FOV più ampio, linee di velocità, scintille e motore più acuto (disattivati con "Movimenti ridotti").
- Oggetti: cassette (Apollo: forbici, multimetro, trapano, guanti isolanti, batteria) e casse di frutta (Gino: pomodoro, arancia, anguria), rigenerazione 8 s. Urti morbidi fra i due veicoli, senza fisica.
- Equilibratura: impostazione "Aiuto in gara" (Più aiuto/Normale/Sfida), adattamento dopo due sconfitte, rubber banding asimmetrico. Simulazioni in `tests/race_balance_test.gd`.
- Storia: presentazione 3D di Gino con dialoghi (`data/dialogue/race.json`), battute durante la gara, traguardi "Battuto Gino" e "Gara pulita", record di tempo e vittorie nel salvataggio (`race_results`).
- Rimosse in tutto il gioco le auto parcheggiate (`PARKED_CARS := false` in `town_style.gd`).
- Test: `tests/race_logic_test.gd`, `tests/race_test.gd`, `tests/race_balance_test.gd`; catture `tests/gino_capture.gd`, `tests/race_capture.gd`, `tests/race_story_capture.gd`.

## 3 novembre 2026 — Il plesso scolastico dalle foto

- Nuovo modulo `scripts/environment/school_building.gd`: il plesso di Via Trieste (impronta OSM 215468999) ha pareti in mattoni rossi alte 4 m, finestre a nastro con montanti chiari, ampia gronda in lamiera chiara su pilastri di cemento lungo i fronti lunghi e copertura piana chiara. Un corpo alto centrale in mattoni con finestre a nastro, un'ala verde in fondo con riquadri rossi, ingresso con arco verde, rastrelliere con pilastrini neri e piazzale d'asfalto davanti.
- Resta l'arcobaleno cartoon sopra l'ingresso. Il corpo alto è posizionato a stima sull'impronta irregolare. Catture: `tests/school_capture.gd`.

## 3 novembre 2026 — Via Trieste e scuola dalle foto

- Nuovo modulo `scripts/environment/trieste_street.gd`. Via Trieste (SP3) ha carreggiata di 7,2 m, mezzeria tratteggiata, bordi bianchi e marciapiedi in autobloccanti rosati di 1,6 m su entrambi i lati.
- Lungo la via, a rotazione: recinzioni bianche su muretto, reti metalliche verdi, siepi, cancelli con pilastri in pietra. Guard-rail lungo il fosso a ovest, rete alta sul lato del capannone. Lampioni alti con braccio, attraversamenti rialzati con fasce arancioni e cartelli blu, scritte "SP3" e "Via Trieste" sull'asfalto.
- Facciate delle case entro 24 m dalla via: toni arancio, verde, giallo e grigio, palazzine a tre piani quando l'impronta è grande.
- Scuola: piazzale in autobloccanti all'angolo con Via Fiume con aiuola e rete, auto di traverso su due file, transenne rosse e segnale scolastico. In Via Fiume auto parcheggiate sui due bordi.
- Arredi solo visivi, senza collisioni. Storia con casa: 72 controlli, 0 errori. Catture: `tests/trieste_capture.gd`.

## 3 novembre 2026 — Sottopasso di Via Novara dalle foto

- Nuovo modulo `scripts/environment/novara_underpass.gd`. Il sottopasso (way OSM 125508945) è ora una trincea di cemento: muri di contenimento solidi ai due lati (alti fino a 4,4 m, con rampe di 40 m a ogni estremo), segni dei casseri, scritte graffiti, balaustra metallica e lampioni sul ciglio da un lato, scarpata secca con steccato della ferrovia dall'altro.
- Ponte ferroviario sopra la strada: impalcato in cemento, rotaie, parapetti, pali e linea di contatto; sotto, il limite di altezza 3,60 m e il semaforo. Posizione stimata dalla vista aerea.
- Strada a due corsie (6,4 m, senza marciapiedi) con mezzeria continua, bordi bianchi e croci sull'asfalto.
- Imbocco da Via Pasubio: parcheggio in autobloccanti con strisce d'erba, auto ferme, steccato verso la ferrovia e segnali di parcheggio e divieto.
- Muri e ponte occupano il suolo per gli arredi automatici (nessun albero dentro la trincea). Storia con casa: 72 controlli, 0 errori. Catture: `tests/novara_capture.gd`.

## 3 novembre 2026 — Via Pasubio dalle foto

- Via Pasubio rimodellata da sei schermate Street View: carreggiata stretta (4,6 m invece di 6), senza marciapiedi, asfalto con crepe e scritte "Via Pasubio" a terra, cartello di divieto di fermata all'imbocco.
- Lato nord: recinzioni bianche su muretto, cancelli di ferro con pilastri in pietra e siepi. Lato sud: siepi d'edera su muretto, reti verdi, dissuasori giallo-neri. Lampioni sottili sul lato nord.
- Facciate dei 15 edifici lungo la via con profili dalle foto: fabbricati a fasce di mattoni rossi su intonaco chiaro, case salmone, palazzina gialla con inferriate verdi, casa azzurra in fondo verso Via Novara. Associazioni foto/edificio provvisorie. Nuovi stili `bands` e `barred` in `trento_reference.gd`; profili in `trento_reference.json`.
- Recinzioni e arredi sono solo visivi, senza collisioni. Storia con casa: 72 controlli, 0 errori. Catture: `tests/pasubio_capture.gd` (`build/verifica/pasubio-*.png`).

## 3 novembre 2026 — Percorso reale verso la scuola

- Il percorso della Missione Scuola segue ora il tragitto di Apollo: Via Trento, Via Pasubio fino in fondo, Via Novara a destra con il sottopasso ferroviario, poi tutta Via Trieste (SP3) fino alla scuola primaria (circa 1,25 km invece di 670 m su Via Trento/Via Brandizzo). `tools/build_story_route.py` impone le tappe Pasubio → Novara → sottopasso → Trieste e verifica l'ordine; nuovo test dati.
- `tools/import_osm.py`: le strade primarie sono percorribili e Via Trieste non è più esclusa; mappa rigenerata (compaiono anche Via Casne e Corso Europa). `tests/map_test.py` aggiornato.
- Il semaforo della storia, regola di gioco, passa all'incrocio Via Trieste / Via Fiume (nodo OSM 921141638): il mondo lo aggiunge se il nodo non ha un impianto OSM.
- Casa: il recinto del giardino si ferma a 17,6 m dal cancello; l'ultimo pilastro finiva dentro Via Pasubio e bloccava la partenza. In `local/home_departure.json` il raccordo pubblico è ora l'incrocio Via Trento / Via Pasubio.
- `tests/story_test.gd`: il tempo massimo per tratto cresce con la distanza (Via Pasubio è un unico tratto da 215 m). Storia: 70 controlli, 72 con `--with-home`, 0 errori.

## 2 novembre 2026 — Casa di Apollo, nuove foto

- Dalle nuove foto: palme a ventaglio con chioma folta e tronco fibroso, ante del cancello in ferro battuto grigio scuro, palo di legno con cavi verso la casa accanto alla recinzione, e sul fronte opposto (visto dal vicolo) finestre, porta e finestrino del timpano. Test del cancello superati (7 controlli), catture aggiornate.
- Dall'altra parte di Via Trento, davanti al cancello: vicolo di ghiaia con cancello scuro aperto, palazzo di cinque piani a sinistra (mattoni, fasce crema, balconi con ringhiera scura, cancello bianco), capannone rosso a destra con portone di assi e nastro bianco e rosso, e in fondo la casa della bambina (due piani arancioni, timpano verso la strada, annesso basso). Sostituiscono tre edifici OSM (`replace_buildings` in `local/home_departure.json`). Posizione e dimensioni stimate dalla foto.
- Introduzione della Missione Scuola ampliata da 3 a 8 battute: nonno e nipotina si chiedono se Apollo oggi sta bene e se ha voglia di partire, scherzando sul fatto che ormai è anziano. Il test della storia segue ora l'intera introduzione (58 controlli superati).

## 1 novembre 2026 — Casa di Apollo dalla foto su Via Trento

- Nuova foto dell'utente presa da Via Trento verso l'incrocio con Via Montenero. La casa torna sull'impronta OSM d'angolo, con il timpano giallo verso la strada. Il balcone lungo non sta più sul lato strada ma sul fianco arancione verso il cortile, con parapetti bianchi agli estremi, ringhiera, mensole e gerani.
- La scala esterna sale verso la strada fino a un pianerottolo, subito dietro un cancelletto pedonale fra due pilastri in mattoni. Lungo il marciapiede, in ordine: il cancelletto, il cancello carraio chiaro con la cimasa ad arco e le lance, poi la recinzione su muretto davanti al giardino con due palme e alberi.
- Tetto con falde ampie e travetti scuri, abbaino con timpano sulla falda del cortile, due comignoli, piano rialzato con zoccolo. I gradini sono a sbalzo su una soletta inclinata; la rampa ha un unico ingombro per le collisioni.
- Le ante si aprono a 92°, così restano fuori dalla scala. Apollo parte nel cortile a 7 m dal cancello, con il muso fuori dalla corsa delle ante. Il test del cancello parte dalla stessa posizione.
- Verifiche superate: cancello (7 controlli), Volpiano, città e storia, sia con i dati pubblici (49 controlli di storia) sia con `-- --with-home` (58). Catture aggiornate in `build/verifica/casa-apollo-*.png`.

## 24 ottobre 2026 — Casa e cancello di partenza

- Ricostruzione esterna dalla foto fornita dall'utente: intonaco arancione, persiane brune, balcone rialzato, scala con ringhiere, abbaino, pilastri in mattoni, recinzione e palma a ventaglio. Ante con apertura automatica e collisioni mobili.
- Partenza di esplorazione e storia dentro il cortile; reset nella stessa posizione. Collegamento privato in memoria alla Via Trento esistente, poi percorso su archi diretti OSM. Raggio ridotto per completare l'uscita prima di indicare la svolta. Parchi conservati.
- Posizione personale e civico in configurazione locale ignorata da Git. I dati pubblici OSM e i test senza configurazione personale conservano la partenza pubblica. La posizione dell'incrocio deriva dall'indicazione dell'utente; distanze e cancello restano stimati dalla foto.
- Verificati cancello chiuso/aperto con raycast, uscita fisica di Apollo, reset, viaggio completo, missione narrativa e città con partenza domestica. Anteprime riproducibili con `tests/home_capture.gd -- --with-home`.

## 24 ottobre 2026 — Primo tratto di Via Trento dalle foto dell'utente

- Usate le schermate Street View allegate come riferimento visivo per superfici, volumi e dettagli esterni. Otto profili locali separati dal catalogo OSM, con associazioni e misure dichiarate provvisorie.
- Parapetti verdi sul ponticello OSM, recinzioni e cancelli fuori dagli incroci, marciapiedi rosati, bordi bianchi, asfalto con crepe, chiusini e caditoie. Lampioni a braccio e segnali dosso/30 decorativi dalla vista di luglio 2025.
- Palazzine con tapparelle chiare e balconi continui, zoccoli in pietra, casa salmone e fabbricato rustico. Shader originali per pietra e tapparelle. Tre auto ferme con collisori sul margine della carreggiata; passaggio centrale verificato con guida fisica.
- Sei controlli dedicati, test città e percorso principale superati. Catture Vulkan e OpenGL riproducibili con `tests/trento_capture.gd`. Nessuna fotografia inclusa come texture; quota del ponte e terreno ancora semplificati.

## 24 ottobre 2026 — Via Trento completa e Volpiano più sobria

- Inclusi tutti i tratti importati di Via Trento nel diorama, con margine di 65 m. Clipping parametrico al bordo al posto dell'esclusione dei segmenti con estremi esterni; regressioni verificate con test dedicati.
- Dati di aspetto stradale separati dai permessi del grafo: Via Trieste e altre carreggiate escluse dalla rotta non diventano sentieri. Importati tipo stradale, larghezza, lato marciapiede, livelli, classificazione commerciale e copertura piana. Dati rigenerati offline dalla stessa fonte OSM.
- Palette di intonaci e coppi meno satura, ingressi rettangolari e cornici semplici. Rimossi negozi casuali, cantonali, dentelli e dissuasori sistematici; lampioni diurni senza lampadine luminose. Dettagli concentrati sul percorso e su Via Trento, volumi reali mantenuti sul resto della mappa ampliata.
- Luce, cielo, prato e nebbia più neutri a Volpiano. Atmosfera del circuito conservata. Anteprime riproducibili con `tests/graphics_capture.gd`, comprese panoramica di Via Trento e viste nella parte sud precedentemente tagliata.
- Test dati (8), città (12), percorso geografico con guida fisica, storia (49) e parchi superati. Panoramiche Street View non consultabili per assenza di un browser nella sessione; la fedeltà fotografica rimane da verificare. Nessuna immagine Google inclusa.

## 20 ottobre 2026 — Ricostruzione del posteriore X250

- Portelloni lastrati H2 separati geometricamente, con risvolti, giunti, nervature orizzontali e protezioni inferiori. Rimossi pannelli e dettagli posteriori sostituiti della base 2014, preservando fianchi, tetto e paraurti.
- Targa APOLLO da 520 × 110 mm nell'invaso della lamiera, modanatura luci targa, maniglia sagomata, stemma FIAT rosso e scritta DUCATO. Catadiottri del paraurti conservati come elementi passivi.
- Fanali verticali con zone rosse e trasparenti, due riflettori e prismi per lato; due stop laterali e terzo stop collegati alla frenata. Catture dritte, ravvicinate e in frenata, Vulkan e OpenGL. Controlli con raggi su giunto centrale, invaso targa e assenza di sovrapposizioni del fondo; test esistenti di geometria e Fase 6.

## 18 ottobre 2026 — Ricostruzione dell'anteriore X250

- Corrette le proporzioni del muso rispetto alla fotografia frontale: calandra più bassa con quattro lamelle in plastica sagomate, fascia bianca verniciata attorno all'apertura, presa inferiore sottile, emblema ridimensionato e targa da 520 × 110 mm con supporto e viti.
- Nuovo cofano con curvature e nervature leggere, prese d'aria e giunti. Aperture effettive nella lamiera per entrambe le ottiche, ricavate con clipping dei contorni; nessuna lamiera sotto i riflettori. Sede della fascia centrale aperta anche nel paraurti, eliminando sovrapposizioni e artefatti sui bordi.
- Fari più grandi con vasche profonde, maschere cromate, riflettori parabolici rivolti in avanti, flange e lampadine sotto la copertura trasparente. L'emissione interna dei riflettori segue il comando fari. Paraurti con sezioni interpolate, giunti delle tre parti, prese laterali e fendinebbia incassati; materiale meno azzurro.
- Superati 8 controlli di geometria/animazione e 29 della Fase 6. Il nuovo controllo usa raggi contro la mesh per verificare che la lamiera non occluda le sedi dei riflettori. Catture effettive Vulkan/OpenGL, compresa vista frontale e confronto a luce bassa con fari spenti/accesi. Backup in `build/backup/frontale-x250-20261018/`. Rimane una ricostruzione da fotografie, senza geometria CAD del produttore.

## 18 ottobre 2026 — Ducato più realistico

- Sostituita la precedente carrozzeria procedurale con la base *2014 Fiat Ducato* di razor24, CC BY 4.0. Scala, passo e tetto adattati a L2H2; muso del restyling rimosso e frontale X250 ricostruito con superfici continue, paraurti avvolgente, calandra, fendinebbia e tergicristalli.
- Ottiche incassate con guarnizioni, lenti trasparenti, riflettori concavi che seguono la carrozzeria, indicatori e lampadine separate. Fari, freni, rotazione delle ruote e sterzo collegati al controller esistente. Cabina della base con sedili, cruscotto e volante; occupanti conservati.
- Nuovi materiali PBR: vernice con clearcoat e sporco leggero inferiore, plastiche con grana e rugosità distinta, vetri non metallici, cerchi in metallo e battistrada che non richiede UV. Mesh adattate una sola volta e condivise dalle istanze; caricamento tramite ResourceLoader compatibile con il remapping degli export Godot.
- Vetrina con fondale neutro, illuminazione dedicata e riflessi da pannelli fotografici procedurali. Credito dell'autore e collegamento alla fonte nell'interfaccia; licenza e attribuzione incluse in `assets/vehicles/`.
- Catture dedicate con `tests/vehicle_capture.gd`. Test aggiornati per tetto curvo, pneumatico importato e fanali posteriori. Backup iniziale in `build/backup/ducato-realismo-20261018/`. Modello derivato con materiali più realistici, non una scansione o replica CAD del Ducato personale.
- Superati 66 controlli: guida (18), città (12), Fase 6 (29), geometria e animazioni (7). Catture effettive Vulkan e OpenGL esaminate, oltre alla vetrina e alla cabina; corretto l'auto-ombreggiamento del pavimento in OpenGL. Nessun nuovo benchmark FPS isolato.

## 18 ottobre 2026 — Facciate e atmosfera

- Palette più terracotta, cielo turchese più intenso, luce ambientale e solare riequilibrate, esposizione leggermente ridotta e foschia sulla distanza.
- 293 facciate decorate entro 55 m dai percorsi: portoni ad arco estrusi, pannelli, maniglie, cornici con chiavi e blocchi d'angolo, cantonali e dentelli sotto i cornicioni. Persiane alternate a finestre incorniciate per differenziare gli edifici.
- Vetrine in cinque colori, tende inclinate e insegne circolari. Corretto il criterio di scelta del colore: le vetrine verdi sono ora raggiungibili anche con la selezione degli edifici esistente. Nuovo shader opaco delle vetrate con riflessi stilizzati, variazioni di tono e tende, compatibile con Vulkan e OpenGL.
- 135 piazzali pavimentati nella mappa pubblica. Le impronte sono registrate integralmente prima della decorazione; le superfici sono visive e non aggiungono collider. Geometrie ad arco riutilizzate tramite MultiMesh: 18 gruppi e 231.954 istanze complessive.
- Ricerche delle strade vicine indicizzate su celle da 32 m, con ricerca completa per raggi maggiori di 4 m. Un controllo confronta gli esiti su 80 posizioni, compresi i confini delle celle. Superati 65 controlli complessivi (guida, città, Fase 6 e geometria/animazioni di Apollo).
- Catture di facciate, guida e Apollo con entrambi i renderer; importazione editor completata. Benchmark intermedio con due altre istanze di Godot aperte, registrato come non confrontabile. Backup in `build/backup/facciate-atmosfera-20261018/`.

## 18 ottobre 2026 — Apollo e dettaglio urbano

- Ricostruite le superfici di Apollo con normali continue: raccordi del tetto e della cabina, cofano e parabrezza curvi, fianchi inferiori rastremati con passaruota aperti, paraurti e specchietti arrotondati. Conservati Ducato X250 L2H2, quota tetto 2,524 m, passo 3,45 m, collider e due occupanti.
- Calandra con listelli e griglia, prese d'aria, fendinebbia decorativi, tergicristalli, maniglie e nervature. Due ottiche con riflettori e materiale condiviso: entrambe seguono il comando fari.
- Pneumatici torniti con spalle arrotondate e battistrada procedurale; cerchi con bordo, fori e bulloni. Rotazione delle quattro ruote e sterzo anteriore mantenuti. Passaruota raccolti in quattro mesh.
- Persiane a lamelle tramite shader, bordure in pietra con giunti e interruzioni agli incroci, 127 dissuasori verdi lungo il percorso pubblico. Bordure e paletti sono visivi e non aggiungono ostacoli fisici. 231.541 istanze cittadine in 15 MultiMesh.
- Aggiunti sei controlli su coordinate/normali, avvolgimento dei triangoli, verso del battistrada, fari e animazioni. Superati anche guida, città e Fase 6: 64 controlli complessivi. Catture di dettaglio con fari spenti/accesi, Vulkan e OpenGL senza errori di shader.
- Screening grafico 1080p su RTX 4080: 377,6 FPS mediani nel circuito e 112,5 a Volpiano. Report in `build/verifica/performance.json`; dettagli e limiti in `PERFORMANCE.md`. Backup della revisione precedente in `build/backup/modello-dettagliato-20261018/`.

## 18 ottobre 2026 — Stile ispirato al riferimento

- Cielo turchese con nuvole chiare, foschia ciano sulla distanza, sole caldo e ombre morbide; tonemapping ACES e minore bloom. Luce ambientale bilanciata per conservare il contrasto delle facciate.
- Palette terracotta, pesca e crema; muratura procedurale antialias sui colori caldi, attenuata a distanza. Marciapiedi in lastre rettangolari sfalsate, vetri azzurri, fasce tra i piani, grondaie e pluviali.
- Vetrine con cornici verdi, petrolio o rosso scuro e tende a righe sulle facciate rivolte alle strade. Dettagli raggruppati negli stessi 13 MultiMesh della città: 639 vetrine e 231.033 istanze complessive nella mappa pubblica.
- Corretto l'avvolgimento dei triangoli del circuito: asfalto e bordo pedonale ora visibili dall'alto. SSAO/SSIL attivati solo con Forward+, evitando avvisi nel ripiego OpenGL.
- Catture riproducibili tramite `tests/graphics_capture.gd`, salvataggi isolati in memoria. Verificata la resa con Vulkan e OpenGL; superati 18 controlli guida, 11 città e 29 Fase 6. Benchmark 1080p: 405,5 FPS mediani nel circuito e 94,9 a Volpiano su RTX 4080; dati e limiti in `PERFORMANCE.md`.
- Backup locale dei file precedenti in `build/backup/stile-riferimento-20261018/`. Prima revisione della direzione visiva; il livello di dettaglio dei modelli resta inferiore al riferimento.

## 17 ottobre 2026 — Rifinitura grafica

- Renderer passato a **Forward+** con ripiego automatico a OpenGL 3.3. Nuova atmosfera condivisa: cielo procedurale con nuvole, sole del mattino da est-sud-est, Alpi innevate stilizzate a nord-ovest e colline a sud, nebbia per profondità, tonemapping filmico, glow, SSAO e SSIL, ombre morbide a quattro suddivisioni.
- Shader originali senza texture per prato con fiorellini, campagna coltivata oltre il diorama, asfalto con rappezzi, marciapiedi in lastre, intonaco con ombra al piede e coppi in terracotta. Hash di rumore stabile sulle GPU, senza gradini.
- Volpiano ricostruita in poche mesh: strade con giunzioni arrotondate e mezzeria tratteggiata interrotta agli incroci, sentieri pedonali distinti, muri con colori piemontesi per edificio, tetti a padiglione sul lato lungo, falde perimetrali con terrazzo per le impronte irregolari, comignoli. Un solo collider concavo per i muri al posto dei 693 CSG.
- Facciate con persiane colorate per edificio, alcune chiuse, porte, cornici, ringhiere metalliche e vasi fioriti; alberi low-poly di tre tipi (chiome, cipressi, qualche tocco autunnale) con vento leggero; cespugli, ciuffi d'erba e fiori sparsi sul verde libero; auto cartoon colorate con vetri e fari; lampioni accesi; arcobaleno sul plesso di Via Trieste; frecce dorate a terra e colonna di luce sull'arrivo.
- Apollo con vernice lucida e trasparente, vetri riflettenti, cromature, fari e stop luminosi, sbuffi dallo scarico; volti dei personaggi più morbidi. Stelle sfaccettate luminose che fluttuano, semaforo con luci accese, giochi del parco in plastica lucida e colori vivaci.
- Interfaccia ridisegnata: pulsanti in rilievo, azione principale arancione, contorni di focus dorati, pannelli con ombra, titoli in grassetto, interruttori distinti, cursori arancioni, sfondo dei menu sfocato, scheda adattata al contenuto e vignettatura in guida. Vetrina di Apollo su pedana fra i cespugli, con ombre.
- Nuova impostazione salvata **Grafica avanzata**; campo visivo leggermente più ampio in velocità, disattivato con movimenti ridotti.
- Superate tutte le verifiche precedenti (160 controlli Godot, 15 test Python, riavvio fra processi). Benchmark 1080p su RTX 4080: 466 FPS mediani nel circuito e 156 a Volpiano, contro 355 e 123 con il renderer precedente.

## 17 ottobre 2026 — Correzione variante Apollo

- Recepita la correzione dell'utente: **passo medio e tetto alto, L2H2 / MH2**. Rialzati tetto, raccordi sopra la cabina, furgonatura e portelloni; altezza di riferimento 2,524 m e collider aggiornato. Passo 3,45 m e lunghezza 5,413 m.
- Aggiornati dati, interfaccia, riferimenti e verifiche; rigenerate ed esaminate le tre viste del modello con il renderer reale.

## 17 ottobre 2026 — Fase 6, Ducato e rifinitura locale

- Ricostruito Apollo come Fiat Ducato X250 2010 2.2 MultiJet 100 PS / 74 kW, 4HV Euro 4, **passo medio e tetto basso L2H1**, come confermato dall'utente. Proporzioni metriche, frontale, porte, ruote, cabina, collider e tre viste dedicate; fonti in `data/vehicles/REFERENCES.md`.
- Aggiunti salvataggi locali con schema controllato, file temporaneo, copia precedente, recupero da file corrotto e segnalazione degli errori. Premi, sblocco, record delle stelle e impostazioni permanenti, con test isolati dai dati reali.
- Introdotti impostazioni audio/camera, guida tranquilla, movimenti ridotti, ombre e collezione. Riorganizzato il menu per mantenere pulsanti grandi e focus navigabile.
- Aggiunti musica, motore, frenata, ambiente con uccellini, suoni UI e completamento, tutti sintetizzati; MSAA 4× e normali dei pannelli corrette.
- Superati 29 nuovi controlli e ripetute le 146 verifiche precedenti, senza errori; verificato anche il riavvio fra due processi. Catture OpenGL esaminate.
- Misurati 1920×1080 su RTX 4080: circa 355 FPS mediani nel circuito e 123 a Volpiano; screening breve, hardware minimo e controller fisico ancora da verificare. Esportazione autonoma prevista nella Fase 7.

## 17 ottobre 2026 — Fase 5, storia e missioni

- Aggiunti personaggi seduti modulari con volti, capelli, abiti, cinture diagonali/addominali e configurazione locale facoltativa di nomi e colori. Adattata la cabina per renderli visibili.
- Implementati dialoghi italiani da JSON e stati introduzione, guida, epilogo e completamento, con lettura manuale e controllo del veicolo sospeso durante le sequenze.
- Creato percorso narrativo pubblico di 669 m su 26 segmenti OSM, tre stelle facoltative, semaforo rosso/verde con sosta e parcheggio finale.
- Aggiunti epilogo con vista animata della scuola, medaglia Compagni di viaggio e sfida sbloccabile Il Parcheggio Perfetto con medaglia Pilota gentile.
- Mantenuta esplicita la versione racconto: partenza privata e sosta/ingresso reali non ancora verificati; ultima parte a piedi raccontata. Individuato avviso comunale del 2022 sui divieti scolastici di Via Trieste.
- Superati tre nuovi test dei dati e 49 controlli integrati della storia; ripetute le 94 verifiche precedenti. Catture OpenGL esaminate.

## 17 ottobre 2026 — Fase 4, prime gite nei parchi

- Aggiunti catalogo geografico offline e importatore riproducibile per i parchi, con verifica delle schede comunali e dell'estratto OSM.
- Attivate Madonna delle Grazie e San Grato con viaggio rapido e breve avvicinamento su archi stradali reali. De Gasperi, Pertini e Riviera restano da verificare per discrepanze fra pin e geometrie.
- Creato modello riutilizzabile con altalena, scivolo, dondolo, arrampicata, panchina, alberi, pavimentazione colorata e recinto con collisioni; animazioni leggere.
- Aggiunta attività “La Stella Perduta”, vista dedicata del parco, indizi, tentativi illimitati, stella 3D e adesivo “Apollo Esploratore”.
- Raccolta distinta per parco mantenuta nella partita, senza duplicati con replay o cambio ambiente. Salvataggio permanente rinviato alla Fase 6.
- Validati cinque test dei dati e 29 controlli integrati dei parchi; ricontrollati circuito, percorso cittadino e Fase 3. Catture reali OpenGL esaminate.

## 17 ottobre 2026 — Fase 3, cittadina cartoon

- Aggiunte facciate su impronte OSM con colori caldi, cornici, persiane, balconi, porte e tetti in terracotta, con falde per geometrie compatibili.
- Creati chiesa dei Santi Pietro e Paolo e municipio nelle impronte reali, con riferimenti fotografici comunali; incluso il plesso di Via Trieste incrociando impronta scolastica OSM e punto mappa dell'Istituto.
- Importati punti OSM per alberi, attraversamenti e semafori; nel diorama pubblico sono presenti 28 attraversamenti e due impianti semaforici segnaposto.
- Aggiunti arredi illustrativi: lampioni, panchine, fioriere, cestini, sette auto ferme con collisioni e 29 targhe con nomi stradali OSM.
- Raggruppati i dettagli in 32 MultiMesh; aggiunti cielo procedurale e foschia leggera per la mappa cittadina.
- Aggiunti test cittadini, controllo dei punti contro la fonte OSM e cinque catture di verifica. Nessuna missione scolastica attivata, nessun benchmark 1080p dichiarato.

## 17 ottobre 2026 — Fase 2, primo ambiente OSM

- Aggiunti importatore Python riproducibile, estratto offline con attribuzione ODbL e proiezione metrica locale.
- Generati rete stradale, bordi pedonali indicativi e volumi sulle impronte edilizie OSM.
- Aggiunti percorso esplorativo Via Trento–Via Brandizzo, punti dorati, indicatore di direzione e parcheggio.
- Menu con selezione Volpiano/circuito, reset adatto alla nuova estensione e configurazione privata facoltativa esclusa dai dati pubblici.
- Verificati indirizzo scolastico e presenza di una segnalazione sui divieti: accesso finale ancora da accertare, Via Trieste esclusa dalla navigazione.
- Aggiunti sei test Python e test Godot di percorrenza fisica dei segmenti geografici e cambio ambiente.

## 17 ottobre 2026 — Fase 1

- Inizializzato progetto Godot 4.6.1 Compatibility con scene principali modulari.
- Creato Apollo con carrozzeria bianca, cabina, specchi, porta laterale, griglia, ruote, fari, fanali e occupanti segnaposto con cinture.
- Implementati guida arcade, retro, frenata, collisioni, reset manuale e recupero automatico.
- Aggiunta telecamera con inseguimento, distanza regolabile, seconda visuale e SpringArm anticollisione.
- Creato circuito provvisorio decorato con quattro tappe e parcheggio.
- Aggiunti menu e HUD italiani, pausa, riavvio, clacson e suono tappa procedurali.
- Configurati tastiera e controller; aggiunto avvio locale con doppio clic.
- Aggiunti test integrati, cattura visiva e documenti di progetto.
- Validati 18 controlli; corretti pausa fisica, quota del collider e rilascio dei campioni audio alla chiusura.
