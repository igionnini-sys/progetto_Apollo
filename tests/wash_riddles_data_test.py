import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

class RiddleBankTest(unittest.TestCase):
    def test_user_answers_and_unique_choices(self):
        entries = json.loads((ROOT / 'data/levels/level3_riddles.json').read_text(encoding='utf-8'))
        expected = [
            'Il chiodo', 'La sedia', 'Il fuoco', 'Un riccio', 'Il silenzio',
            "L'ombra", 'La lavagna', "L'ancora", 'I fiori', 'Il sole',
            'La lucciola', 'La mosca', 'La zebra', 'Il grillo', 'Il gatto',
            "L'ape", 'Il pulcino', "L'orango-tango", 'La rana', 'Il ragno',
            'Il canguro', 'Il gallo', 'Il pesce',
            'Il gatto', 'Il freddo', "L'albero", "L'eco",
        ]
        # Tolti il n. 22 (cacciatore) e il n. 25 (pipistrello); gli altri tengono il numero originale.
        self.assertEqual([entry['id'] for entry in entries], [n for n in range(1, 30) if n not in (22, 25)])
        self.assertEqual([entry['correct'] for entry in entries], expected)
        for entry in entries:
            self.assertTrue(entry['question'].strip())
            self.assertEqual(len(entry['choices']), 3, entry['id'])
            self.assertEqual(len(set(entry['choices'])), 3, entry['id'])
            self.assertEqual(entry['choices'].count(entry['correct']), 1, entry['id'])

if __name__ == '__main__':
    unittest.main()
