"""Controlli geografici sul tragitto illustrativo della missione 3."""
import json
import math
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
town = json.loads((ROOT / 'data/map/volpiano.json').read_text(encoding='utf-8'))
level = json.loads((ROOT / 'data/map/wash_route.json').read_text(encoding='utf-8'))

class WashRouteTest(unittest.TestCase):
    def test_route_uses_street_segments_in_requested_order(self):
        route = level['route']
        self.assertEqual(route[0], '837373613')
        self.assertEqual(route[-1], '1392398342')
        expected = [70105653, 885845664, 889238377, 885845663,
                    1328376129, 125664126, 675472716,
                    662884388, 1444008665, 1444008667]
        roads = {road['id']: road for road in town['roads']}
        segment_ways = []
        for a, b in zip(route, route[1:]):
            pa, pb = town['nodes'][a], town['nodes'][b]
            matches = [way for way in expected if any(
                (p == pa and q == pb) or (p == pb and q == pa)
                for p, q in zip(roads[way]['points'], roads[way]['points'][1:]))]
            self.assertTrue(matches, (a, b))
            segment_ways.append(matches[0])
        groups = [segment_ways[0]]
        for way in segment_ways[1:]:
            if way != groups[-1]:
                groups.append(way)
        self.assertEqual(groups, expected)

    def test_stops_are_ordered_and_end_by_church(self):
        route = level['route']
        stops = level['stops']
        indices = [route.index(stop['node']) for stop in stops]
        self.assertEqual(indices, sorted(set(indices)))
        self.assertEqual([x['item'] for x in stops],
                         ['sapone', 'spugna', "secchio d'acqua", 'asciugamano', 'lavaggio'])
        church = next(b for b in town['buildings'] if b['id'] == 417795500)
        distance = min(math.dist(town['nodes'][route[-1]], p) for p in church['outline'])
        self.assertLess(distance, 30.0)
        self.assertFalse(level['metadata']['real_world_access_verified'])

    def test_opposite_one_way_is_explicit(self):
        edges = {tuple(edge) for edge in town['edges']}
        exceptions = [[a, b] for a, b in zip(level['route'], level['route'][1:]) if (a, b) not in edges]
        self.assertEqual(exceptions, [['3088506703', '3088506710'], ['3088506710', '1395159126']])
        self.assertEqual(exceptions, level['metadata']['directed_graph_exceptions'])

if __name__ == '__main__':
    unittest.main()
