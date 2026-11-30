"""Verifica il percorso natalizio sui nodi stradali pubblici OSM."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ChristmasRouteDataTest(unittest.TestCase):
    def test_return_forms_a_distinct_connected_loop_through_centre(self):
        world = json.loads((ROOT / 'data/map/volpiano.json').read_text(encoding='utf-8'))
        route = json.loads((ROOT / 'data/map/christmas_route.json').read_text(encoding='utf-8'))
        outward = route['outbound']
        returning = route['return']
        self.assertEqual(outward[-1], returning[0])
        self.assertEqual(returning[-1], outward[0])
        self.assertTrue(set(outward + returning).issubset(world['nodes']))
        edges = {tuple(edge) for edge in world['edges']}
        self.assertTrue(all(edge in edges for edge in zip(returning, returning[1:])))
        outward_edges = {frozenset(edge) for edge in zip(outward, outward[1:])}
        self.assertTrue(all(frozenset(edge) not in outward_edges for edge in zip(returning, returning[1:])))
        self.assertIn('8341402026', returning)  # Via Carlo Botta dopo la chiesa
        self.assertIn('3088506704', returning)  # Corso Regina Margherita


if __name__ == '__main__':
    unittest.main()
