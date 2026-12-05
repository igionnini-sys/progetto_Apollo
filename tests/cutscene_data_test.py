import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ANCHORS = {'apollo', 'gino', 'grid', 'school', 'church', 'gift'}
# Inquadrature volutamente in 3D, senza illustrazione.
SHOTS_3D = set()


def load(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))


class CutsceneDataTests(unittest.TestCase):
    def setUp(self):
        self.scenes = {}
        for name in ('level1', 'level2', 'level3', 'level4'):
            self.scenes.update(load(f'data/cutscenes/{name}.json'))
        self.dialogue = {}
        for name in ('school', 'gino', 'wash', 'christmas'):
            self.dialogue.update(load(f'data/dialogue/{name}.json'))

    def test_expected_scenes_exist(self):
        for key in ('level1_intro', 'level1_outro', 'level2_intro', 'level2_outro_all', 'level2_outro_some', 'level3_intro', 'level3_outro', 'level4_intro', 'level4_outro'):
            self.assertIn(key, self.scenes)

    def test_shots_are_well_formed(self):
        for key, scene in self.scenes.items():
            self.assertIn(scene['mode'], ('lines', 'timed'), key)
            self.assertTrue(scene['shots'], key)
            for shot in scene['shots']:
                self.assertIn(shot['anchor'], ANCHORS, key)
                for field in ('from', 'look'):
                    self.assertEqual(len(shot[field]), 3, f'{key}/{shot["id"]}/{field}')
                for field in ('to', 'look_to'):
                    if field in shot:
                        self.assertEqual(len(shot[field]), 3, f'{key}/{shot["id"]}/{field}')
                self.assertGreater(shot.get('duration', 0), 0, f'{key}/{shot["id"]}')
                self.assertTrue(20 <= shot.get('fov', 55) <= 90, f'{key}/{shot["id"]}')

    def test_line_scenes_follow_their_dialogue(self):
        for key, scene in self.scenes.items():
            if scene['mode'] != 'lines':
                continue
            lines = self.dialogue[scene['dialogue']]
            self.assertEqual(scene['lines'], len(lines), key)
            starts = [shot['from_line'] for shot in scene['shots']]
            self.assertEqual(starts[0], 0, key)
            self.assertEqual(starts, sorted(set(starts)), key)
            # Dialoghi che dipendono dal risultato: le righe garantite sono quelle della variante più corta.
            extra = min((len(self.dialogue[k]) for k in scene.get('dialogue_extra', [])), default=0)
            tail = len(self.dialogue[scene['dialogue_tail']]) if 'dialogue_tail' in scene else 0
            self.assertLess(starts[-1], len(lines) + extra + tail, key)

    def test_level2_outro_pair(self):
        for key in ('level2_outro_all', 'level2_outro_some'):
            scene = self.scenes[key]
            self.assertEqual(scene['mode'], 'lines')
            self.assertEqual([shot['from_line'] for shot in scene['shots']], [0, 2])
            lines = self.dialogue[scene['dialogue']]
            # La nipotina scopre Apollo sporco (si rivolge al nonno) e anticipa il lavaggio.
            self.assertEqual(lines[2]['speaker'], 'granddaughter')
            self.assertIn('sporco di pomodoro', lines[2]['text'])
            self.assertIn('Prossima missione: laviamo Apollo!', lines[2]['text'])

    def test_illustrations_exist_and_have_landscape_resolution(self):
        # Legge l'header PNG senza dipendere da Pillow.
        import struct
        for key, count in (('level1_intro', 4), ('level2_intro', 4), ('level1_outro', 2), ('level2_outro_all', 2), ('level2_outro_some', 2)):
            shots = self.scenes[key]['shots']
            self.assertEqual(len(shots), count, key)
            paths = [shot['image'] for shot in shots]
            self.assertEqual(len(set(paths)), count, key)
            for path in paths:
                with (ROOT / path.removeprefix('res://')).open('rb') as source:
                    header = source.read(24)
                self.assertEqual(header[:8], b'\x89PNG\r\n\x1a\n', path)
                width, height = struct.unpack('>II', header[16:24])
                self.assertGreaterEqual(width, 1600, path)
                self.assertGreaterEqual(height, 900, path)
                self.assertAlmostEqual(width / height, 16 / 9, delta=0.01, msg=path)

    def test_last_missions_have_illustrations_for_each_shot(self):
        import struct
        for key, starts in (('level3_intro', [0, 1, 2, 3]),
                            ('level3_outro', [0, 1, 3]),
                            ('level4_intro', [0, 1, 4, 6, 9]),
                            ('level4_outro', [0, 1, 3])):
            all_shots = self.scenes[key]['shots']
            self.assertEqual([shot['from_line'] for shot in all_shots], starts, key)
            shots = [shot for shot in all_shots if (key, shot['id']) not in SHOTS_3D]
            for shot in all_shots:
                if (key, shot['id']) in SHOTS_3D:
                    self.assertNotIn('image', shot, f'{key}/{shot["id"]}')
            self.assertEqual(len({shot['image'] for shot in shots}), len(shots), key)
            for shot in shots:
                path = ROOT / shot['image'].removeprefix('res://')
                with path.open('rb') as source:
                    header = source.read(24)
                self.assertEqual(header[:8], b'\x89PNG\r\n\x1a\n')
                width, height = struct.unpack('>II', header[16:24])
                self.assertGreaterEqual(width, 1600)
                self.assertGreaterEqual(height, 900)
                self.assertAlmostEqual(width / height, 16 / 9, delta=0.01)

    def test_christmas_fefo_scene_follows_dialogue(self):
        scene = self.scenes['level4_intro']
        lines = self.dialogue[scene['dialogue']]
        shot = next(shot for shot in scene['shots'] if shot['id'] == 'anche_fefo')
        start = shot['from_line']
        self.assertEqual([line['speaker'] for line in lines[start:start + 3]],
                         ['granddaughter', 'grandfather', 'granddaughter'])
        self.assertIn('Fefo', lines[start]['text'])
        self.assertIn('panett', lines[start + 1]['text'])
        self.assertIn('pensi sempre a mangiare', lines[start + 2]['text'])
        self.assertEqual(scene['shots'][-1]['from_line'], start + 3)

        ending = self.scenes['level4_outro']['shots']
        self.assertEqual([shot['image'] for shot in ending[:2]], [
            'res://assets/cutscenes/level4-22-ritorno-natale.png',
            'res://assets/cutscenes/level4-23-panettone-natale.png',
        ])
        self.assertEqual(ending[2]['image'], 'res://assets/cutscenes/level4-24-regalo-in-casa.png')
        self.assertIn('olio motore', self.dialogue['christmas_ending'][3]['text'])
        self.assertIn('Fefo', self.dialogue['christmas_ending'][4]['text'])

    def test_cats_appear_after_every_wallet_result(self):
        scene = self.scenes['level1_outro']
        for variant in scene['dialogue_extra']:
            cats_start = len(self.dialogue[scene['dialogue']]) + len(self.dialogue[variant])
            self.assertEqual(scene['shots'][1]['from_line'], cats_start, variant)
        self.assertEqual(scene['dialogue_tail'], 'ending_cats')
        self.assertTrue(any(line['speaker'] == 'cats' for line in self.dialogue['ending_cats']))


if __name__ == '__main__':
    unittest.main()
