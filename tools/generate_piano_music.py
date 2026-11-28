"""Compose/render APOLLO's original romantic piano loop, entirely offline.

Requires numpy, scipy and soundfile only for regeneration. The game streams the
included Ogg file and does not need Python, a network service or a soundfont.
No recordings, sampled instruments or melodies from existing compositions.
"""
from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
from functools import lru_cache
import json
import math
from pathlib import Path
import struct

import numpy as np
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
RATE = 44100
BPM = 68
BEATS = 3
SEED = 20261121
TITLE = "Notturno per Apollo"

# MIDI spelling: C4 = 60. Db major, with a Bb minor middle section.
CHORDS = {
    'Dbmaj9': (37, [56, 61, 65, 68, 75]),
    'Ab/C': (48, [55, 60, 63, 68, 72]),
    'Bbm9': (34, [53, 56, 61, 65, 72]),
    'Fm/Ab': (44, [53, 56, 60, 65, 68]),
    'Gbmaj9': (42, [53, 58, 61, 65, 68]),
    'Db/F': (41, [56, 61, 65, 68, 73]),
    'Ebm9': (39, [54, 58, 61, 65, 70]),
    'Ab7': (44, [54, 60, 63, 68, 72]),
    'F7/A': (45, [53, 57, 60, 63, 69]),
    'Bbm/Ab': (44, [53, 56, 58, 61, 65]),
    'Gbmaj7': (42, [54, 58, 61, 65, 70]),
    'Ebm/Gb': (42, [54, 58, 63, 66, 70]),
    'Db6': (37, [56, 58, 61, 65, 68]),
    'Dbmaj7': (37, [56, 60, 61, 65, 68]),
    'C_halfdim': (36, [51, 54, 58, 60, 63]),
    'F7': (41, [53, 57, 60, 63, 69]),
    'Ddim7': (38, [53, 56, 59, 62, 65]),
    'Ab13': (44, [54, 58, 60, 63, 65]),
}
HARMONY_A = ['Dbmaj9', 'Ab/C', 'Bbm9', 'Fm/Ab', 'Gbmaj9', 'Db/F', 'Ebm9', 'Ab7',
             'Dbmaj9', 'F7/A', 'Bbm9', 'Bbm/Ab', 'Gbmaj7', 'Ebm/Gb', 'Ab7', 'Db6']
HARMONY_B = ['Bbm9', 'Ebm9', 'Ab7', 'Dbmaj7', 'Gbmaj9', 'C_halfdim', 'F7', 'Bbm9',
             'Gbmaj7', 'Ddim7', 'Ebm9', 'Ab13', 'Fm/Ab', 'Gbmaj7', 'Ab7', 'Ab7']
# Hand-composed cantabile phrases: (pitch, duration in quarter-note beats).
MELODY_A = [
    [(77, 1.5), (75, .5), (73, 1)], [(72, 1), (75, 1), (80, 1)],
    [(77, 1), (75, .5), (73, .5), (72, 1)], [(68, 2), (72, 1)],
    [(70, 1), (73, 1), (77, 1)], [(80, 1.5), (77, .5), (73, 1)],
    [(75, 1), (77, 1), (78, 1)], [(77, 1.5), (75, .5), (72, 1)],
    [(73, 2), (77, 1)], [(75, 1), (72, 1), (69, 1)],
    [(70, 1.5), (73, .5), (77, 1)], [(75, 1), (73, 1), (72, 1)],
    [(70, 1), (77, 1), (80, 1)], [(78, 1.5), (77, .5), (75, 1)],
    [(73, 1), (72, 1), (70, 1)], [(68, 2), (None, 1)],
]
MELODY_B = [
    [(77, 1.5), (73, .5), (70, 1)], [(75, 1), (78, 1), (77, 1)],
    [(75, 1), (72, 1), (70, 1)], [(68, 2), (73, 1)],
    [(77, 1), (78, .5), (80, .5), (82, 1)], [(79, 1), (78, 1), (75, 1)],
    [(77, 1.5), (75, .5), (69, 1)], [(70, 2), (77, 1)],
    [(78, 1.5), (77, .5), (73, 1)], [(74, 1), (77, 1), (80, 1)],
    [(78, 1), (75, 1), (70, 1)], [(72, 1.5), (75, .5), (77, 1)],
    [(80, 1), (77, 1), (75, 1)], [(78, 1), (77, 1), (73, 1)],
    [(72, 1.5), (70, .5), (68, 1)], [(75, 1), (72, 1), (68, 1)],
]


@dataclass(frozen=True)
class Note:
    start: float
    duration: float
    pitch: int
    velocity: float
    hand: str


def compose() -> tuple[list[Note], list[str], float, list[float]]:
    rng = np.random.default_rng(SEED)
    harmony = HARMONY_A + HARMONY_A + HARMONY_B + HARMONY_A
    lengths = [BEATS * 60 / BPM * (1 + .025 * math.sin(i * math.pi / 8)
               + (.055 if i % 8 == 7 else 0)) for i in range(64)]
    starts = np.r_[0.0, np.cumsum(lengths)]
    notes: list[Note] = []

    def add(bar: int, beat: float, pitch: int, velocity: float, hand: str,
            held_beats: float | None = None):
        seconds_per_beat = lengths[bar] / BEATS
        jitter = float(rng.uniform(-.008, .008)) if beat > 0 else .0
        start = float(starts[bar] + beat * seconds_per_beat + jitter)
        held = ((BEATS - beat) if held_beats is None else held_beats) * seconds_per_beat
        notes.append(Note(max(0., start), max(.08, held + .08), pitch,
                          float(np.clip(velocity + rng.uniform(-.025, .025), .12, .87)), hand))

    for bar, chord in enumerate(harmony):
        section, phrase_bar = divmod(bar, 16)
        bass, chord_notes = CHORDS[chord]
        dynamic = [.92, .98, 1.06, .91][section]
        phrase_shape = .95 + .07 * math.sin(phrase_bar * math.pi / 8)
        dynamic *= phrase_shape
        # Sonorous bass and a quiet open fifth: broad registers, lightly pedalled.
        add(bar, 0, bass, .45 * dynamic, 'bass')
        if bar % 4 in (0, 2):
            add(bar, .04, bass + 12, .25 * dynamic, 'bass')
        pattern = [0, 1, 2, 3, 2, 1] if section != 2 else [0, 2, 1, 3, 4, 2]
        if section == 1 and phrase_bar % 4 == 3:
            pattern = [0, 1, 2, 4, 3, 1]
        for pulse, index in enumerate(pattern):
            beat = pulse * .5 + (.015 if pulse % 2 else .0)
            velocity = (.34 if pulse in (0, 3) else .28) * dynamic
            add(bar, beat, chord_notes[index], velocity, 'arpeggio')
        melody = MELODY_B[phrase_bar] if section == 2 else MELODY_A[phrase_bar]
        beat = .10  # The singing line follows the left hand very slightly.
        for index, (pitch, duration) in enumerate(melody):
            if pitch is not None:
                velocity = (.64 if index == 0 else .58) * dynamic
                # Sparse appoggiaturas and lower-octave doubles vary the reprises.
                if section == 1 and phrase_bar in (4, 8, 12) and index == 0:
                    add(bar, beat, pitch - 2, velocity * .52, 'melody', .09)
                    onset = beat + .11
                else:
                    onset = beat
                add(bar, onset, pitch, velocity, 'melody', max(.15, duration - .07))
                if section in (2, 3) and phrase_bar in (4, 8, 12) and index == 0:
                    add(bar, onset + .025, pitch - 12, velocity * .45, 'inner', duration)
            beat += duration
        # At phrase endings a short breath replaces a busy run.
        if phrase_bar in (7, 15):
            add(bar, 2.0, chord_notes[2], .24 * dynamic, 'inner', .75)
    return sorted(notes, key=lambda n: n.start), harmony, float(starts[-1]), lengths


@lru_cache(maxsize=128)
def piano_key(pitch: int, bright: bool) -> np.ndarray:
    """Damped, stiff-string additive model with unison beating and hammer noise."""
    count = int(6.4 * RATE)
    t = np.arange(count, dtype=np.float64) / RATE
    frequency = 440.0 * 2 ** ((pitch - 69) / 12)
    stiffness = .00002 + .000075 * (frequency / 440) ** 1.4
    decay = float(np.clip(3.7 * (220 / frequency) ** .32, 1.2, 6.5))
    rng = np.random.default_rng(SEED + pitch * 19 + int(bright))
    out = np.zeros(count, dtype=np.float64)
    strings = [-.75, .10, .85] if pitch >= 45 else [-.30, .30]
    for partial in range(1, 25):
        partial_frequency = frequency * partial * math.sqrt(1 + stiffness * partial * partial)
        if partial_frequency > RATE * .43:
            break
        amplitude = math.exp(-partial / (13.5 if bright else 9.5)) / partial ** 1.25
        amplitude *= .78 + .22 * math.sin(math.pi * partial * .17) ** 2
        if partial == 2 and pitch < 53:
            amplitude *= 1.25
        envelope = np.exp(-t / (decay / partial ** .52))
        envelope *= 1 - np.exp(-t * (800 + partial * 35))
        vibration = np.zeros(count, dtype=np.float64)
        phase = float(rng.uniform(-.18, .18))
        for cents in strings:
            f = partial_frequency * 2 ** (cents / 1200)
            vibration += np.sin(2 * np.pi * f * t + phase)
        out += vibration * envelope * (amplitude / len(strings))
    # A gentle felt-hammer transient, independently seeded for each key and layer.
    hammer_length = int(.065 * RATE)
    hammer = rng.normal(size=hammer_length)
    hammer = signal.sosfilt(signal.butter(2, [700, 4300], btype='bandpass', fs=RATE, output='sos'), hammer)
    hammer *= np.exp(-np.arange(hammer_length) / (RATE * .012))
    out[:hammer_length] += hammer * (.020 if bright else .010)
    out *= (220 / frequency) ** .10 / 1.65
    return out.astype(np.float32)


def room_impulse(seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    length = int(2.7 * RATE)
    t = np.arange(length, dtype=np.float64) / RATE
    impulse = rng.normal(size=length) * np.exp(-t * 3.0)
    impulse[:int(.045 * RATE)] = 0.0
    impulse = signal.sosfilt(signal.butter(2, 3900, fs=RATE, output='sos'), impulse)
    impulse *= .12 / np.sqrt(np.sum(impulse * impulse))
    for delay, value in [(.019, .12), (.037, .09), (.061, .07), (.089, .05), (.131, .035)]:
        impulse[int((delay + rng.uniform(-.002, .002)) * RATE)] += value
    return impulse.astype(np.float32)


def render(notes: list[Note], duration: float) -> np.ndarray:
    frames = round(duration * RATE)
    mix = np.zeros((frames + int(7.0 * RATE), 2), dtype=np.float32)
    gains = {'bass': .29, 'arpeggio': .21, 'melody': .47, 'inner': .23}
    for index, note in enumerate(notes):
        base = piano_key(note.pitch, note.velocity > .51)
        release = .36 if note.hand == 'bass' else .24
        count = min(len(base), round((note.duration + release * 4) * RATE))
        samples = base[:count].copy()
        damping = np.maximum(np.arange(count) / RATE - note.duration, 0.)
        samples *= np.exp(-damping / release).astype(np.float32)
        # Key spread is restrained; room reflections provide the wider stereo image.
        pan = float(np.clip((note.pitch - 61) / 85, -.30, .30))
        level = note.velocity ** 1.25 * gains[note.hand]
        start = round(note.start * RATE)
        end = min(len(mix), start + count)
        mix[start:end, 0] += samples[:end-start] * level * math.sqrt((1 - pan) / 2)
        mix[start:end, 1] += samples[:end-start] * level * math.sqrt((1 + pan) / 2)
        if index % 200 == 0:
            print(f'Rendering piano: {index}/{len(notes)} notes', flush=True)
    print('Rendering stereo room and circular release tails...', flush=True)
    length = len(mix) + int(2.7 * RATE) - 1
    room = np.zeros((length, 2), dtype=np.float32)
    for channel in (0, 1):
        room[:len(mix), channel] = mix[:, channel]
        wet = signal.fftconvolve(mix[:, channel] * .85 + mix[:, 1-channel] * .15,
                                 room_impulse(SEED + channel), mode='full')
        room[:len(wet), channel] += wet
    result = room[:frames].copy()
    # Periodic overlap-add: the piano/reverb decay continues naturally across the loop.
    for start in range(frames, len(room), frames):
        tail = room[start:start+frames]
        result[:len(tail)] += tail
    # Warm the top octave and remove subsonic/DC energy, with periodic filter state.
    sos = signal.butter(2, [28, 7800], btype='bandpass', fs=RATE, output='sos')
    pad = int(.5 * RATE)
    padded = np.concatenate([result[-pad:], result])
    result = signal.sosfilt(sos, padded, axis=0)[pad:].astype(np.float32)
    # Gentle saturation catches isolated rolled-chord peaks without flattening the phrases.
    result = np.tanh(result * 1.45)
    result *= (10 ** (-1.5 / 20)) / np.max(np.abs(result))
    assert np.all(np.isfinite(result))
    return result


def variable_length(value: int) -> bytes:
    out = [value & 0x7f]
    while value >> 7:
        value >>= 7
        out.insert(0, (value & 0x7f) | 0x80)
    return bytes(out)


def write_midi(path: Path, notes: list[Note], duration: float, bpm: int = BPM, beats: int = BEATS):
    """Performance MIDI preserves the rendered rubato, not a quantized score."""
    ppq = 480
    seconds_to_ticks = bpm * ppq / 60
    tempo = round(60_000_000 / bpm)
    events = [(0, b'\xff\x51\x03' + tempo.to_bytes(3, 'big')),
              (0, b'\xff\x58\x04' + bytes([beats, 2, 24, 8])),
              (0, b'\xc0\x00'), (0, b'\xc1\x00')]
    for note in notes:
        channel = 1 if note.hand in ('melody', 'inner') else 0
        velocity = max(1, min(110, round(note.velocity * 127)))
        events.append((round(note.start * seconds_to_ticks), bytes([0x90 + channel, note.pitch, velocity])))
        events.append((round((note.start + note.duration) * seconds_to_ticks), bytes([0x80 + channel, note.pitch, 0])))
    events.sort(key=lambda item: (item[0], item[1][0] >= 0x90))
    data, last = bytearray(), 0
    for tick, message in events:
        data += variable_length(tick - last) + message
        last = tick
    end = max(last, round(duration * seconds_to_ticks))
    data += variable_length(end - last) + b'\xff\x2f\x00'
    path.write_bytes(b'MThd' + struct.pack('>IHHH', 6, 0, 1, ppq) + b'MTrk' + struct.pack('>I', len(data)) + data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir', type=Path, default=ROOT/'assets/audio')
    parser.add_argument('--preview-dir', type=Path, default=ROOT/'build/verifica')
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    args.preview_dir.mkdir(parents=True, exist_ok=True)
    notes, harmony, duration, bars = compose()
    print(f'{TITLE}: 64 bars, {duration:.2f} s, {len(notes)} notes, {RATE} Hz stereo', flush=True)
    samples = render(notes, duration)
    piano_key.cache_clear()
    stem = args.output_dir/'notturno-apollo'
    # Small writes also avoid the large-buffer limitation of some Windows Vorbis builds.
    with sf.SoundFile(args.preview_dir/'notturno-apollo-master.wav', mode='w',
                      samplerate=RATE, channels=2, subtype='PCM_16') as out:
        for start in range(0, len(samples), RATE):
            out.write(samples[start:start+RATE])
    with sf.SoundFile(stem.with_suffix('.ogg'), mode='w', samplerate=RATE,
                      channels=2, format='OGG', subtype='VORBIS') as out:
        for start in range(0, len(samples), RATE):
            out.write(samples[start:start+RATE])
    write_midi(stem.with_suffix('.mid'), notes, duration)
    # Preview starts at a fresh phrase and fades out; the game file itself has no fade-out gap.
    preview = samples[:int(34 * RATE)].copy()
    preview[-int(1.6 * RATE):] *= np.linspace(1, 0, int(1.6 * RATE), dtype=np.float32)[:, None]
    sf.write(args.preview_dir/'notturno-apollo-anteprima.wav', preview, RATE, subtype='PCM_16')
    rms = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2)))
    peak = float(np.max(np.abs(samples)))
    seam = float(np.max(np.abs(samples[-1] - samples[0])))
    metadata = {
        'title': TITLE, 'date': '2026-11-21', 'method': 'Original composition and offline procedural piano synthesis',
        'influence': 'Romantic piano nocturne: cantabile line, extended arpeggios, chromatic harmony and gentle rubato; inspired by Rachmaninov and Liszt',
        'provenance': 'Original melody and performance; no existing compositions, recordings, samples, soundfonts or external generation service used',
        'key': 'D-flat major; B-flat minor middle section', 'meter': '3/4', 'tempo_bpm': BPM,
        'form': 'A A-variation B A-reprise', 'bars': 64, 'duration_seconds': len(samples)/RATE,
        'sample_rate': RATE, 'channels': 2, 'seed': SEED, 'note_count': len(notes),
        'peak_dbfs': 20*math.log10(peak), 'rms_dbfs': 20*math.log10(rms), 'loop_seam_step': seam,
        'loop_method': 'Circular overlap-add of piano release and stereo room tails; no silent end gap',
        'files': ['notturno-apollo.ogg', 'notturno-apollo.mid'], 'generator': 'tools/generate_piano_music.py',
        'harmony': harmony, 'bar_seconds': bars, 'notes': [asdict(n) for n in notes],
    }
    stem.with_suffix('.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: metadata[key] for key in ('duration_seconds', 'note_count', 'peak_dbfs', 'rms_dbfs', 'loop_seam_step')}, indent=2), flush=True)


if __name__ == '__main__':
    main()
