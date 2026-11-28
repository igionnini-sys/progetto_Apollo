# Livello 3 - L'autolavaggio di Apollo

La precedente proposta sugli attrezzi di Mario, conservata sotto per riferimento, è stata sostituita dalla nuova missione.

Nonno e nipotina aiutano Apollo a lavarsi. Il percorso di gioco di circa 1007 m parte da Via Trento (zona Via Pasubio), prosegue verso il centro con un breve raccordo di Via Garibaldi, svolta in Via Circonvallazione e poi in Via Umberto I fino all'incrocio accanto alla chiesa dei Santi Pietro e Paolo. Le quattro soste per gli oggetti sono distribuite sul tragitto; il lavaggio avviene in un punto narrativo provvisorio vicino alla chiesa, non in un autolavaggio reale identificato.

Il tracciato segue le geometrie OSM locali. Il breve raccordo diritto da Via Trento a Via Circonvallazione percorre Via Garibaldi nel verso opposto al senso unico indicato nell'estratto OSM del 17 ottobre 2026. Il tragitto rispecchia la richiesta per il gioco e non costituisce un itinerario verificato per la circolazione reale. La sosta avviene sulla strada presso l'incrocio, fuori dalla piazza pedonale; la facciata si osserva con una vista dedicata.

Un segnale dorato indica la prossima tappa; la distanza mostrata è in linea d'aria. A ogni sosta si risolve un indovinello a scelta multipla per ottenere un oggetto: sapone, spugna, secchio d'acqua e asciugamano. I 27 indovinelli forniti dall'utente sono raccolti in `data/levels/level3_riddles.json` (tolti il n. 22 e il n. 25; gli altri tengono il numero originale): quattro diversi per ogni partita, con risposte mescolate. Il mazzo continua a ruotare tra le partite della stessa sessione. Non ci sono limiti di tempo; in caso di errore si può riprovare.

Apollo presenta macchie di pomodoro fin dalla partenza; dopo ogni indovinello risolto, il riposizionamento torna all'ultima tappa raggiunta, mentre un nuovo giro riparte da Via Trento. All'arrivo si insapona, si strofina, si sciacqua e si asciuga Apollo; il punto narrativo mostra sapone, spugna, secchio e asciugamano. Per la spugna si possono toccare le cinque macchie sul furgone o usare il pulsante alternativo, adatto anche al controller. Una telecamera mostra il furgone e gli effetti delle operazioni: macchie, schiuma, gocce e brillantezza. Al termine si sblocca l'adesivo Apollo Splendente, registrato nel salvataggio e mostrato nel menu. Gli effetti di gocce e brillantezza rispettano l'opzione Movimenti ridotti. Il percorso e le attività potranno essere ampliati in seguito.


## Verifica e limiti attuali

- Il percorso completo e' stato percorso in un test con input di guida simulati, senza teletrasporti; sono stati verificati anche gli ingombri lungo la linea centrale.
- Indovinelli, ripresa dalle tappe, lavaggio, tocchi e clic sulle macchie, cutscene, salvataggio del premio e Movimenti ridotti sono coperti dai test. Il controllo touch e' simulato e non sostituisce una prova su un dispositivo fisico.
- Il punto di lavaggio vicino alla chiesa e' immaginario; non e' stata identificata una sede reale. Le facciate e le animazioni del lavaggio restano stilizzate.
- Gli oggetti raccolti e la posizione valgono per la partita in corso: chiudendo il gioco si conserva il premio ottenuto, ma non una missione parzialmente completata. Il mazzo degli indovinelli ruota nella sessione e si reinizializza riavviando l'app.
- La strada contro il senso unico indicato nell'estratto OSM resta una scelta narrativa richiesta per il gioco, da non usare come indicazione per la circolazione reale.

---

## Proposta precedente superata

# Livello 3 · Gli attrezzi di Mario — proposta di sviluppo

Stato: **proposta, nessun codice scritto**. Le parti segnate come *ipotesi* sono mie e vanno confermate. L'unica informazione data finora è "livello 3 = attrezzi con Mario"; il resto è costruito sui sistemi già presenti nel livello 1 (portafoglio) e nel livello 2 (Gino).

## 1. Idea in breve

Apollo è il furgone di un elettricista. Mario (*ipotesi*: un artigiano amico del nonno, con un furgone o un'officina) ha bisogno di attrezzi sparsi per Volpiano prima che arrivi la pioggia. Il livello è **cooperativo e rilassato**: si ritirano gli attrezzi in più punti, si trasportano senza farli cadere e si consegnano a Mario.

Nota del 14 novembre 2026: il livello 2 è diventato a sua volta un livello di consegne (cassette di frutta di Gino). Il livello 3 deve differenziarsi, per esempio puntando sul carico da non far cadere e sulla pioggia invece che sulla raccolta per strada. Gli attrezzi dell'elettricista (forbici, trapano, multimetro, batteria, guanti) restano il carico da proteggere. Tono: gentile, adatto a una bambina, senza punizioni lunghe.

## 2. Meccaniche (*ipotesi*)

- **Tappe di ritiro**: 4 punti sul percorso (per esempio ferramenta, magazzino, cantiere, casa di un amico). A ogni punto ci si ferma sul cerchio, come nelle soste della Missione Scuola, e si carica un attrezzo.
- **Carico stabile**: un indicatore mostra quanto sono ben legati gli attrezzi. Dossi, frenate brusche e curve veloci lo abbassano un po'; a zero cade un attrezzo, che si raccoglie tornando indietro di pochi metri. Nessun fallimento: al massimo si perde tempo.
- **Guida gentile premiata**: la guida dolce ricarica l'indicatore. È coerente con "Guida tranquilla" e con la medaglia "Pilota gentile".
- **Consegna a Mario**: sosta finale precisa nel cerchio davanti all'officina. Stelle in base a attrezzi consegnati, soste precise e nessun attrezzo caduto.
- **Meteo**: nuvole che si scuriscono lungo il percorso, con pioggia leggera solo negli ultimi metri. Pura atmosfera; con "Movimenti ridotti" niente gocce animate.
- **Mario**: personaggio con battute ai ritiri e alla consegna, come Gino. Se è un furgone, modello originale in stile cartoon.

## 3. Zona e percorso (*da decidere con gli screenshot*)

Proposta: partire dal centro di Volpiano e arrivare vicino alla ferramenta lungo la SP39 (nelle tue foto si vede "Ferramenta" a Via Torino/SP39), così il livello riusa il tratto già costruito per la gara ma in senso inverso e con soste. Serve almeno una zona nuova: servono foto di 3 o 4 vie secondarie con ingressi per le soste. Il percorso va generato con uno script come `tools/build_race_route.py`.

## 4. Riuso del codice

| Esistente | Uso nel livello 3 |
|---|---|
| `story_mission.gd` | soste sui cerchi, stelle, dialoghi agli eventi |
| `fruit_crate.gd`, `delivery_stop.gd`, `delivery_mission.gd` | carico sul tetto, punti di ritiro/consegna e cerchi da raggiungere andando piano (livello 2) |
| `vehicle_effects.gd` | stato di carico instabile (rallentamento leggero, mai stordimento) |
| `dialogue_player.gd`, `gino.json` | nuove battute di Mario in `data/dialogue/` |
| `save_store.gd` | stelle del livello, nuovi traguardi, record |
| cutscene 3D di `main.gd` | presentazione di Mario |

Nuovi moduli previsti: `tool_mission.gd`, `cargo_stability.gd`, `mario_van.gd` (se Mario è un veicolo), `data/levels/level3_tools.json`, `tools/build_tools_route.py`.

## 5. Fasi

| Fase | Contenuto | Verifica |
|---|---|---|
| L3-0 | Scelta del percorso e delle 4 soste dagli screenshot, script di generazione | Percorso percorribile, soste raggiungibili senza manovre difficili |
| L3-1 | Missione a soste con carico: ritiro e consegna | Test da riga di comando: tappe in ordine, consegna finale |
| L3-2 | Carico stabile: indicatore, caduta e recupero degli attrezzi | Test su dosso/frenata: l'indicatore scende, nessun blocco |
| L3-3 | Mario: modello, presentazione 3D, dialoghi | Cattura del modello e dei dialoghi |
| L3-4 | Meteo leggero e rifiniture audio | Rispetto di "Movimenti ridotti"; benchmark a 1080p |
| L3-5 | Stelle, traguardi, salvataggio, documentazione | Test dei salvataggi e dei dialoghi |

## 6. Cosa mi serve da te

1. **Chi è Mario?** Un furgone come Gino, un artigiano a piedi, un'officina? E che rapporto ha con Apollo e con il nonno?
2. **Gli attrezzi**: ti va bene "ritirare e consegnare" con il carico che può cadere, oppure preferisci un altro tipo di gioco (per esempio riparare qualcosa con Apollo)?
3. **Zona e soste**: screenshot delle vie e dei luoghi per i 4 ritiri e per l'officina.
4. **Difficoltà**: tutta tranquilla (nessuna perdita) o con un po' di tensione?
5. **Cutscene**: lo stesso stile del livello 2 (inquadrature 3D)?

## 7. Rischi

- **Carico che cade**: se è fastidioso, si lascia solo l'indicatore e la caduta diventa solo un effetto.
- **Soste su strade strette**: i cerchi vanno messi dove si può fermare senza ostacoli.
- **Troppo simile alla Missione Scuola**: differenziare con carico, meteo e il personaggio di Mario.
