"""Original energetic piano waltz for driving, and 1980s chiptune menu music.

Offline composition and synthesis. numpy, scipy and soundfile are regeneration
dependencies only. The game streams the supplied Ogg files without Python.
"""
from __future__ import annotations

import argparse
from dataclasses import asdict
import json
import math
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

from generate_piano_music import Note, RATE, ROOT, piano_key, write_midi

SEED = 20261122
DRIVE_BPM = 172
MENU_BPM = 132
# The bell-carrier note belongs to the chord. Everything is an original phrase.
CHORDS = {
    'E': (40, [64, 68, 71], 88), 'B/D#': (39, [63, 66, 71], 90),
    'C#m': (37, [61, 64, 68], 92), 'G#m': (44, [59, 63, 68], 87),
    'A': (45, [61, 64, 69], 88), 'E/G#': (44, [59, 64, 68], 88),
    'F#m': (42, [61, 66, 69], 90), 'B7': (35, [63, 66, 69], 90),
    'Em': (40, [64, 67, 71], 91), 'E7': (40, [62, 68, 71], 92),
    'Am': (45, [60, 64, 69], 93), 'Adim': (45, [60, 63, 66], 90),
    'G': (43, [59, 62, 67], 91), 'D#dim': (39, [60, 63, 66], 90),
    'A7': (45, [61, 64, 67], 91), 'F#7': (42, [61, 64, 70], 94),
}
HARMONY_A = ['E', 'B/D#', 'C#m', 'G#m', 'A', 'E/G#', 'F#m', 'B7',
             'E', 'E7', 'A', 'Adim', 'E/G#', 'F#7', 'B7', 'E']
HARMONY_B = ['Em', 'B7', 'Em', 'E7', 'Am', 'Adim', 'B7', 'B7',
             'G', 'D#dim', 'Em', 'A7', 'F#7', 'B7', 'B7', 'B7']
MOTIFS = [
    [80,83,85,83,80,78], [78,75,78,83,81,78],
    [80,76,80,85,83,80], [75,80,83,80,78,75],
    [81,80,76,81,85,83], [80,83,88,83,80,76],
    [78,81,85,81,78,76], [78,75,71,75,78,81],
    [83,80,76,80,83,88], [80,83,86,83,80,76],
    [85,81,76,81,85,88], [84,81,78,75,78,81],
    [83,80,76,80,83,80], [82,78,76,73,76,78],
    [83,81,78,75,78,83], [88,83,80,76,80,83],
]


def drive_score():
    rng = np.random.default_rng(SEED)
    harmony = HARMONY_A * 2 + HARMONY_B + HARMONY_A + HARMONY_B + HARMONY_A * 3
    beat = 60 / DRIVE_BPM
    notes = []
    def add(bar, offset, pitch, velocity, length, hand):
        jitter = rng.uniform(-.003, .003) if offset else 0
        notes.append(Note(max(0., (bar*3+offset)*beat+jitter), length*beat,
                          pitch, float(np.clip(velocity+rng.uniform(-.025,.025),.1,.98)), hand))
    for bar, chord_name in enumerate(harmony):
        bass, chord, bell = CHORDS[chord_name]
        phrase = bar % 16
        # A physical, clear oom-pah-pah: octave bass followed by two short chord attacks.
        add(bar, 0, bass, .88, .62, 'bass')
        add(bar, .018, bass+12, .69, .55, 'bass')
        for pulse in [1,2]:
            for i,pitch in enumerate(chord):
                add(bar, pulse+i*.014, pitch, .57 if pulse==1 else .65, .33, 'chord')
        if bar % 4 == 3:
            add(bar, 2.5, bass+7, .54, .35, 'bass')
        motif = MOTIFS[phrase]
        if chord_name in ('Em','Am','G'):
            motif = [p-1 if p % 12 in (8,1) else p for p in motif]
        # Bell repetitions interleaved with wide jumps: a brisk virtuoso right hand.
        for i in range(12):
            offset = i * .25
            if phrase in (7,14) and bar % 32 >= 16:
                pitch = [83,84,85,86,87,88,87,86,85,84,83,81][i]
                hand = 'melody'
            elif i % 2 == 0:
                pitch, hand = bell, 'bell'
            else:
                pitch, hand = motif[i//2], 'melody'
            add(bar, offset+.025, pitch, (.60 if hand=='bell' else .82), .20 if hand=='bell' else .24, hand)
        # Octave accents and grace flashes at the ends of four-bar phrases.
        if phrase in (3,11,15):
            add(bar, 0.025, motif[0]-12, .61, .44, 'inner')
        if phrase in (7,15):
            for i,pitch in enumerate(chord):
                add(bar, 2.75+i*.018, pitch+12, .65, .24, 'inner')
    return notes, harmony, len(harmony)*3*beat


def finish_mix(mix, frames, piano=False):
    # Fold all resonances, room and echo tails to the beginning for a continuous loop.
    result = mix[:frames].copy()
    for start in range(frames, len(mix), frames):
        tail = mix[start:start+frames]
        result[:len(tail)] += tail
    sos = signal.butter(2, [32, 10500 if piano else 8600], btype='bandpass', fs=RATE, output='sos')
    pad = RATE // 2
    result = signal.sosfilt(sos, np.concatenate([result[-pad:],result]), axis=0)[pad:]
    result = np.tanh(result * (1.65 if piano else 1.15)).astype(np.float32)
    result *= 10**(-1.8/20) / np.max(np.abs(result))
    return result


def render_drive(notes, duration):
    frames = round(duration*RATE)
    mix = np.zeros((frames+RATE*3,2),np.float32)
    gains = {'bass':.40, 'chord':.21, 'bell':.31, 'melody':.48, 'inner':.22}
    for i,note in enumerate(notes):
        base = piano_key(note.pitch, True)
        release = .095 if note.hand=='bass' else .055
        count = min(len(base),round((note.duration+release*5)*RATE))
        voice = base[:count].copy()
        t = np.arange(count)/RATE
        voice *= np.exp(-np.maximum(t-note.duration,0)/release).astype(np.float32)
        pan = float(np.clip((note.pitch-65)/100,-.32,.34))
        gain = gains[note.hand]*note.velocity**1.15
        start = round(note.start*RATE)
        mix[start:start+count,0] += voice*gain*math.sqrt((1-pan)/2)
        mix[start:start+count,1] += voice*gain*math.sqrt((1+pan)/2)
        if i % 600 == 0: print(f'Piano brillante: {i}/{len(notes)} note',flush=True)
    piano_key.cache_clear()
    # Short, bright room; rhythmic attacks remain forward and dry.
    for channel in (0,1):
        dry = mix[:,channel].copy()
        for delay,gain in [(.021,.12),(.039,.08),(.067,.05),(.113,.03)]:
            shift = round((delay+channel*.002)*RATE)
            mix[shift:,channel] += dry[:-shift]*gain
    return finish_mix(mix,frames,piano=True)


MENU_MELODY = [
    [(76,.5),(80,.5),(83,1),(88,.5),(87,.5),(83,1)],
    [(85,.5),(83,.5),(80,.5),(76,.5),(78,1),(80,1)],
    [(81,.5),(85,.5),(88,1),(85,.5),(83,.5),(81,1)],
    [(78,.5),(81,.5),(83,.5),(87,.5),(None,.5),(83,.5),(78,1)],
    [(76,.5),(80,.5),(83,.5),(88,.5),(92,1),(88,1)],
    [(87,.5),(88,.5),(85,1),(83,.5),(80,.5),(76,1)],
    [(81,.5),(80,.5),(78,.5),(76,.5),(78,1),(81,1)],
    [(83,.5),(81,.5),(78,.5),(75,.5),(71,1),(None,1)],
]


def menu_score():
    beat = 60/MENU_BPM
    harmony = (['E','C#m','A','B7']*4 + ['A','F#m','C#m','B7']*4)*2
    notes=[]
    def add(bar,offset,pitch,vel,length,hand):
        notes.append(Note((bar*4+offset)*beat,length*beat,pitch,vel,hand))
    for bar,name in enumerate(harmony):
        bass,chord,_ = CHORDS[name]
        b=0.
        for pitch,length in MENU_MELODY[bar%8]:
            if pitch is not None:
                # A second, brighter refrain gives the 64-bar loop a clear arc.
                shift = 0 if bar<32 or bar%8<4 else 12
                add(bar,b,min(96,pitch+shift),.75,length*.78,'pulse')
            b+=length
        for i in range(8):
            pitch=chord[[0,1,2,1][i%4]]+12
            add(bar,i*.5,pitch,.26,.22,'arp')
        for i,offset in enumerate([0,.75,1.5,2,2.75,3.5]):
            add(bar,offset,bass+[0,12,7,12,0,7][i],.65,.33,'triangle')
        for pulse in range(4):
            add(bar,pulse,36,.88,.28,'kick')
        for pulse in [1,3]:
            add(bar,pulse,38,.63,.26,'snare')
        for pulse in range(8):
            add(bar,pulse*.5,42,.30 if pulse%2 else .21,.12,'hat')
        if bar%8==7:
            for offset in [3.25,3.5,3.75]:add(bar,offset,38,.38,.17,'snare')
    return notes,harmony,len(harmony)*4*beat


def chip_voice(note):
    tail=.035
    count=round((note.duration+tail)*RATE)
    t=np.arange(count)/RATE
    f=440*2**((note.pitch-69)/12)
    voice=np.zeros(count,np.float64)
    if note.hand in ('pulse','arp'):
        duty=.25 if note.hand=='pulse' else .125
        phase=2*np.pi*f*t
        if note.hand=='pulse':
            phase += .065*np.sin(2*np.pi*5.8*t)*np.clip((t-.12)*8,0,1)
        for harmonic in range(1,min(36,int(RATE*.43/f))+1):
            amplitude=2*math.sin(np.pi*harmonic*duty)/(np.pi*harmonic)
            voice+=amplitude*np.cos(harmonic*phase-np.pi*harmonic*duty)
    elif note.hand=='triangle':
        for harmonic in range(1,24,2):
            if harmonic*f>RATE*.43:break
            voice+=(-1)**((harmonic-1)//2)*np.sin(2*np.pi*f*harmonic*t)/harmonic**2
    elif note.hand=='kick':
        phase=2*np.pi*(49*t+100*.025*(1-np.exp(-t/.025)))
        voice=(np.sin(phase)+.17*np.sin(phase*3))*np.exp(-t*22)
    else:
        rng=np.random.default_rng(SEED+int(note.start*1000)+note.pitch)
        noise=rng.choice([-1.,1.],size=count)
        if note.hand=='snare':
            voice=signal.sosfilt(signal.butter(2,[900,6500],btype='bandpass',fs=RATE,output='sos'),noise)*np.exp(-t*25)
            voice+=.18*np.sin(2*np.pi*185*t)*np.exp(-t*40)
        else:
            voice=signal.sosfilt(signal.butter(2,4200,btype='highpass',fs=RATE,output='sos'),noise)*np.exp(-t*70)
    envelope=np.minimum(t/.002,1)*np.exp(-np.maximum(t-note.duration,0)/.009)
    if note.hand in ('pulse','arp','triangle'):
        envelope*=np.where(t<note.duration,.90-.20*t/max(note.duration,.01),1)
        envelope=np.floor(envelope*15)/15
    return (voice*envelope).astype(np.float32)


def render_menu(notes,duration):
    frames=round(duration*RATE)
    mix=np.zeros((frames+RATE,2),np.float32)
    gains={'pulse':.31,'arp':.20,'triangle':.32,'kick':.40,'snare':.20,'hat':.12}
    for i,note in enumerate(notes):
        voice=chip_voice(note)*gains[note.hand]*note.velocity
        pan=-.22 if note.hand=='arp' else .08 if note.hand=='pulse' else 0
        start=round(note.start*RATE)
        end=min(len(mix),start+len(voice))
        mix[start:end,0]+=voice[:end-start]*math.sqrt((1-pan)/2)
        mix[start:end,1]+=voice[:end-start]*math.sqrt((1+pan)/2)
        if i%800==0:print(f'Menu arcade: {i}/{len(notes)} eventi',flush=True)
    # Minimal stereo slap echo, retaining the crisp sound of early game hardware.
    shift=round(.113*RATE)
    mix[shift:,1]+=mix[:-shift,0]*.045
    return finish_mix(mix,frames)


def export(stem,title,notes,harmony,samples,bpm,meter,preview_dir):
    with sf.SoundFile(stem.with_suffix('.ogg'),mode='w',samplerate=RATE,channels=2,
                      format='OGG',subtype='VORBIS') as out:
        for start in range(0,len(samples),RATE):out.write(samples[start:start+RATE])
    pitched=[n for n in notes if n.hand not in ('kick','snare','hat')]
    write_midi(stem.with_suffix('.mid'),pitched,len(samples)/RATE,bpm=bpm,beats=meter)
    preview=samples[:RATE*24].copy()
    preview[-RATE:]*=np.linspace(1,0,RATE,dtype=np.float32)[:,None]
    with sf.SoundFile(preview_dir/(stem.name+'-anteprima.wav'),mode='w',samplerate=RATE,
                      channels=2,subtype='PCM_16') as out:
        for start in range(0,len(preview),RATE):out.write(preview[start:start+RATE])
    metadata={'title':title,'date':'2026-11-21','tempo_bpm':bpm,'meter':f'{meter}/4',
              'method':'Original composition and offline procedural synthesis',
              'provenance':'Original melodies and performance; no samples, recordings or external generation service',
              'duration_seconds':len(samples)/RATE,'sample_rate':RATE,'channels':2,
              'bars':len(harmony),'note_count':len(notes),'events_per_second':len(notes)/(len(samples)/RATE),
              'peak_dbfs':float(20*np.log10(np.abs(samples).max())),
              'rms_dbfs':float(20*np.log10(np.sqrt(np.mean(samples.astype(np.float64)**2)))),
              'loop_seam_step':float(np.max(np.abs(samples[-1]-samples[0]))),
              'generator':'tools/generate_soundtrack.py','harmony':harmony,'notes':[asdict(n) for n in notes]}
    stem.with_suffix('.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(f'{title}: {len(samples)/RATE:.2f}s, {len(notes)} eventi, RMS {metadata["rms_dbfs"]:.2f} dBFS',flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--track',choices=['all','drive','menu'],default='all')
    parser.add_argument('--output-dir',type=Path,default=ROOT/'assets/audio')
    parser.add_argument('--preview-dir',type=Path,default=ROOT/'build/verifica')
    args=parser.parse_args()
    args.output_dir.mkdir(parents=True,exist_ok=True)
    args.preview_dir.mkdir(parents=True,exist_ok=True)
    if args.track in ('all','drive'):
        notes,harmony,duration=drive_score()
        samples=render_drive(notes,duration)
        export(args.output_dir/'valzer-campanelle','Valzer delle campanelle',notes,harmony,
               samples,DRIVE_BPM,3,args.preview_dir)
        del samples
    if args.track in ('all','menu'):
        notes,harmony,duration=menu_score()
        samples=render_menu(notes,duration)
        export(args.output_dir/'apollo-arcade-menu','Apollo Arcade',notes,harmony,
               samples,MENU_BPM,4,args.preview_dir)


if __name__=='__main__':main()
