# Verifica grafica

## Ottimizzazioni Android del 5 dicembre 2026

Obiettivo: meno lavoro per la GPU del telefono senza cambiare l'immagine. **Nessuna misura sul dispositivo**: come per il profilo del 4 dicembre, i numeri vengono dal PC con il renderer di Android (`--rendering-method gl_compatibility -- --mobile-profile`) e contano primitive e chiamate di disegno, non millisecondi.

**Cosa pesava ancora** (ripartizione per gruppo lungo il percorso di Volpiano, spegnendo un gruppo alla volta):
- il passaggio d'ombra ridisegnava quasi tutta la città: l'ombra copre 60 m attorno alla camera, ma Godot ritaglia per nodo e i blocchi della città sono da 240 m, quindi ogni blocco che toccava l'ombra veniva disegnato per intero;
- Apollo (circa 300.000 triangoli) era disegnato a piena definizione anche quando occupa pochi pixel, sia a schermo sia nell'ombra;
- sfere (bulloni, pomelli, lampadine, quasi tutte sotto i 25 cm) e vasi avevano la suddivisione del computer.

**Cosa è cambiato** (solo profilo mobile; il computer non cambia)
- `scripts/environment/town_batch.gd`: i gruppi divisi in blocchi che proiettano ombra ricevono copie «solo ombra» (`Ombra_<gruppo>_<x>_<y>`, `SHADOWS_ONLY`, senza colori) a blocchi da 80 m (`SHADOW_CHUNK`); i blocchi visibili smettono di proiettare. Le ombre sono le stesse istanze, quindi identiche; il passaggio d'ombra disegna solo i blocchi da 80 m vicini alla camera. I gruppi raccolti in un solo blocco da 80 m non vengono copiati. Provati anche 120 m (2,44 M primitive totali, 1152 nodi d'ombra) e nessuna divisione (2,95 M): 80 m dà 2,30 M con circa 2000 nodi.
- `scripts/utilities/mesh_merge.gd`: le mesh fuse di Apollo e Gino (da 300 triangoli in su) ricevono LOD automatici (`ImporterMesh.generate_lods`), calcolati in un thread dopo la fusione e applicati quando sono pronti: il caricamento non si allunga e fino ad allora si vede la mesh piena. In Compatibility i LOD valgono anche per l'ombra. Apollo alla distanza della camera di guida: circa 306.000 → 68.000 primitive.
- Sfere 10 × 5 invece di 14 × 7 (120 triangoli invece di 224) e vasi a 16 lati invece di 28 (`Meshes.planter(sides)`).
- Una sola mesh per forma condivisa da tutti i blocchi di un gruppo e dalle copie d'ombra (prima ogni blocco ne creava una propria; vale anche sul computer, senza effetti visibili).
- **MSAA 2×** (`Quality.MOBILE_MSAA`, applicato da `Quality.apply`, e `msaa_3d.mobile=1` in `project.godot` per il primo fotogramma su Android; prima era spento). Sulle GPU a tile dei telefoni i campioni restano nella memoria del chip e si risolvono una volta sola, quindi il costo atteso è basso; non è stato misurato sul dispositivo. Nelle catture a 1920 × 1080 con il 3D a 0,83 (come su un telefono) i profili dei tetti contro il cielo non sono più scalettati e le linee sottili non spariscono più (la fessura tra le porte posteriori di Apollo, i bordi della targa). Le foglie (ritaglio alfa) non cambiano. Nell'emulazione sul PC il profilo mobile usava finora l'MSAA 4× del computer: ora usa 2×, come il telefono.

**Misure sul PC** (Compatibility, profilo mobile, Volpiano, 1600 × 900, media di 8 posizioni lungo il percorso; vecchia e nuova configurazione nella stessa esecuzione, alternate sulla stessa inquadratura):

| Per fotogramma | Prima | Dopo |
| --- | ---: | ---: |
| Primitive visibili | 2.170.164 | 1.798.457 |
| Primitive del passaggio d'ombra | 1.473.981 | 501.376 |
| Totale | 3.644.145 | 2.299.833 (−37%) |
| Chiamate di disegno | 423 | 442 |

Le chiamate di disegno crescono del 4% (i blocchi d'ombra più piccoli): sui telefoni il limite atteso è il numero di vertici e di pixel più che le chiamate, ma va confermato sul dispositivo.

**Immagine**: catture prima/dopo con la stessa camera fissa: differenza media 0,013 livelli su 255, 0,05% dei pixel oltre 8 livelli. Confronto dei soli LOD di Apollo (mesh piena contro LOD, camera di guida): al massimo 360 pixel su 360.000 oltre 8 livelli, nessuna differenza visibile.

**Costi**: costruzione di Volpiano sul PC +0,4 s (11,3 → 11,7 s; 2017 nodi d'ombra con 229.734 istanze, circa 11 MB di dati delle istanze). Calcolo dei LOD in un thread: circa 1 s per Apollo sul PC, di più sul telefono, senza bloccare il gioco (riga «LOD: N mesh semplificate in X ms» in `adb logcat`).

**Verifiche**: `tests/mobile_profile_test.gd` (MSAA 2×; copie d'ombra: istanze conservate, blocchi visibili senza ombra, gruppi raccolti non copiati, computer invariato; LOD su almeno 3 mesh fuse di Apollo e Gino senza triangoli persi), più `smoke` (anche mobile), `town`, `realism`, `volpiano`, `christmas` (anche mobile), `vehicle_detail`, `graphics_levels` (Vulkan e OpenGL), `free_roam`. Con OpenGL alcuni test chiudono con «Texture with GL ID … leaked 87380 bytes»: compare anche nel passaggio di `graphics_levels_test` che cambia livello dal menu, dove nessuna di queste modifiche interviene.

**Da provare sul telefono** (non fatto: senza dispositivo non si può valutare il guadagno):
- il costo reale dell'MSAA 2× (se gli FPS calano, `msaa_3d.mobile=0` e `MOBILE_MSAA` lo spengono);
- cielo pre-calcolato in una texture (oggi lo shader gira su tutti i pixel di cielo);
- tetti (circa 42.000 triangoli, sempre nel passaggio d'ombra);
- export solo `arm64-v8a` (oggi anche armeabi-v7a e x86_64): APK più piccolo, nessun effetto sugli FPS;
- fisica Jolt: possibile risparmio di CPU, ma cambia il comportamento della guida.

## Livelli grafici del computer del 5 dicembre 2026

Impostazioni → «Qualità grafica, schermo e risoluzione» → **Qualità grafica**: Bassa, Media, Alta, Ultra (chiave salvata `graphics`, 0–3). La tabella dei livelli è in `scripts/utilities/graphics_levels.gd`. Il vecchio interruttore «Grafica avanzata» (`hq_graphics`) viene convertito una volta: attivo → Alta, spento → Media. Al primo avvio il livello è Alta, Media con una GPU integrata, Bassa con OpenGL. Ultra non è mai il livello di partenza. «Ombre del sole» resta un interruttore separato. Su Android non cambia nulla: il profilo mobile è unico e il selettore non compare.

| | Bassa | Media | Alta | Ultra |
| --- | --- | --- | --- | --- |
| Ombre del sole | 1 cascata, 60 m, mappa 2048, filtro minimo | 2 cascate, 100 m, 4096 | 4 cascate, 150 m, 4096 (come prima) | 4 cascate, 250 m, 8192, filtro massimo |
| Antialiasing | nessuno | MSAA 2× | MSAA 4× | MSAA 4× + SMAA |
| SSAO / SSIL | no | solo SSAO, bassa | entrambe (come prima) | SSAO a piena risoluzione, SSIL media |
| Glow / riflessi del cielo | no / 64 | sì / 128 | sì / 128 | bloom più ampio / 256 |
| Rumore degli shader (`apollo_detail`) | 2 ottave | 4 | 4 | 6, riportate sullo stesso intervallo |
| Texture fotografiche | no | sì | sì | sì, con seconda lettura contro la ripetizione |
| Solo Ultra (Forward+) | | | | SDFGI, nebbia volumetrica, SSR, fari e retromarcia con ombre, sonda di riflessione in vetrina |

**Texture fotografiche** (`assets/textures/pc/`, `assets/shaders/photo.gdshaderinc`, crediti in `ASSET_CREDITS.md`). Cinque materiali CC0 di Poly Haven in 2K (colore, normal map, rugosità): asfalto, intonaco, prato, pavimentazione e grana dei coppi. Proiezione nel mondo in scala reale, quindi non dipendono dalle UV dei modelli. Il colore della foto entra in modo relativo (foto / colore medio): la tinta procedurale resta, con scarti medi per zona entro l'1–3% nelle catture. I file pesano 40 MiB, le texture importate (BC7/BC5 con mipmap) circa 67 MiB. Filtro anisotropico 16×. Usate solo con Forward+ fuori dal profilo mobile: con OpenGL il codice non viene compilato e le texture non si caricano. Sono escluse dall'export Android.

**SDFGI e cielo**: SDFGI legge il cielo dalla cubemap della radianza senza la tinta calda della luce ambiente, quindi le ombre viravano al blu e la scena si scuriva. In Ultra il cielo letto dalla cubemap perde il 60% della saturazione (`sky.gdshader`, solo `AT_CUBEMAP_PASS`) e l'energia SDFGI è 1,3. Nelle scene notturne (missione di Natale, metadato `apollo_night`) SDFGI resta spento: ignorerebbe la luce ambiente regolata a mano. Lì Ultra conserva fari con ombre, nebbia e riflessi. La nebbia volumetrica è leggera (0,001): più densa schiariva tutta la città vista dall'alto. I veicoli sono dinamici per SDFGI (`gi_mode`), così non lasciano la loro sagoma dove passano. Il faro di Apollo parte 11 cm più avanti (−2,76 m, appena fuori dal modello, che arriva a −2,73 m), così le sue ombre non lo coprono.

**Misure** (RTX 4080, Ryzen 7 5700X3D, Godot 4.7.2 Forward+/Vulkan, metodo di `tests/performance_capture.gd`, mediana del fotogramma a Volpiano, seconda serie; la prima di ogni sessione include la compilazione degli shader e non è usata). «Prima» è Alta senza foto (`--no-photos`), cioè la grafica precedente.

| Volpiano | Prima | Bassa | Media | Alta | Ultra (senza luci Ultra) | Ultra |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1920 × 1080 | 3,80 ms | 2,51 ms | 2,97 ms | 3,93–4,12 ms | 5,54 ms | 8,8–9,2 ms (p95 13,6–14,4) |
| 2560 × 1440 | 4,92 ms | 2,54 ms | 3,74 ms | 5,15–5,44 ms | 7,58 ms | 11,3 ms (p95 15,9–16,0) |

- Le texture fotografiche costano circa 0,1–0,3 ms (Alta contro Prima).
- Le luci Ultra (SDFGI, nebbia volumetrica, SSR) aggiungono circa 3,5 ms. Il p95 di Ultra è più alto perché il benchmark sposta il furgone a scatti lungo il percorso e SDFGI ricalcola le sue cascate: è un caso peggiore della guida normale, ma non è stato misurato con una guida reale.
- Nel circuito: Alta 3,4 ms, Ultra 4,4 ms a 1080p; 3,5 e 6,4 ms a 1440p.
- Bassa non scende sotto 2,5 ms anche a 1440p: lì il limite è la CPU (chiamate di disegno), non la GPU.

Non misurato: GPU di fascia media o integrate, dove Ultra va considerato sperimentale. Ultra a 1440p su una GPU più lenta della 4080 richiederà probabilmente FSR.

**Verifiche**: `tests/graphics_levels_test.gd` (tabella, ambiente e sole per livello, impostazioni globali, salvataggio e conversione, selettore del menu, luci e veicoli dinamici; con Vulkan e con OpenGL). Catture `tests/realism_capture.gd -- --graphics=N [--no-photos]` per tutti i livelli. `tests/performance_capture.gd -- --graphics=N [--no-photos] [--size=2560x1440]` scrive `build/verifica/performance-<livello>[-senza-foto]-<larghezza>.json`.

## Profilo Android del 4 dicembre 2026

Su un telefono di fascia media (segnalato: Redmi Note 15 Pro 5G) il gioco girava con pochi FPS. **Nessuna misura è stata fatta sul dispositivo**: i dati sotto vengono da un PC (RTX 4080) che emula il renderer di Android (`--rendering-method gl_compatibility`) e contano il lavoro che la GPU del telefono dovrebbe fare (chiamate di disegno, triangoli), non i millisecondi. Su una RTX 4080 i tempi GPU restano identici con e senza gli shader alleggeriti (il costo dei pixel è sotto la soglia di misura), quindi per gli shader si riportano solo i conteggi statici.

**Cause individuate** (Android usa OpenGL/Compatibility, che non raggruppa i disegni né ritaglia per istanza):
- gli arredi della città erano pochi `MultiMeshInstance3D` enormi: Godot ritaglia per nodo, quindi tutta la città veniva disegnata sempre (circa 4,3 milioni di triangoli di arredi);
- 4 cascate d'ombra (ogni cascata ridisegna la scena), glow a schermo intero, ombre morbide;
- Apollo e Gino erano centinaia di `MeshInstance3D` ciascuno (469 e 441), ognuno una chiamata di disegno;
- rendering 3D alla risoluzione nativa e nessun limite ai fotogrammi;
- shader procedurali con molte valutazioni di rumore per pixel (cielo ridisegnato a ogni frame a schermo intero).

**Cosa è cambiato**
- `scripts/utilities/quality.gd`: profilo mobile (`OS.has_feature("mobile")`, oppure `-- --mobile-profile` sul PC). Rendering 3D con lato corto di 900 px (interfaccia e testi restano nitidi), filtro bilineare, massimo 60 FPS. Selettore «Qualità grafica» nascosto: sui dispositivi mobili esiste un solo livello.
- `scripts/environment/atmosphere.gd`: una sola cascata d'ombra entro 60 m, niente glow né ombre morbide; mappa ombre 2048 e filtro più semplice nelle impostazioni del progetto.
- `town_batch.gd` e `volpiano_world.gd`: arredi e cordoli divisi in blocchi spaziali da 240 m (solo i gruppi da almeno 300 istanze), così il ritaglio funziona. I nomi dei nodi dei gruppi piccoli non cambiano.
- `scripts/utilities/mesh_merge.gd`: sul profilo mobile le parti fisse di Apollo e Gino sono fuse in una mesh per materiale (ruote, sterzo, passeggeri, conducente e carico restano separati perché si muovono; vetri e parti specchiate restano separati). Apollo 469 → 97 parti, Gino 441 → 104, senza perdere triangoli. Costo al caricamento sul PC: circa 320 ms per Apollo e 120 ms per Gino (più sul telefono; l'anteprima in garage lo ripete).
- Shader (solo con Compatibility, tramite `APOLLO_LIGHT` in `noise.gdshaderinc`; Forward+ non cambia): rumore a 2 ottave invece di 4, cielo senza creste di montagna sopra 0,24 di quota, intonaco senza grana fine né rilievo, prato senza micro-rilievo e con uscite anticipate esatte fuori dal raggio di dettaglio, asfalto senza rilievo e sigillature solo entro 40 m, pavimentazione con muschio solo nelle fughe vicine. Valutazioni di rumore per pixel (conteggio statico): cielo alto 36 → 6, cielo vicino all'orizzonte 36 → 20, intonaco 19–24 → 10–13, prato vicino 31 → circa 15 e lontano 31 → 6, asfalto circa 23 → 10, pavimentazione 13 → 4–7. Il confronto delle catture prima/dopo in Compatibility mostra differenze medie di 1–2 livelli su 255 (le nuvole cambiano forma, il resto è equivalente).

**Misure sul PC** (Compatibility, profilo mobile, ombre attive, per fotogramma):

| Scena | Chiamate di disegno | Primitive |
| --- | ---: | ---: |
| Storia, prima → dopo | 2042 → 626 | 23,2 M → 2,9 M |
| Guida libera, prima → dopo | 2516 → circa 1160–1421 | 24,9 M → circa 4 M |

**Contatore FPS**: Impostazioni → «Contatore FPS» (salvata come `show_fps`, spenta di default). Mostra in alto, tra il pannello della missione e quello della velocità, FPS medi, tempo medio del fotogramma e fotogramma più lento degli ultimi 0,5 s (verde da 55 FPS, ambra da 30, rosso sotto); è visibile anche in pausa e nei menu, così l'effetto di ogni modifica si vede subito. `scripts/ui/fps_counter.gd`, test `tests/fps_counter_test.gd`. Misura il tempo reale tra i fotogrammi: con il limite a 60 FPS del profilo mobile il massimo atteso è 60.

**Schermo, risoluzione e upscaling**: Impostazioni → «Schermo, risoluzione e upscaling» (`scripts/utilities/quality.gd`, `scripts/utilities/display_options.gd`; chiavi salvate `fullscreen`, `resolution`, `upscaler`).
- *Schermo intero* (solo computer): passa da finestra a schermo intero senza bordi.
- *Risoluzione*: il lato corto del 3D in pixel (540p, 720p, 900p, 1080p, 1440p, 2160p, solo quelle più basse dello schermo) più «Nativa». In finestra imposta anche la dimensione della finestra (ridotta se non ci sta sullo schermo); in schermo intero, o se si ingrandisce la finestra a mano, il 3D resta a quella risoluzione e viene ingrandito. L'interfaccia e i testi restano sempre nitidi. Su Android «Automatica» è 900p (il profilo mobile) e si può scegliere Nativa o una risoluzione più bassa per guadagnare FPS.
- *Upscaling*: Bilineare, **FSR 1.0** (nitido, senza scie) e **FSR 2.2** (più nitido, ma temporale: può lasciare scie sugli oggetti in movimento). Hanno effetto solo con una risoluzione più bassa dello schermo e solo con Vulkan/Direct3D 12 (Forward+); con OpenGL, cioè su Android e sui PC senza Vulkan, esiste solo il bilineare e la voce non compare. Predefinito: FSR 1.0 (inattivo finché la risoluzione è quella dello schermo).
- **DLSS non è disponibile**: Godot 4.7 non ha una modalità DLSS (le modalità del motore sono bilineare, FSR 1.0, FSR 2.2 e MetalFX solo su Apple); richiederebbe l'SDK NVIDIA tramite un'estensione di terze parti. FSR 2.2 è l'alternativa temporale più vicina.
- **Risoluzione adattiva** (`scripts/utilities/adaptive_resolution.gd`, chiave `adaptive`; accesa di partenza su Android, spenta sul computer): è l'equivalente per OpenGL di un upscaler dinamico. Se gli FPS restano sotto 54 per 2 secondi abbassa il 3D di un livello (−15% per livello, al massimo 4 livelli e mai sotto il 45% dello schermo, circa 550p su un telefono 1220p), con il solo filtro bilineare. Risale con prudenza: serve un periodo di FPS regolari (8 s, il doppio a ogni tentativo fallito, fino a 2 minuti), perché con il limite a 60 FPS il tempo di frame resta 16,7 ms anche con la GPU libera e il margine non si può leggere direttamente. Ignora i fotogrammi anomali (caricamenti, ripresa dalla pausa) e si ferma da sola se due abbassamenti non fanno guadagnare FPS (collo di bottiglia sulla CPU, per esempio le chiamate di disegno): annulla e non riprova per 60 s, poi 120 s. Il contatore FPS mostra «3D 650p» quando il 3D è ridotto. Provata in tempo reale in OpenGL con un carico simulato: GPU lenta (da 26 FPS a 900p a 60 FPS a 553p in circa 14 s, con tentativi di risalita falliti e ripetuti a intervalli crescenti) e CPU lenta (due livelli provati, nessun guadagno, ritorno a 900p e sospensione). Non provata su un telefono: le soglie sono ragionate, non tarate su un dispositivo.
- **Su Android non è possibile**: FSR 1.0/2.2 (richiedono Vulkan: con OpenGL esiste solo il bilineare), DLSS (assente in Godot) e lo schermo intero (l'app è già a schermo intero). Passare l'app al renderer Vulkan «Mobile» darebbe FSR 1.0 e MSAA ma cambia ombre, luci e costo degli shader su tutto il gioco (e gli shader alleggeriti per OpenGL non si applicherebbero): da valutare solo con prove su dispositivo.
- Test: `tests/adaptive_resolution_test.gd` (logica con finestre di FPS simulate, integrazione, salvataggio e interruttore), `tests/display_options_test.gd` (senza finestra) e `tests/display_window_test.gd` (finestra reale, senza `--headless`: per un istante cambia la finestra, passa in schermo intero e torna). Controllate le catture con FSR 1.0 e 2.2 a 0,6 di scala: nessun artefatto nella scena ferma e con la camera in oscillazione.

**Come provare**: sul PC `Godot --rendering-method gl_compatibility -- --mobile-profile`; test automatico `tests/mobile_profile_test.gd` (richiede il renderer reale, non `--headless`; con `--rendering-method gl_compatibility` e senza). Sul telefono: ricostruire l'APK; in `adb logcat` si leggono righe come «Apollo: N parti fuse in X ms», utili per il costo di fusione sul dispositivo. Per i millisecondi reali usare un profiler GPU del telefono (per esempio Perfetto o lo strumento del produttore del chip).

**Non fatto, ma possibile**: cielo pre-calcolato in una texture (il costo per pixel diventerebbe una lettura), `visibility_range` sui blocchi lontani, riduzione dei circa 300.000 triangoli di Apollo (le portiere da sole ne hanno 91.000), tempo di generazione della città (circa 8 s sul PC).

## Revisione del realismo del 2 dicembre 2026

Confronto A/B sullo stesso PC (Godot 4.7.2, Forward+/Vulkan, RTX 4080, 1920 × 1080, metodo di `tests/performance_capture.gd`): la copia «prima» usa gli shader e gli script originali (backup in `build/backup/realismo-20261202/`), la copia «dopo» quelli nuovi; due serie alternate, nessun altro carico grafico.

| Ambiente | Prima: frame mediano | Dopo: frame mediano | Chiamate di disegno |
| --- | ---: | ---: | ---: |
| Volpiano | 5,69 / 5,84 ms (175,8 / 171,3 FPS) | 6,17 / 6,12 ms (162,0 / 163,4 FPS) | 1921 → 1948 |
| Circuito (non modificato) | 3,15 / 3,54 ms | 3,52 / 3,14 ms | 2149 / 2056 → 2134 / 2162 |

Volpiano costa circa 0,4 ms in più per frame (+6%): shader più ricchi (intonaco, asfalto, chiome), 10.727 ciuffi d'erba in 239 blocchi con visibilità a 150 m, 12.438 vertici di usura stradale, antenne e parabole. Il circuito, identico nei due casi, varia del 10% tra una serie e l'altra: la differenza di Volpiano è quindi piccola ma costante nelle due serie. Il tempo di generazione della città passa da circa 7,5–8,0 s a 7,7–8,3 s (comprende l'avvio completo della scena). Con **Grafica avanzata** disattivata o in OpenGL il costo dei nuovi effetti resta quello degli shader, senza SSAO/SSIL. Non misurati: GPU di fascia media, Android.

Per rivedere l'aspetto: `--script tests/realism_capture.gd -- --tag=NOME` salva in `build/verifica/realismo/` panorama, strada, facciata, Apollo, asfalto, erba, albero e tetti (aggiungere `--rendering-method gl_compatibility` per OpenGL).

## Modello Ducato realistico del 18 ottobre 2026

Nuova base GLB locale (circa 1,28 MiB), geometria adattata e materiali condivisi tra veicolo e vetrina. Il frontale precedente e i suoi generatori inutilizzati sono stati sostituiti. La vetrina usa luci dedicate e uno sky shader di studio, senza sonde di riflessione aggiornate a ogni frame. `tests/vehicle_capture.gd` salva viste effettive del modello, del fianco, del retro, delle ottiche e dei fari accesi; disponibile anche `--rendering-method gl_compatibility`. Queste catture verificano l'aspetto, non misurano gli FPS. Non è stato eseguito un nuovo benchmark isolato: i dati delle revisioni precedenti non descrivono il carico del nuovo modello.

## Facciate e atmosfera del 18 ottobre 2026

La revisione finale contiene 18 MultiMesh cittadini e 231.954 istanze: portoni, cornici e piccoli piazzali sono concentrati lungo i percorsi. La ricerca delle strade vicine usa un indice spaziale; la sua equivalenza alla ricerca completa è verificata su 80 posizioni, con più raggi e punti ai confini delle celle. Importazione editor, catture Forward+/Vulkan e OpenGL e 65 controlli superati.

Il benchmark intermedio, prima dell'indice e della registrazione completa delle impronte, ha osservato 218,6 FPS nel circuito e 45,9 a Volpiano. Erano aperti anche l'editor Godot 4.7 e un'altra istanza di Apollo/Godot 4.6.1: questa misura **non è confrontabile** con i report precedenti e non dimostra una regressione o una soglia hardware. Dati e nota sul carico concorrente in `build/verifica/performance.json`. Non è disponibile una nuova misura finale con il carico grafico isolato.

## Misura storica: seconda revisione del 18 ottobre 2026

Screening dopo la revisione del modello di Apollo e del dettaglio urbano, con lo stesso metodo e hardware descritti sotto: Godot 4.6.1, Forward+/Vulkan, RTX 4080, Ryzen 7 5700X3D, 1920 × 1080, MSAA 4×, ombre e grafica avanzata attive, VSync e limite FPS disabilitati.

| Ambiente | Frame mediano | Frame p95 | FPS mediani | Generazione scena | Chiamate di disegno |
| --- | ---: | ---: | ---: | ---: | ---: |
| Circuito | 2,65 ms | 3,05 ms | 377,6 | 896,6 ms | 2013 |
| Volpiano | 8,89 ms | 9,69 ms | 112,5 | 2692,7 ms | 1633 |

Apollo ha più geometria e parti; la città contiene 231.541 istanze in 15 MultiMesh, oltre alle bordure raccolte in una mesh. La prima revisione del 18 ottobre misurava 405,5 / 94,9 FPS nel circuito / città, con 231.033 istanze. Sono singole esecuzioni brevi: le differenze non dimostrano un miglioramento generale né certificano hardware minimo. Report di questa seconda revisione conservato in `build/backup/facciate-atmosfera-20261018/build/verifica/`; report della prima in `build/backup/modello-dettagliato-20261018/build/verifica/`. Verificate anche catture OpenGL con gli shader di pneumatici e persiane, senza errori; OpenGL non dispone degli effetti SSAO/SSIL di Forward+.

## Misura precedente del 17 ottobre 2026

Screening locale del 17 ottobre 2026 dopo la rifinitura grafica, con Godot 4.6.1, renderer **Forward+ / Vulkan 1.4**, NVIDIA GeForce RTX 4080 e AMD Ryzen 7 5700X3D. Risoluzione 1920 × 1080, MSAA 4×, ombre e **Grafica avanzata** attive (SSAO, SSIL, glow, ombre morbide), VSync e limite FPS disabilitati. Stato dei test isolato dalle impostazioni dell'utente.

| Ambiente | Frame mediano | Frame p95 | FPS mediani | Generazione scena | Chiamate di disegno |
| --- | ---: | ---: | ---: | ---: | ---: |
| Circuito | 2,14 ms | 2,47 ms | 466,4 | 725,1 ms | 1698 |
| Volpiano | 6,40 ms | 6,71 ms | 156,2 | 1286,1 ms | 1157 |

Misura precedente, Compatibility/OpenGL senza effetti avanzati: circuito 2,82 ms (355 FPS), Volpiano 8,12 ms (123 FPS), 2230 chiamate di disegno a Volpiano. Il miglioramento deriva dall'unificazione di strade, muri e tetti in poche mesh e dal raggruppamento dei dettagli per forma e materiale; la generazione della città è più lunga per via di tetti, verde sparso e collider unico. Nel circuito le chiamate crescono per le quattro suddivisioni d'ombra.

I valori del 17 ottobre sono storici; il report corrente è stato sostituito dalle verifiche successive. Il riferimento Compatibility è conservato in `build/verifica/prima/`. Il metodo di `tests/performance_capture.gd` scarta 90 frame di riscaldamento e misura 240 intervalli di presentazione per ambiente. Il percentile 95 indica che il 95% dei campioni ha richiesto quel tempo o meno; non è un FPS minimo.

Nel circuito il mezzo ruota lentamente; in città viene spostato lungo le tappe esplorative e la camera viene riallineata. Fisica e audio restano attivi, ma non si misura una guida umana. I tempi sono intervalli reali fra frame, non timer GPU isolati.

Il risultato sostiene la fluidità su questo computer nelle viste campionate. Non certifica un computer minimo, una GPU integrata, tutte le visuali o sessioni prolungate. Su hardware più lento: scendere di **Qualità grafica** (Media, poi Bassa), poi spegnere le ombre, e misurare nuovamente. Sui PC senza Vulkan/D3D12 il motore passa automaticamente a OpenGL 3.3: verificata una cattura con `--rendering-method gl_compatibility`, senza errori di shader.

Per riprodurre:

```powershell
& '.tools/godot/Godot_v4.6.1-stable_win64_console.exe' --path . --script tests/performance_capture.gd
```

Non aggiungere `--headless` o `--fixed-fps`; chiudere altri carichi grafici rilevanti. Il test apre una finestra a 1080p e aggiorna il report locale. Ripetere sul PC di destinazione prima del rilascio Windows della Fase 7.
