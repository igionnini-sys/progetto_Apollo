# Cutscene

Stato: introduzioni illustrate per i livelli 1 e 2, quattro immagini ciascuna; epiloghi illustrati della Missione Scuola e delle consegne di Gino, due immagini ciascuno. Il livello 3 e lo speciale di Natale hanno introduzioni ed epiloghi illustrati.

## Cutscene illustrate

Le dodici immagini sono in `assets/cutscenes/`, generate e ritoccate con lo strumento integrato `image_gen` in stile film d'animazione. La revisione del 7 novembre 2026 usa le fotografie fornite dall'utente per avvicinare Ludovica, il nonno e la casa ai riferimenti reali. Ludovica ha il caschetto castano e l'abbigliamento scolastico; il nonno è calvo con baffi e pizzetto bianchi, senza occhiali sul viso. Le scene di casa riprendono facciata arancione, scala esterna, persiane marroni, cancello grigio, pilastri in mattoni e palme. Le scene in paese conservano la propria ambientazione.

Prompt completi, provenienza e risoluzione effettiva di ciascun file sono registrati in `assets/cutscenes/GENERATION.json`; le immagini conservano la risoluzione nativa senza ingrandimenti artificiali. Una copia locale delle immagini precedenti è in `build/verifica/cutscene-originali-20261107/` (esclusa dal versionamento).

Livello 1: risveglio di Apollo, carezza sul cruscotto, gatte con il portafoglio, partenza. Livello 2: arrivo di Gino, Gino mostra un mandarino al nonno e alla nipotina accanto ai furgoni parcheggiati, Gino che porta mele verdi al portellone posteriore del Fiorino e il nonno che carica Apollo dalla porta laterale scorrevole, accanto alla nipotina, con scala, cavi e attrezzi da elettricista nel vano, partenza affiancata.

Epilogo del livello 2: nella scena della mela il Fiorino sullo sfondo ha la fiancata chiusa e il faro anteriore corretto (revisione del 5 dicembre con `image_gen`). Gino, il nonno e Ludovica condividono una mela; poi compare Apollo sporco di pomodoro: una cassetta si è rotta sul tetto e la nipotina annuncia «Prossima missione: laviamo Apollo!». Entrambe le varianti del risultato mostrano la scena e aspettano **Avanti** prima dei risultati. Il risultato viene salvato all'arrivo; la musica della missione continua fino al termine del dialogo.

Epilogo del livello 1 (21 novembre): `level1-05-saluto-ludo.png` mostra il nonno e Ludo che si salutano al cancello della scuola; `level1-06-passaggio-gatte.png` mostra le due gatte, tigrata e tartarugata, che salgono dalla portiera passeggero aperta per farsi dare un passaggio a casa. Le nuove immagini riprendono gli asset esistenti e il riferimento locale del volto del nonno, a risoluzione nativa 1672×941. Le prime cinque battute mostrano l'arrivo, il risultato del portafoglio e poi il saluto, che chiude ogni variante del risultato: così la nipotina parla prima di entrare a scuola. Dalla sesta compare la seconda immagine con le tre battute `ending_cats`, per tutti i risultati. Il giocatore avanza con **Avanti**; la medaglia è assegnata già all'arrivo. Il contatore usa il numero effettivo di immagini.

Revisione della scuola dalle cinque fotografie dell'utente (21 novembre): nelle due immagini dell'epilogo il precedente edificio generico è sostituito dal plesso basso in mattoni, con portico, tetti metallici chiari, finestre a nastro, vetrata d'ingresso, ringhiere a onde e insegna verde **BENVENUTI**. Nonno, Ludo, gatte e Apollo mantengono le pose delle scene originali. Modifiche con lo strumento integrato `image_gen`; prompt completi e cronologia in `GENERATION.json`, copie precedenti in `build/verifica/scuola-prima-foto-20261121/`. Il modello 3D usa le stesse fotografie come riferimento architettonico.

Nella prima immagine della presentazione del livello 2, Gino saluta il nonno e la nipotina accanto a molte cassette di frutta; Apollo e il Fiorino sono parcheggiati con le portiere chiuse. L'illustrazione ? stata rivista il 5 dicembre con `image_gen`; la versione precedente resta in `assets/cutscenes/level2-01-gino-cassette.png`.

Revisione dell'8 novembre: nella scena delle gatte, nonno e Ludovica sono a figura intera dentro il cancello, con proporzioni coerenti rispetto a recinzione, casa e furgone. La versione precedente è conservata in `build/verifica/cutscene-proporzioni-20261108/`.

Ulteriore revisione dell'8 novembre: nuove fotografie del nonno guidano un ritocco del volto nelle otto illustrazioni, con proporzioni meno caricaturali e baffi/pizzetto grigi con parti più scure. Il riferimento del volto da tre angolazioni e le copie precedenti sono in `build/verifica/nonno-somiglianza-20261108/`; il riferimento è generato, mentre le fotografie originali restano escluse dagli asset. Ludovica e le proporzioni della scena delle gatte sono conservate.

Il campo facoltativo `image` di ogni inquadratura indica una texture. Lo slideshow segue le battute con **Avanti** e **Si parte!**, con dissolvenza di 0,35 s fra le immagini. Non ha avanzamento automatico: la lettura resta al ritmo del giocatore. Con **Movimenti ridotti** il cambio è immediato. L'immagine mantiene le proporzioni e copre il viewport; l'HUD di guida è nascosto e i dialoghi occupano una fascia inferiore. Alla guida l'HUD viene ripristinato. Texture caricate a richiesta e rilasciate alla chiusura della scena.

Il campo facoltativo `dialogue_layout: "side"` sposta il pannello a destra nelle immagini degli attrezzi e delle gatte che salgono su Apollo, lasciando visibili cassetta, gradino e passeggeri; le altre immagini usano la fascia inferiore.

Senza `image`, oppure se la risorsa non esiste, resta disponibile la camera 3D. Immagini e personaggi illustrati non cambiano automaticamente con i profili personali locali; i titoli invece accettano gli stessi segnaposto delle battute (`{granddaughter}`, `{cats}`, `{grandmother}`), così nella versione pubblica non compaiono nomi personali. Volti e casa sono adattamenti stilizzati delle fotografie, con proporzioni e disposizione interpretative; non sono scansioni o ricostruzioni metriche. Le fotografie originali non sono incluse negli asset del gioco.

## Come funziona

`scripts/gameplay/cutscene_player.gd` crea una `Camera3D` e la muove per ogni inquadratura da `from` a `to` (easing sinusoidale), guardando da `look` a `look_to`. Posizioni e sguardi sono **relativi a un'àncora**: x = destra, y = alto, -z = davanti. `main.gd` fornisce le àncore in `cutscene_anchors()`:

| Àncora | Significato |
|---|---|
| `apollo` | trasformazione di Apollo |
| `gino` | trasformazione di Gino (solo livello 2) |
| `grid` | punto a metà fra Apollo e Gino, orientato come Apollo (solo livello 2) |
| `school` | posizione della scuola, assi del mondo (solo storia scolastica) |
| `church` | chiesa dei Santi Pietro e Paolo (solo lavaggio) |
| `gift` | a metà fra Babbo Natale e le gomme in regalo, con la vista libera (solo finale di Natale) |

Campi di un'inquadratura: `id`, `anchor`, `from`, `to` (facoltativo), `look`, `look_to` (facoltativo), `fov`, `duration` (s), `h_offset` (sposta il soggetto di lato, come nella vista cabina) e, in modalità `lines`, `from_line`.

Modalità: `lines` cambia inquadratura quando il dialogo raggiunge `from_line` (il giocatore legge a suo ritmo, la camera aspetta); `timed` fa scorrere le inquadrature da sole. Con "Movimenti ridotti" la camera resta sul punto di partenza. `dialogue_tail` documenta la sequenza aggiunta dopo il dialogo dipendente dal risultato; `main.gd` la passa come terzo argomento a `dialogue.begin()`.

## Scene

| Id | Quando | Modalità | Dialogo |
|---|---|---|---|
| `level1_intro` | avvio della Missione Scuola | lines, 4 immagini | `intro` (11 battute) |
| `level1_outro` | arrivo a scuola | lines, 2 immagini | `ending` (2) + 3 battute fra portafoglio e saluto + `ending_cats` (3) |
| `level2_intro` | prima delle consegne con Gino | lines, 4 immagini | `delivery_intro` (7) |
| `level2_outro_all` / `level2_outro_some` | arrivo in Via Pinetti (tutte le consegne / non tutte) | lines, 2 immagini | `delivery_ending` (3), poi risultati |

## Limiti noti e idee

- Le quote e le distanze delle inquadrature sono stime verificate con le catture di `tests/cutscene_capture.gd`; fuori dalla partenza di casa (dati locali) alcune inquadrature esterne possono attraversare recinzioni o edifici. Se capita, spostare `from`/`to` nel JSON.
- Verifica: `tests/cutscene_test.gd` e `tests/cutscene_data_test.py` (compresi file PNG e dimensioni); catture di ogni inquadratura con `tests/cutscene_capture.gd -- l1|l2` in `build/verifica/cutscene-*.png`. Il Livello 1 usa la sosta finale reale per l'epilogo.
- Se mancano le illustrazioni dell'epilogo della scuola, il ripiego 3D non anima saluti e gatte; il cilindro azzurro della sosta può tingere le inquadrature ravvicinate.
- Le illustrazioni sono statiche. Nelle inquadrature 3D non ci sono animazioni dei personaggi: nonno e nipotina sono modelli seduti nella cabina.
- Possibili passi successivi: tasto per saltare le scene già viste e titoli di livello a inizio scena.

## Livello 3 - L'autolavaggio

`level3_intro` riprende il furgone sporco dopo le consegne di Gino: quattro inquadrature e sei battute introducono i quattro oggetti e la partenza da Via Trento. `level3_outro` mostra Apollo pulito, ricorda il lavaggio e saluta vicino alla chiesa: cinque battute precedono il premio finale. Le immagini sono statiche, i dialoghi avanzano al ritmo del giocatore e Movimenti ridotti ferma il movimento della camera e le dissolvenze. Le scene non animano i personaggi 3D.

I dialoghi sono in `data/dialogue/wash.json` e le inquadrature in `data/cutscenes/level3.json`. I due nuovi PNG sono stati generati con lo strumento integrato `image_gen`, usando come riferimenti illustrazioni del gioco gia' presenti; la chiesa dell'immagine finale e' una rappresentazione stilizzata. Provenienza e dimensioni in `assets/cutscenes/LEVEL3_GENERATION.md`.

Aggiornamento del 30 novembre 2026: la missione 3 usa quattro immagini nell'introduzione e tre nell'epilogo, includendo l'occorrente, il lavaggio e un saluto vicino alla chiesa. La missione di Natale racconta il dispetto di Grimi, l'atterraggio in giardino, il risveglio di Apollo e il ritorno da Babbo Natale con quattro immagini introduttive e due finali. Le nuove immagini sono state create con `image_gen` integrato dalle illustrazioni esistenti; Ludovica indossa pantaloni. Il cambio d'immagine segue le battute.

Aggiornamento del 1 dicembre 2026: nella missione 3 l'immagine dell'occorrente accompagna la battuta in cui la nipotina elenca gli attrezzi. Nell'epilogo di Natale, dopo le due immagini, l'inquadratura 3D `regalo_per_apollo` mostra Babbo Natale e le quattro gomme in regalo. Usa l'àncora `gift`, calcolata da `main.gd` a metà fra i due e ruotata finché nessun muro copre la vista. La stessa inquadratura resta nella schermata finale.

Aggiornamento del 5 dicembre 2026: nell'introduzione di Natale Ludo invita anche il fratellino Fefo. Un'illustrazione mostra i due bambini e il nonno con una nuvoletta che contiene una fetta di panettone; nella successiva immagine della partenza Fefo è con loro su Apollo. Le immagini della partenza e le due del ritorno sono state aggiornate con `image_gen` integrato usando le fotografie fornite dall'utente come riferimento per l'aspetto di Fefo. Le foto non sono incluse nel gioco. Le scene sono statiche; l'ultima inquadratura rimane una vista 3D di Babbo Natale e delle gomme, e il modello 3D della cabina non è stato modificato.

Revisione successiva: il modello 3D di Babbo Natale e il regalo delle gomme sono stati rimossi. Babbo Natale rimane nelle illustrazioni e nei dialoghi della storia. Il finale si conclude con una nuova illustrazione in casa: Ludo mostra l'olio motore per Apollo, decorato con un fiocco; Fefo tende le mani verso la confezione e il nonno allunga la mano verso il panettone. Le illustrazioni natalizie con la famiglia sono state aggiornate con maglioni festivi e pantaloni, tramite `image_gen` integrato; i modelli 3D degli occupanti non sono stati modificati. La schermata del risultato nomina il nuovo regalo.

La scena del risveglio di Natale è stata corretta con `image_gen`: Ludo accarezza la portiera passeggero chiusa di Apollo, senza mostrare la precedente plancia collocata erroneamente sul sedile. L'immagine originale resta disponibile come `level4-19-risveglio-natale.png`.
