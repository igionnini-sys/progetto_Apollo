# Musica di Apollo

## Colonna sonora attiva

Brani generati e forniti dall'utente in `assets/audio/songs/`. Il gioco usa direttamente gli MP3 originali, senza conversione o modifica dell'audio.

| File | Uso | Durata |
| --- | --- | --- |
| `Avvio_Gioco_Menu_Principale.mp3` | Menu, pausa e risultati | 2:33,91 |
| `1a_missione.mp3` | Missione Scuola e Parcheggio Perfetto, circuito e gite nei parchi | 3:00,23 |
| `2a_missione.mp3` | Le consegne di Gino, inclusa l'introduzione | 2:27,55 |
| `3a_missione.mp3` | Missione 3, incluso l'inizio | 2:54,29 |
| `Mission4.mp3` | Missione 4, inclusa l'introduzione | 2:56,00 |
| `Mission4_end.mp3` | Epilogo della missione 4 | 2:25,37 |
| `FreeRoaming Theme.mp3` | Guida libera - Esplora Volpiano | 2:57,92 |
| `Level end music.mp3` | Epiloghi delle missioni 1–3 | 3:01,27 |

I file sono stereo a 44.100 o 48.000 Hz. Riproduzione a ciclo continuo, dissolvenza di 0,45 secondi fra menu, guida ed epilogo anche in pausa, volume e mute condivisi in **Impostazioni > Musica**. Il brano finale ricomincia a ogni epilogo. Motore, effetti e ambiente conservano il controllo separato. Il raccordo del ciclo usa la fine e l'inizio dei file forniti.

All'avvio, `assets/Video/apollo_the_game_intro.ogv` riproduce il filmato fornito con il suo audio originale, regolato dallo stesso volume musica. È una conversione a 1280×720 Theora/Vorbis del nuovo file `apollo_intro.mp4`, conservato nella stessa cartella. L'intro si può saltare e viene mostrata una volta per avvio del gioco. Comando di conversione: `ffmpeg -i apollo_intro.mp4 -map 0:v:0 -map 0:a:0 -vf scale=1280:720 -c:v libtheora -q:v 7 -pix_fmt yuv420p -c:a libvorbis -q:a 5 apollo_the_game_intro.ogv`.

Provenienza dichiarata: generazione dell'utente; servizio e condizioni di generazione non indicati. Non viene attribuita a questi MP3 la sintesi procedurale dei vecchi generatori del progetto.

Verifiche attive: `tests/music_data_test.py` decodifica i brani e controlla durata, stereo e presenza di audio; `tests/music_test.gd` verifica selezione, epiloghi, loop, dissolvenze, pausa, ripresa e mute; `tests/intro_test.gd` verifica avvio, salto e termine del filmato; `tests/phase6_test.gd` verifica anche lo slider del volume.

## Archivio dei precedenti brani procedurali

Due temi composti e sintetizzati per APOLLO il 21 novembre 2026. Melodie originali: nessuna registrazione, campione di strumenti o servizio esterno di generazione musicale.

| Brano | Uso | Tempo | Durata | Carattere |
| --- | --- | --- | --- | --- |
| Valzer delle campanelle | Guida e cutscene | 172 BPM, 3/4 | 2:13,95 | Pianoforte brillante, salti, note acute ripetute, basso in ottave e accordi brevi |
| Apollo Arcade | Menu, pausa e risultati | 132 BPM, 4/4 | 1:56,36 | Melodia a impulsi, arpeggi, basso triangolare, cassa, rullante e charleston sintetici |

Il valzer riprende il carattere ritmico e virtuosistico della *Campanella* e del *Mephisto Waltz* di Liszt: non riproduce le loro melodie. Ha 128 battute, 2.664 eventi di nota e circa 20 attacchi al secondo fra le due mani. Tonalità principale Mi maggiore con episodi in Mi minore e accordi diminuiti. Il modello di pianoforte usa parziali smorzate, corde leggermente scordate, attacco del martelletto e riflessioni brevi, con articolazione più asciutta del precedente notturno.

Il tema arcade ha 64 battute e 2.192 eventi, con un ritornello più acuto nella seconda metà. Richiama i videogiochi anni ’80 attraverso onde a impulsi con armoniche limitate, inviluppi a gradini, basso triangolare e rumore sintetizzato per le percussioni.

Per ogni brano sono inclusi:

- `.ogg`: traccia completa stereo a 44.100 Hz, circa 1,96 MB per il valzer e 1,52 MB per il menu; riproduzione continua con code sonore riportate all'inizio del ciclo.
- `.mid`: parti intonate modificabili, con tempo e metro corretti. Il MIDI del menu conserva le note, mentre timbri chiptune e percussioni sono ricreati dal generatore.
- `.json`: provenienza, armonie, tutti gli eventi, dinamiche, tempi e misure audio.

Generatore riproducibile: `python tools/generate_soundtrack.py`. Opzioni `--track drive` e `--track menu` per rigenerare un solo tema. Richiede NumPy, SciPy e SoundFile esclusivamente per rigenerare gli asset; importa il modello pianistico da `tools/generate_piano_music.py`. Il gioco carica gli Ogg già inclusi e resta offline. Anteprime WAV di 24 secondi con dissolvenza finale in `build/verifica/`, esclusa dal versionamento. Le tracce complete non hanno la dissolvenza dell'anteprima.

Picco dei master: −1,8 dBFS. Livello RMS: circa −15,45 dBFS per il valzer, −16,32 dBFS per il menu. Entrambi i lettori continuano durante i cambi di schermata, con dissolvenza di 0,45 secondi. Il cursore **Impostazioni → Musica** e il mute regolano entrambi i temi, indipendentemente da motore, effetti e ambiente.

Il precedente `notturno-apollo.ogg`, con MIDI e partitura, rimane disponibile come alternativa non attiva. È un brano originale di 2:50,58 in 3/4 a 68 BPM, rigenerabile con `python tools/generate_piano_music.py`.

Verifiche: `tests/music_data_test.py` decodifica entrambi gli Ogg e controlla durata, stereo, margine al clipping, raccordo, MIDI e caratteristiche delle partiture. `tests/music_test.gd` controlla riproduzione, dissolvenze, mute e cambi reali fra menu, guida, pausa, ripresa e risultato. `tests/phase6_test.gd` verifica impostazioni e slider del volume insieme alle altre impostazioni del gioco.

Le descrizioni di composizione e le verifiche di partitura sopra si riferiscono agli asset storici; questi Ogg e MIDI non sono caricati dal gioco.
