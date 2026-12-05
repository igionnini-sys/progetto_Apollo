# APOLLO — Missione Scuola


**Facciate e Via Trieste — 2 dicembre 2026:** finestre, porte, persiane e balconi aggiunti agli edifici lontani, con altezze e arredi più vari. La casa oltre la scuola non occupa più la carreggiata. [Dettagli e limiti](data/map/SOURCES.md#facciate-e-via-trieste).

**Volpiano più urbana — 2 dicembre 2026:** aggiunti parcheggi e superfici pavimentate mappate da OpenStreetMap, cortili stimati presso gli edifici e passaggi di servizio più stretti. Questi dettagli sono disponibili anche nella guida libera. [Fonti e limiti](data/map/SOURCES.md#superfici-e-viabilità--2-dicembre-2026).
Un piccolo viaggio, una grande avventura. Prototipo 3D offline per Windows, con un furgone bianco dettagliato, guida arcade e interfaccia italiana.

La specifica originale è `redme.txt`. Sono implementati il prototipo, la cittadina cartoon, due gite nei parchi e la **versione narrativa della Missione Scuola e la rifinitura locale della Fase 6**, su dati pubblici OpenStreetMap e fonti comunali. La Fase 2 conserva una verifica aperta sull'accesso scolastico definitivo. Lo stato aggiornato del lavoro è in [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Guida libera a Volpiano

Dal menu scegli **Guida libera - Esplora Volpiano**. Puoi guidare senza tappe, traguardi o tempo limite nell'intero rettangolo coperto dall'estratto OpenStreetMap, circa 2,35 × 2,89 km. La mappa ha comunque un confine e non rappresenta tutto il territorio comunale. Si parte dalla stessa zona di Via Trento delle altre esplorazioni. Fermandoti su una strada aggiorni il punto di recupero: premi **R** sulla tastiera o **Y** sul controller per tornare all'ultima sosta. Da pausa puoi riprendere, ricominciare o scegliere un'altra missione. Il sottofondo è `FreeRoaming Theme.mp3`, a ciclo continuo e regolabile da **Impostazioni > Musica**.

La città viene caricata all'avvio della modalità, quindi l'attesa e il carico grafico possono essere maggiori rispetto alle missioni. Le facciate lontane sono suddivise in zone e nascoste oltre una certa distanza. Fonti e limiti geografici sono in [data/map/SOURCES.md](data/map/SOURCES.md). Gli edifici vengono ritagliati lungo le carreggiate per lasciare sempre un passaggio libero di almeno 5 m fra i muri, tranne chiesa, municipio, scuola e Piazza Madonna. Test: `tests/free_roam_test.gd` e `tests/free_roam_clearance_test.gd`.

## Missione 4: Speciale Natale

Dal menu scegli **Missione 4 - Speciale Natale**. Dopo un dispetto dell'elfo Grimi, Babbo Natale atterra nel giardino di Apollo e chiede al nonno e a Ludo di ritrovare regali e polvere di stelle. Gli oggetti sono sparsi lungo tutto il giro, anche al ritorno attraverso il centro. Le frecce indicano i prossimi tratti verso l'oggetto illuminato e il pannello indica quanti pacchi e stelle mancano. Luminarie, abeti addobbati, una leggera nevicata, decorazioni su Apollo, dialoghi durante la guida e cutscene illustrate accompagnano il viaggio. Con **Movimenti ridotti** la nevicata si ferma, mentre la neve a terra resta visibile. La musica usa `Mission4.mp3` durante la missione e `Mission4_end.mp3` nell'epilogo. Tornando verso casa Babbo Natale ricompare in giardino. Fermati nel fascio di luce per restituire i regali e la polvere di stelle: come ringraziamento Babbo Natale regala ad Apollo quattro gomme nuove con il fiocco, inquadrate nell'epilogo e nella schermata finale. Il traguardo resta nell'album. Non c'è un limite di tempo.

Senza una casa configurata in `local/home_departure.json`, il ritorno usa il punto di partenza pubblico. Verifica: `--headless --fixed-fps 60 --script tests/christmas_test.gd`.

## Android: prima versione di prova

È iniziato l'adattamento Android. In orizzontale compaiono comandi multitocco semitrasparenti: frecce per lo sterzo, pedale lungo per l'acceleratore, pedale largo per il freno e R per la retromarcia; altri simboli gestiscono riposizionamento, visuale, fari e clacson. **Nascondi comandi** libera la visuale durante la guida e **Mostra comandi** li ripristina; i comandi premuti vengono rilasciati quando li si nasconde, in pausa o quando l'app perde il focus. Nelle cutscene **Nascondi testo / Mostra testo** permette di osservare l'immagine e tornare alla stessa battuta. Tastiera e controller restano disponibili sul PC. Per visualizzare la disposizione sul PC usare `-- --touch-controls` con `tests/touch_capture.gd`.

Il profilo **Android - prova** in `export_presets.cfg` include i dati di gioco e le architetture ARM e x86_64. Esclude intenzionalmente `local/`: nell'APK la partenza è pubblica e le configurazioni personali del PC non vengono incluse. Il pacchetto `build/android/apollo-debug.apk`, quando generato, è firmato con una chiave di prova locale; non è una versione per il Play Store. Le prestazioni, i comandi e la compatibilità vanno ancora verificati su telefoni reali.

La prima prova su emulatore Android 16 ha installato l'APK, ma il menu non è ancora stato verificato: al primo avvio il cambio di orientamento ha interrotto l'inizializzazione; al secondo il motore si è avviato ma il caricamento è rimasto sulla schermata iniziale durante la verifica. Il renderer software dell'emulatore ha inoltre segnalato errori di shader. Questi risultati non stabiliscono il comportamento su un telefono fisico.

Su questo PC, dopo l'installazione degli strumenti nella cartella `.tools/`, l'esportazione di prova si ripete da PowerShell con:

```powershell
& '.tools/godot_android/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --editor --import --quit
& '.tools/godot_android/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --export-debug 'Android - prova' 'build/android/apollo-debug.apk'
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/touch_test.gd -- --touch-controls
```

La configurazione portatile usa anche l'Android SDK presente su questo computer. Il test touch simula le dita, non sostituisce una prova su schermo fisico. In `build/verifica/android-touch-preview.png` si può vedere un'anteprima del layout catturata su PC.

## Avvio su questo computer

**Le tue canzoni nel gioco - 21 novembre 2026:** il sottofondo usa gli MP3 forniti in `assets/audio/songs/`: `Avvio_Gioco_Menu_Principale` per menu, pausa e risultati; `1a_missione` per Missione Scuola; `2a_missione` per Le consegne di Gino; `ALternativa_` per guida libera e gite nei parchi. Le introduzioni e gli epiloghi narrativi mantengono il brano della missione. Dissolvenza di 0,45 secondi e volume in **Impostazioni > Musica**. Riavviare il gioco per caricare i nuovi brani. [Dettagli](assets/audio/CREDITS.md).

**Piazza Madonna dalle foto — 21 novembre 2026:** ricostruiti santuario e campanile con orologi e cupola verde, piazza pavimentata, filari d'alberi, palazzi con balconi e tende verdi e area giochi rossa/arancione recintata in legno. Visibile esplorando la città e nella gita **Madonna delle Grazie**. Riavviare il gioco per caricare l'aggiornamento. [Vista dalla strada](build/verifica/madonna-sp39.png), [santuario](build/verifica/madonna-santuario.png), [vista dall'alto](build/verifica/madonna-alto.png). [Riferimenti e limiti](data/map/TOWN_REFERENCES.md).

**Scuola dalle fotografie — 21 novembre 2026:** il plesso di Via Trieste riprende ora il fronte reale in mattoni, il portico, i tetti metallici chiari, la recinzione a onde e l'insegna verde **BENVENUTI**. Aggiornate anche le due cutscene finali della Missione Scuola. Riavviare il gioco per caricare la revisione. [Ingresso nel gioco](build/verifica/scuola-ingresso-foto.png), [saluto a Ludo](assets/cutscenes/level1-05-saluto-ludo.png), [passaggio alle gatte](assets/cutscenes/level1-06-passaggio-gatte.png). Dimensioni e dettagli stimati dalle foto; [riferimenti e verifiche](data/map/TOWN_REFERENCES.md).

**Casa di Apollo e partenza dal cortile — 24 ottobre 2026:** su questo PC è attiva la configurazione locale della casa mostrata dall'utente. Aggiornata il 1 novembre 2026 dalla foto presa su Via Trento. Il timpano giallo dà sulla strada; il balcone lungo, la scala esterna e l'abbaino stanno sul fianco verso il cortile. Davanti alla scala c'è il cancelletto pedonale, poi il cancello carraio a due ante e il giardino con le palme. Il cancello si apre automaticamente quando Apollo si avvicina. **Esplora Volpiano** e **Missione Scuola** partono dal cortile; R riposiziona Apollo lì. [Casa e cancello](build/verifica/casa-apollo-cancello.png), [partenza](build/verifica/casa-apollo-partenza.png). Incrocio di riferimento indicato dall'utente; distanze, sagoma e posizione del varco restano una prima stima dalla foto. Il collegamento alla strada usa un raccordo privato in memoria e prosegue sul grafo OSM.

Posizione, civico e impronta da sostituire sono in `local/home_departure.json`, escluso dal versionamento insieme agli altri dati personali locali. Senza questo file si conserva la partenza pubblica. Test dedicato: `--headless --fixed-fps 60 --script tests/home_departure_test.gd`; test completi e catture con la configurazione locale: aggiungere `-- --with-home` ai comandi per `tests/volpiano_test.gd`, `tests/story_test.gd`, `tests/town_test.gd` e `tests/home_capture.gd`. I test senza tale opzione conservano i dati pubblici riproducibili.

**Via Trento dalle foto dell'utente — 24 ottobre 2026:** prima ricostruzione del tratto attorno al ponticello, con parapetti verdi, marciapiedi rosati, muretti e cancelli, zoccoli in pietra, tapparelle, balconi continui, facciate di altezze diverse, lampioni e auto ferme. [Ponte e strada](build/verifica/trento-foto-ponte-nord.png), [palazzina e fronti verso sud](build/verifica/trento-foto-palazzina-sud.png). Le posizioni delle singole facciate sono ancora interpretative; [fonti e limiti](data/map/TOWN_REFERENCES.md#seconda-revisione-del-24-ottobre-2026--foto-di-via-trento). Riavviare il gioco e scegliere **Esplora Volpiano → Si parte!**; il ponticello si trova su Via Trento a sud della partenza.

Revisione del **24 ottobre 2026 — Volpiano e Via Trento**: la mappa comprende tutti i tratti di Via Trento presenti nell'estratto OSM, con un margine di 65 m; i segmenti che attraversano il bordo vengono ritagliati senza sparire. Le strade escluse dalla guida conservano ora la carreggiata asfaltata. Volpiano usa intonaci, coperture e luce meno saturi, ingressi rettangolari, meno ornamenti e vetrine solo sugli edifici classificati commerciali. Rimossi i dissuasori distribuiti automaticamente lungo tutta la rotta. Riavviare il gioco e scegliere **Esplora Volpiano → Si parte!**. [Anteprima della guida](build/verifica/stile-guida-dopo.png), [Via Trento intera](build/verifica/stile-via-trento-intera-dopo.png). Street View non è stato consultabile perché nella sessione non è disponibile un browser: le facciate rimangono procedurali, da confrontare con fotografie. [Dettagli e limiti](data/map/TOWN_REFERENCES.md#revisione-del-24-ottobre-2026).

Revisione del **20 ottobre 2026 — posteriore X250**: ricostruiti portelloni H2 con giunti e nervature, invaso targa nella lamiera, maniglia, stemma rosso FIAT e scritta DUCATO. Fanali con settori rossi/trasparenti e due riflettori per lato; entrambi gli stop e il terzo stop seguono la frenata. [Vista posteriore dritta](build/verifica/apollo-realistico-retro-dritto.png) e [dettaglio](build/verifica/apollo-realistico-retro-dettaglio.png), disponibili anche in OpenGL. Riavviare il gioco per caricare il modello aggiornato. Riferimenti e limiti in [REFERENCES.md](data/vehicles/REFERENCES.md).

Revisione del **18 ottobre 2026**: Apollo usa ora una base 3D dettagliata con carrozzeria e cabina modellate, vernice lucida, plastiche con grana fine, vetri riflettenti, sedili, cruscotto, cerchi e pneumatici con battistrada. Base **2014 Fiat Ducato di razor24, CC BY 4.0**, adattata alle proporzioni L2H2 e con muso X250 ricostruito; [attribuzione e licenza](assets/vehicles/CREDITS.md). Fari con lenti, riflettori e lampadine distinti, tergicristalli e luci di frenata funzionanti. **Apollo da vicino** offre tre viste con illuminazione neutra. Anteprime in `build/verifica/apollo-realistico-*.png`, riproducibili con `--script tests/vehicle_capture.gd`, anche in OpenGL. È un adattamento più realistico, con limiti geometrici rispetto a una scansione o a un modello CAD del 2010.

L'ultima rifinitura ricostruisce l'anteriore X250: fascia bianca attorno alla griglia a quattro lamelle, cofano con aperture vere per i fari, riflettori parabolici orientati in avanti dentro vasche profonde e paraurti con prese e fendinebbia incassati. Vista frontale: `build/verifica/apollo-realistico-frontale.png`; dettaglio: `apollo-realistico-ottiche.png`. Sono disponibili anche catture a luce bassa con fari spenti/accesi.

La città adotta ora una direzione più sobria: cielo azzurro grigio, luce neutra, facciate crema e sabbia, persiane e ingressi rettangolari. Per esplorarla scegliere **Esplora Volpiano → Si parte!**. Catture urbane riproducibili con `--script tests/graphics_capture.gd`. Revisione del realismo (2 dicembre 2026): `--script tests/realism_capture.gd -- --tag=NOME` per le catture mirate e `--headless --script tests/realism_test.gd` per i controlli strutturali.

Il controllo dedicato `--headless --script tests/vehicle_detail_test.gd` verifica normali, orientamento delle superfici, accensione di entrambe le ottiche, rotolamento e sterzo. Le bordure e i dissuasori sono dettagli visivi senza nuove collisioni.

**Facciate e atmosfera:** aggiunti portoni ad arco con pannelli, cornici in pietra, cantonali, dentelli sotto i cornicioni, vetrate con variazioni di tono e tende, insegne circolari e tende inclinate sulle vetrine. Gli ornamenti più ricchi si concentrano entro 55 m dal percorso; piccoli piazzali pavimentati occupano gli spazi disponibili davanti agli edifici. Palette più terracotta, cielo più turchese e luce meno intensa. Dettaglio: `build/verifica/stile-facciate-dopo.png`. Se il gioco è già aperto, chiuderlo e riavviarlo per caricare la revisione.

Fare doppio clic su **`Avvia Apollo.cmd`**, quindi scegliere **Si parte!**. Il motore portatile è già in `.tools/godot/` e non richiede installazione. Il gioco funziona senza rete.

Per la nuova mappa scegliere **Esplora Volpiano**, poi **Si parte!**: seguire i punti dorati da Via Trento a Via Brandizzo e fermarsi sul cerchio verde. Il tragitto è lungo circa 455 metri. Dal menu si può tornare al circuito di prova. Questa è un'esplorazione: il punto di partenza privato e l'accesso scolastico definitivo non sono ancora attivati. Fonti, licenza, limiti e configurazione locale sono in [data/map/SOURCES.md](data/map/SOURCES.md).

La città ora comprende facciate colorate, persiane, balconi, tetti in terracotta, alberi, lampioni, panchine, fioriere, auto parcheggiate e attraversamenti; nessun nome di via è scritto su targhe o asfalto. Chiesa dei Santi Pietro e Paolo, municipio e plesso di Via Trieste mantengono le rispettive impronte OSM; sono visibili esplorando anche fuori dalla traccia dorata. Le facciate sono interpretazioni cartoon. I due semafori presenti mostrano ambra fissa durante l'esplorazione; nella Missione Scuola non compaiono e non ci sono soste obbligatorie. Vedere [riferimenti della Fase 3](data/map/TOWN_REFERENCES.md).

Per la Fase 4 scegliere **Le gite nei parchi → Madonna delle Grazie oppure San Grato → Si parte!**. Il viaggio rapido porta a un breve avvicinamento stradale: seguire i punti e fermarsi sul cerchio con Spazio. Si apre **La Stella Perduta**: leggere l'indizio e scegliere dove cercare. Ogni parco assegna una stella e sblocca l'adesivo **Apollo Esploratore**. La raccolta viene salvata su disco, anche passando da un ambiente all'altro o chiudendo il gioco. Apollo resta fuori dal recinto; l'attività usa una vista del parco, senza guida fra i giochi. Per fonti, posizioni approssimate e tre parchi ancora da verificare, vedere [PARK_REFERENCES.md](data/map/PARK_REFERENCES.md).

Per il livello 2 scegliere **Le consegne di Gino** dal menu: Gino fa strada e perde cassette di frutta dal tetto; Apollo le raccoglie passandoci sopra e le consegna ai cinque clienti entrando piano nel cerchio giallo. All'arrivo Gino, Ludovica e il nonno si dividono una mela; poi Ludovica scopre Apollo sporco di pomodoro e annuncia la prossima missione. Premere **Avanti** per vedere il finale e i risultati. Stelle in base a consegne e tempo; «Aiuto con Gino» nelle impostazioni regola la difficoltà. Il limite per la terza stella si fissa alla partenza e il record di tempo è separato per livello di aiuto e guida tranquilla. Dettagli in [LEVEL2_PLAN.md](LEVEL2_PLAN.md); test `tests/delivery_logic_test.gd` e `tests/delivery_test.gd`.

Scegliere **Missione 1 - Missione Scuola** dal menu. Leggere l'introduzione con **Avanti**, guidare sui punti dorati, raccogliere fino a tre stelle e fermarsi nel cerchio finale. L'epilogo racconta l'ultima parte a piedi e mostra la scuola. È una versione racconto con partenza pubblica e sosta illustrativa su Via Brandizzo; non simula ancora il tragitto privato o l'ingresso carrabile definitivo. Personaggi, configurazione locale, dialoghi, fonti e verifiche in [STORY_NOTES.md](STORY_NOTES.md).

In alternativa, aprire Godot 4.7.2 Standard, importare `project.godot` e premere **F6** con `scenes/main/main.tscn` aperta, oppure **F5** per avviare il progetto.

Su un altro computer scaricare [Godot 4.7.2 stabile per Windows](https://godotengine.org/download/archive/4.7.2-stable/), estrarre l'archivio, aprire il motore e importare `project.godot`. `.tools/` è un supporto locale escluso dal versionamento. Il file `.cmd` cerca anche il comando `godot` nel PATH. L'eseguibile autonomo distribuibile appartiene alla Fase 7.

## Fase 6: Apollo, impostazioni e raccolta

Apollo rappresenta un **Fiat Ducato X250 del 2010, 2.2 MultiJet 100 PS / 74 kW, codice 4HV, Euro 4, passo medio e tetto alto (L2H2)**. La base 3D attribuita sopra è adattata a passo 3,45 m e altezza 2,524 m, con frontale ricostruito e collider 2,05 × 2,524 × 5,413 m. Il menu **Apollo da vicino** mostra anteriore, fianco e posteriore; versione, fonti e limiti in [data/vehicles/REFERENCES.md](data/vehicles/REFERENCES.md). La guida rimane arcade e i due occupanti stilizzati.

**Impostazioni**, dal menu o dalla pausa, regola musica, effetti/motore, reattività della camera, modalità tranquilla (36 km/h), movimenti ridotti e ombre; sul computer anche il livello grafico (Bassa, Media, Alta, Ultra). **Salva e torna** conserva i valori; anche la chiusura della finestra li salva. Movimenti ridotti attenua la rotazione della camera, evita la panoramica dell'epilogo e ferma le animazioni dei giochi. I menu restano utilizzabili con mouse, Tab/frecce e Invio o focus del controller; il controller fisico deve ancora essere provato.

Il sottofondo riproduce direttamente gli MP3 generati e forniti dall'utente in `assets/audio/songs/`, scegliendo il brano in base al menu, alla missione o alla guida libera (`FreeRoaming Theme.mp3`). La riproduzione ? a ciclo continuo e il cursore Musica regola tutti i brani, con effetti separati. Motore con intonazione legata alla velocità, frenata, clacson, uccellini, interazioni e completamento sono sintetizzati localmente. Non sono registrazioni del motore 4HV. **Collezione** mostra record delle stelle dei viaggi, parchi e medaglie. I record non diminuiscono rigiocando; la partita riparte con le stelle della missione a zero.

Salvataggio: `user://apollo_save.json`, normalmente `%APPDATA%/Godot/app_userdata/APOLLO – Missione Scuola/` su Windows. Conserva impostazioni, parchi, stelle dei viaggi, medaglie e missioni sbloccate; non salva la posizione del furgone. Scrittura temporanea e rinomina, copia precedente `.bak`, recupero dei file invalidi e valori controllati. Un documento danneggiato viene conservato in `.corrupt` alla successiva scrittura. Nessun dato personale o coordinata privata viene inserito. I test Godot in `tests/` usano uno stato isolato dai salvataggi dell'utente.

Verifiche della Fase 6:

```powershell
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/phase6_test.gd
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script tests/save_process_test.gd -- --write-fixture
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script tests/save_process_test.gd
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --path . --script tests/phase6_capture.gd
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --path . --script tests/performance_capture.gd
```

Il primo comando verifica 29 condizioni; i due successivi controllano il passaggio dei dati fra processi distinti. Il quarto cattura menu, impostazioni, collezione, furgone e cabina. Il benchmark usa il renderer reale a 1920×1080, MSAA 4×, ombre attive, VSync e limite FPS disabilitati, 90 frame di riscaldamento e 240 misurati per scena. Attraversa le tappe della città spostando il veicolo: è uno screening grafico breve, non una sessione manuale o una certificazione del PC minimo. Risultati in `build/verifica/performance.json`; dettagli in [PERFORMANCE.md](PERFORMANCE.md).

## Come giocare

Seguire il circuito verso sinistra alla partenza, raggiungere gli archi **1 → 2 → 3 → 4**, poi fermarsi sotto l'ultimo arco per un secondo. Non ci sono tempo limite, danni o sconfitte. Si può uscire dalla strada per fare pratica e riposizionare Apollo in qualsiasi momento.

| Azione | Tastiera | Controller (layout Xbox) |
| --- | --- | --- |
| Accelera | W / ↑ | Grilletto destro (RT) o A |
| Frena e passa alla retro | S / ↓ | Grilletto sinistro (LT) o B |
| Sterza | A, D / ←, → | Stick sinistro (analogico) / croce direzionale |
| Frena fino all'arresto | Spazio | X |
| Riposiziona alla partenza | R | Y |
| Pausa / continua | Esc | Start |
| Fari | L | RB |
| Clacson | H | LB |
| Cambia visuale | C | Pressione stick destro |
| Distanza telecamera | Pag↑ / Pag↓ | Stick destro su / giù |

La mappatura viene registrata da `scripts/utilities/controls.gd` all'avvio; non serve aggiungere azioni a mano nell'editor. Nei menu si possono usare mouse, Tab/frecce e Invio; Godot gestisce anche il focus da controller (stick o croce per scegliere, A per confermare). I suggerimenti a schermo passano da tastiera a controller in base all'ultimo comando usato. Con il controller Apollo vibra su turbo, urti, cassette e consegne, a meno che **Movimenti ridotti** sia attivo. Verifica con eventi simulati: `--headless --fixed-fps 60 --script tests/controller_test.gd`; un controller fisico va ancora provato a mano.

## Scelte e struttura

Versione fissata: **Godot 4.7.2 stable**, GDScript, renderer **Forward+ (Vulkan)** con ripiego automatico a **Compatibility/OpenGL 3.3** sui PC senza Vulkan/D3D12 (`rendering_device/fallback_to_opengl3`), viewport 1920×1080 scalato e finestra iniziale 1280×720. Forward+ abilita SSAO, SSIL, ombre morbide e riflessi; con OpenGL questi effetti vengono ignorati senza errori. Per forzare OpenGL: `--rendering-method gl_compatibility`. È una versione stabile specifica e riproducibile; non si dipende automaticamente dall'ultima release. Non servono .NET o pacchetti esterni.

`CharacterBody3D` gestisce gravità e collisioni con `move_and_slide()`. Accelerazione, decelerazione e sterzo sono espliciti: comportamento prevedibile e ripristino immediato, adatti al prototipo per bambini. Velocità massima 54 km/h, retro 18 km/h, sterzo attenuato all'aumentare della velocità. `SpringArm3D` accorcia la telecamera davanti agli ostacoli, escludendo il collider del furgone.

Gerarchia principale generata da `scripts/gameplay/main.gd`:

```text
Main (Node3D, scenes/main/main.tscn)
├── Atmosfera (WorldEnvironment, scripts/environment/atmosphere.gd)
├── Sole (DirectionalLight3D)
├── CircuitoProva (Node3D, scripts/environment/test_world.gd)
├── Apollo (CharacterBody3D, scenes/vehicles/apollo.tscn)
│   ├── CollisionShape3D
│   └── Visual (Node3D, scripts/vehicles/apollo_visual.gd)
├── Node3D (scripts/vehicles/follow_camera.gd)
│   └── SpringArm3D
│       └── Camera3D
├── ProvaGuida (Node, scripts/gameplay/practice_mission.gd)
├── CanvasLayer (scripts/ui/hud.gd)
└── Node (scripts/utilities/audio.gd)
```

Le primitive sono in `scripts/utilities/geometry.gd`; materiali condivisi in `scripts/utilities/materials.gd`, mesh low-poly (chiome, coni, auto, stelle) in `scripts/utilities/meshes.gd` e shader originali in `assets/shaders/` (cielo con Alpi, prato e campi, asfalto, marciapiedi, intonaco, coppi, fogliame al vento, colonna d'arrivo, sfondo sfocato dei menu, vignettatura). La base GLB del Ducato è inclusa in `assets/vehicles/`, con crediti e licenza; gli shader e le altre geometrie sono procedurali. Sul computer **Impostazioni → Qualità grafica, schermo e risoluzione** offre quattro livelli (`scripts/utilities/graphics_levels.gd`): **Bassa**, **Media**, **Alta** (la vecchia «Grafica avanzata») e **Ultra**, con illuminazione globale SDFGI, nebbia volumetrica, riflessi SSR e fari con ombre. Da Media in su asfalto, intonaco, prato, pavimentazione e coppi usano anche texture fotografiche CC0 in `assets/textures/pc/` (`assets/shaders/photo.gdshaderinc`; solo Forward+, escluse dall'export Android). Dettagli e costi in [PERFORMANCE.md](PERFORMANCE.md); **Movimenti ridotti** ferma anche vento, pulsazioni e sbuffi. Il modello Visual si può sostituire mantenendo `animate(delta, speed, steering, braking, headlights)`; il controller non dipende dalle mesh. Le scene `.tscn` contengono il punto d'ingresso e il veicolo con collider, mentre gli altri nodi sono generati dai rispettivi moduli. Non ci sono risorse mancanti da cercare o importare.

I salvataggi sono gestiti da `scripts/utilities/save_store.gd` nella cartella Godot `user://`. Gli indirizzi privati devono stare in `local/`, esclusa dal versionamento; non inserirli nei dati distribuiti.

La mappa risiede in `data/map/volpiano.json`; `tools/import_osm.py` importa e converte OSM, `scripts/environment/volpiano_world.gd` genera l'ambiente e `scripts/gameplay/route_mission.gd` gestisce le tappe geografiche. `town_style.gd` genera facciate, monumenti e arredi; `town_batch.gd` raggruppa le primitive ripetute con MultiMesh per forma e materiale, con colore per istanza. Strade, marciapiedi, segnaletica, muri e tetti (a padiglione o con falde perimetrali e terrazzo) sono unificati in poche mesh; i muri hanno un unico collider concavo. Le impronte edilizie sono reali, mentre altezze, colori e bordi stradali sono stilizzati. Il percorso segue gli archi diretti OSM; non viene ricalcolato se si esce dalla traccia.

## Verifica riproducibile

Da PowerShell nella cartella del progetto:

```powershell
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --editor --import --quit
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script tests/smoke_test.gd
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --path . --script tests/visual_capture.gd
python tests/map_test.py
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/volpiano_test.gd
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/town_test.gd
python tests/park_data_test.py
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/parks_test.gd
python tests/story_data_test.py
& '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --script tests/story_test.gd
```

Il secondo comando esegue 18 verifiche con fisica reale e input sintetici: terreno, ruote, accelerazione, frenata, retro, sterzo, limite, ostacolo, recupero, reset, inseguimento, collisione telecamera, pausa visibile e fisica, ripresa, completamento e riavvio. Per verificare gli stati missione il test sposta il mezzo sulle tappe: non è una prova automatica di guida dell'intero circuito. Il terzo comando apre temporaneamente una finestra e salva menu e guida in `build/verifica/` con il renderer reale.

I sette test Python verificano proiezione, accessi, sensi unici, restrizioni, continuità del percorso e corrispondenza dei dettagli alla fonte OSM. `volpiano_test.gd` percorre ogni segmento con accelerazione e fisica, orientando automaticamente Apollo all'inizio di ciascun segmento: verifica la percorribilità, non la qualità dello sterzo manuale. Senza `--headless` salva anche le catture `volpiano.png` e `volpiano-menu.png`.

`town_test.gd` controlla generazione cittadina, tre luoghi pubblici, segnaletica, arredi e raggruppamento delle mesh. Eseguirlo senza `--headless` per salvare `fase3-guida.png`, `fase3-panorama.png`, `fase3-chiesa.png`, `fase3-municipio.png` e `fase3-scuola.png` in `build/verifica/`. Le catture non costituiscono un benchmark.

I cinque test `park_data_test.py` verificano catalogo e dati geografici. `parks_test.gd` esegue 29 controlli su entrambe le gite: percorrenza fisica, recinto, arresto, ricerca, ricompense senza duplicati, replay e cambio ambiente. Per catture rapide della Fase 4 usare il motore senza `--headless`, aggiungendo `-- --visual-only`: questa modalità prepara la sosta direttamente e salva le immagini `fase4-*` in `build/verifica/`.

La storia aggiunge tre test Python e 49 controlli Godot, compreso un giro fisico sui 26 segmenti del racconto, con orientamento automatico alle giunzioni. Per le catture rapide della cabina e dei dialoghi eseguire con renderer reale `--script tests/story_capture.gd`. Nomi e colori dei due personaggi si possono configurare con `local/family.json`, come documentato nelle note della storia.

Checklist manuale: completare un giro guidando, controllare il senso di sterzata in retro, provare fari e clacson, riposizionare in movimento, variare telecamera, mettere in pausa e ricominciare. Provare un controller fisico e ripetere il benchmark sul PC di destinazione prima di dichiarare compatibilità hardware completa.

## Problemi e soluzioni

- **Godot non trovato:** aprire `project.godot` dal motore 4.7.2, oppure ripristinare la cartella portatile indicata sopra.
- **Finestra nera / errore OpenGL:** aggiornare i driver video e verificare il supporto OpenGL 3.3; il progetto usa già Compatibility.
- **Apollo non si muove:** premere Si parte!, chiudere la pausa e fare clic sulla finestra di gioco. R ripristina il mezzo.
- **Non si completa il giro:** attraversare le tappe nell'ordine indicato e fermarsi sotto l'arco 4 con Spazio.
- **Clacson non udibile:** verificare volume e dispositivo audio di Windows; l'audio è volutamente delicato.

Vedere [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md), [CHANGELOG.md](CHANGELOG.md) e [ASSET_CREDITS.md](ASSET_CREDITS.md) per fasi, modifiche e licenze.
