"""Decode the user-supplied MP3 soundtrack used by menus and missions."""
from pathlib import Path
import unittest

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
SONGS = (
    'Avvio_Gioco_Menu_Principale.mp3',
    '1a_missione.mp3',
    '2a_missione.mp3',
    '3a_missione.mp3',
    'Mission4.mp3',
    'Mission4_end.mp3',
    'FreeRoaming Theme.mp3',
    'Level end music.mp3',
)


class MusicDataTests(unittest.TestCase):
    def test_complete_tracks_decode_with_audible_stereo_audio(self):
        for name in SONGS:
            with self.subTest(track=name):
                path = ROOT / 'assets/audio/songs' / name
                samples, rate = sf.read(path, dtype='float32', always_2d=True)
                self.assertEqual(sf.info(path).format, 'MP3')
                self.assertIn(rate, (44100, 48000))
                self.assertEqual(samples.shape[1], 2)
                self.assertGreater(len(samples) / rate, 60)
                self.assertTrue(np.isfinite(samples).all())
                rms = np.sqrt(np.mean(samples.astype(np.float64)**2, axis=0))
                self.assertTrue(np.all(rms > .001))


if __name__ == '__main__':
    unittest.main()
