"""Tracciato illustrativo richiesto per il livello 3, sulle geometrie OSM locali.
Non e' un percorso stradale verificato: la breve connessione su Via Garibaldi
viene percorsa contro il senso unico indicato nell'estratto del 2026.
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
town = json.loads((ROOT / 'data/map/volpiano.json').read_text(encoding='utf-8'))
by_point = {tuple(point): node for node, point in town['nodes'].items()}
roads = {int(road['id']): road for road in town['roads']}
route = []

def append_road(road_id, start=None, end=None, reverse=False):
    road = roads[road_id]
    ids = [by_point[tuple(point)] for point in road['points']]
    if reverse:
        ids.reverse()
    if start is not None:
        ids = ids[ids.index(start):]
    if end is not None:
        ids = ids[:ids.index(end) + 1]
    if route:
        assert route[-1] == ids[0], (road_id, route[-1], ids[0])
        ids = ids[1:]
    route.extend(ids)

append_road(70105653, start='837373613')   # Via Trento, dalla zona Via Pasubio
append_road(885845664)
append_road(889238377)
append_road(885845663)
append_road(1328376129, end='1395159126', reverse=True)  # breve raccordo illustrativo Via Garibaldi
append_road(125664126)                     # Via Circonvallazione
append_road(675472716)
append_road(662884388)                     # svolta a sinistra in Via Umberto Primo
append_road(1444008665)
append_road(1444008667, end='1392398342')  # area della chiesa

stops = [
    {'node': '1057112315', 'item': 'sapone', 'street': 'Via Trento'},
    {'node': '1395159135', 'item': 'spugna', 'street': 'Via Circonvallazione'},
    {'node': '1395159159', 'item': "secchio d'acqua", 'street': 'Via Circonvallazione'},
    {'node': '1395159166', 'item': 'asciugamano', 'street': 'Via Umberto I'},
    {'node': '1392398342', 'item': 'lavaggio', 'street': 'zona della chiesa'},
]
indices = [route.index(stop['node']) for stop in stops]
assert indices == sorted(indices) and len(set(indices)) == 5 and indices[-1] == len(route) - 1
edges = {tuple(edge) for edge in town['edges']}
exceptions = [[a, b] for a, b in zip(route, route[1:]) if (a, b) not in edges]
length = round(sum(math.dist(town['nodes'][a], town['nodes'][b]) for a, b in zip(route, route[1:])))
result = {
    'route': route,
    'stops': stops,
    'metadata': {
        'description': 'Via Trento, breve raccordo su Via Garibaldi, Via Circonvallazione, Via Umberto Primo e arrivo in zona chiesa.',
        'length_m': length,
        'preview': True,
        'real_world_access_verified': False,
        'directed_graph_exceptions': exceptions,
        'note': 'Percorso narrativo richiesto: direzioni e accessi reali non verificati. Un tratto di Via Garibaldi contrasta con il senso unico OSM; altre eccezioni possono riflettere esclusioni conservative del grafo.',
        'attribution': 'OpenStreetMap contributors',
        'license': 'ODbL 1.0',
    },
}
(ROOT / 'data/map/wash_route.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('Percorso livello 3:', length, 'm,', len(route) - 1, 'segmenti; eccezioni grafo:', len(exceptions))
