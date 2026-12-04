# Verifica grafica

## Profilo Android del 4 dicembre 2026

Su un telefono di fascia media (segnalato: Redmi Note 15 Pro 5G) il gioco girava con pochi FPS. **Nessuna misura è stata fatta sul dispositivo**: i dati sotto vengono da un PC (RTX 4080) che emula il renderer di Android (`--rendering-method gl_compatibility`) e contano il lavoro che la GPU del telefono dovrebbe fare (chiamate di disegno, triangoli), non i millisecondi. Su una RTX 4080 i tempi GPU restano identici con e senza gli shader alleggeriti (il costo dei pixel è sotto la soglia di misura), quindi per gli shader si riportano solo i conteggi statici.

**Cause individuate** (Android usa OpenGL/Compatibility, che non raggruppa i disegni né ritaglia per istanza):
- gli arredi della città erano pochi `MultiMeshInstance3D` enormi: Godot ritaglia per nodo, quindi tutta la città veniva disegnata sempre (circa 4,3 milioni di triangoli di arredi);
- 4 cascate d'ombra (ogni cascata ridisegna la scena), glow a schermo intero, ombre morbide;
- Apollo e Gino erano centinaia di `MeshInstance3D` ciascuno (469 e 441), ognuno una chiamata di disegno;
- rendering 3D alla risoluzione nativa e nessun limite ai fotogrammi;
- shader procedurali con molte valutazioni di rumore per pixel (cielo ridisegnato a ogni frame a schermo intero).

**Cosa è cambiato**
- `scripts/utilities/quality.gd`: profilo mobile (`OS.has_feature("mobile")`, oppure `-- --mobile-profile` sul PC). Rendering 3D con lato corto di 900 px (interfaccia e testi restano nitidi), filtro bilineare, massimo 60 FPS. Interruttore «Grafica avanzata» nascosto: sui dispositivi mobili esiste un solo livello.
- `scripts/environment/atmosphere.gd`: una sola cascata d'ombra entro 60 m, niente glow né ombre morbide; mappa ombre 2048 e filtro più semplice nelle impostazioni del progetto.
- `town_batch.gd` e `volpiano_world.gd`: arredi e cordoli divisi in blocchi spaziali da 240 m (solo i gruppi da almeno 300 istanze), così il ritaglio funziona. I nomi dei nodi dei gruppi piccoli non cambiano.
- `scripts/utilities/mesh_merge.gd`: sul profilo mobile le parti fisse di Apollo e Gino sono fuse in una mesh per materiale (ruote, sterzo, passeggeri, conducente e carico restano separati perché si muovono; vetri e parti specchiate restano separati). Apollo 469 → 97 parti, Gino 441 → 104, senza perdere triangoli. Costo al caricamento sul PC: circa 320 ms per Apollo e 120 ms per Gino (più sul telefono; l'anteprima in garage lo ripete).
- Shader (solo con Compatibility, tramite `APOLLO_LIGHT` in `noise.gdshaderinc`; Forward+ non cambia): rumore a 2 ottave invece di 4, cielo senza creste di montagna sopra 0,24 di quota, intonaco senza grana fine né rilievo, prato senza micro-rilievo e con uscite anticipate esatte fuori dal raggio di dettaglio, asfalto senza rilievo e sigillature solo entro 40 m, pavimentazione con muschio solo nelle fughe vicine. Valutazioni di rumore per pixel (conteggio statico): cielo alto 36 → 6, cielo vicino all'orizzonte 36 → 20, intonaco 19–24 → 10–13, prato vicino 31 → circa 15 e lontano 31 → 6, asfalto circa 23 → 10, pavimentazione 13 → 4–7. Il confronto delle catture prima/dopo in Compatibility mostra differenze medie di 1–2 livelli su 255 (le nuvole cambiano forma, il resto è equivalente).

**Misure sul PC** (Compatibility, profilo mobile, ombre attive, per fotogramma):

| Scena | Chiamate di disegno | Primitive |
| --- | ---: | ---: |
| Storia, prima → dopo | 2042 → 626 | 23,2 M → 2,9 M |
| Guida libera, prima → dopo | 2516 → circa 1160–1421 | 24,9 M → circa 4 M |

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

Il risultato sostiene la fluidità su questo computer nelle viste campionate. Non certifica un computer minimo, una GPU integrata, tutte le visuali o sessioni prolungate. Su hardware più lento: disattivare prima **Grafica avanzata**, poi le ombre, e misurare nuovamente. Sui PC senza Vulkan/D3D12 il motore passa automaticamente a OpenGL 3.3: verificata una cattura con `--rendering-method gl_compatibility`, senza errori di shader.

Per riprodurre:

```powershell
& '.tools/godot/Godot_v4.6.1-stable_win64_console.exe' --path . --script tests/performance_capture.gd
```

Non aggiungere `--headless` o `--fixed-fps`; chiudere altri carichi grafici rilevanti. Il test apre una finestra a 1080p e aggiorna il report locale. Ripetere sul PC di destinazione prima del rilascio Windows della Fase 7.
