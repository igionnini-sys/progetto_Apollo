"""Scarica foto stradali e fotografiche open di Volpiano (Panoramax + Wikimedia Commons)
come riferimento visivo locale in local/riferimenti_vie/.

Solo libreria standard, Python 3.11+. Nessuna immagine viene inclusa negli asset di gioco.
"""
import argparse
import json
import math
from pathlib import Path
import re
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
OSM_PATH = ROOT / 'local' / 'volpiano.osm.json'
OUT_DIR = ROOT / 'local' / 'riferimenti_vie'
# Stessa bounding box di tools/import_osm.py: (south, west, north, east)
BBOX = (45.185, 7.758, 45.211, 7.788)
ORIGIN = (45.198, 7.773)
USER_AGENT = 'ApolloVolpianoReferenceTool/1.0 (local non-commercial reference; Python urllib)'

WIKI_SKIP_CATS = {
    'Category:Michele Bertetti',
    'Category:Pipe organs in Volpiano',
    'Category:Companies based in Volpiano',
}
WIKI_SKIP_KEYWORDS = ('iss0', 'view of earth', 'municipality code', 'shepherd boy', 'rayper')


def http_get(url: str, timeout: int = 30) -> bytes:
    req = urllib.request.Request(url, headers={'User-Agent': USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def http_json(url: str, timeout: int = 30) -> dict:
    return json.loads(http_get(url, timeout=timeout).decode('utf-8'))


def to_local_m(lat: float, lon: float) -> tuple[float, float]:
    x = math.radians(lon - ORIGIN[1]) * 6371000.0 * math.cos(math.radians(ORIGIN[0]))
    y = math.radians(lat - ORIGIN[0]) * 6371000.0
    return (x, y)


def point_seg_dist(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    dx, dy = bx - ax, by - ay
    denom = dx * dx + dy * dy
    if denom <= 1e-9:
        return math.hypot(px - ax, py - ay)
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / denom))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def load_osm_streets(osm_path: Path) -> list[tuple[str, list[tuple[float, float]]]]:
    if not osm_path.exists():
        return []
    raw = json.loads(osm_path.read_text(encoding='utf-8'))
    nodes = {}
    for el in raw.get('elements', []):
        if el.get('type') == 'node':
            nodes[el['id']] = to_local_m(el['lat'], el['lon'])
    streets = []
    for el in raw.get('elements', []):
        if el.get('type') != 'way':
            continue
        tags = el.get('tags', {})
        name = tags.get('name')
        if not name or 'highway' not in tags:
            continue
        pts = [nodes[nid] for nid in el.get('nodes', []) if nid in nodes]
        if len(pts) >= 2:
            streets.append((name, pts))
    return streets


def nearest_street(lat: float, lon: float, streets: list[tuple[str, list[tuple[float, float]]]],
                   max_dist_m: float = 45.0) -> tuple[str, float]:
    px, py = to_local_m(lat, lon)
    best_name = 'Altre_zone'
    best_d = max_dist_m
    for name, pts in streets:
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            d = point_seg_dist(px, py, ax, ay, bx, by)
            if d < best_d:
                best_d = d
                best_name = name
    return best_name, round(best_d, 1)


def safe_slug(name: str) -> str:
    cleaned = re.sub(r'[<>:"/\\|?*]', '', name).strip()
    cleaned = re.sub(r'\s+', '_', cleaned)
    return cleaned or 'Senza_nome'


def fetch_panoramax(streets: list, out_dir: Path, min_spacing_m: float, quality: str) -> list[dict]:
    south, west, north, east = BBOX
    url = f'https://api.panoramax.xyz/api/search?bbox={west},{south},{east},{north}&limit=1000'
    data = http_json(url)
    features = data.get('features', [])
    print(f'Panoramax: trovate {len(features)} foto nella bounding box di Volpiano.')

    # Ordina per sequenza e data per applicare la spaziatura minima
    by_seq: dict[str, list[dict]] = {}
    for feat in features:
        seq = feat.get('collection', 'unknown')
        by_seq.setdefault(seq, []).append(feat)

    selected = []
    for seq, items in by_seq.items():
        items.sort(key=lambda f: f.get('properties', {}).get('datetime', ''))
        last_xy = None
        for feat in items:
            coords = feat.get('geometry', {}).get('coordinates', [])
            if len(coords) < 2:
                continue
            lon, lat = float(coords[0]), float(coords[1])
            xy = to_local_m(lat, lon)
            if min_spacing_m > 0 and last_xy is not None:
                if math.hypot(xy[0] - last_xy[0], xy[1] - last_xy[1]) < min_spacing_m:
                    continue
            last_xy = xy
            selected.append(feat)

    print(f'Panoramax: selezionate {len(selected)} foto (spaziatura minima {min_spacing_m:.0f} m).')
    records = []
    base_dir = out_dir / 'panoramax'

    for idx, feat in enumerate(selected, 1):
        fid = feat.get('id', f'img_{idx}')
        coords = feat['geometry']['coordinates']
        lon, lat = float(coords[0]), float(coords[1])
        props = feat.get('properties', {})
        dt = props.get('datetime', '')
        dt_tag = re.sub(r'[^0-9]', '', dt[:19])[:14] or f'{idx:04d}'
        heading = props.get('view:azimuth')
        heading_tag = f'{int(round(heading)):03d}deg' if isinstance(heading, (int, float)) else 'unk'
        street, dist_m = nearest_street(lat, lon, streets)

        assets = feat.get('assets', {})
        asset = assets.get(quality) or assets.get('sd') or assets.get('hd') or assets.get('thumb')
        if not asset or 'href' not in asset:
            continue
        img_url = asset['href']
        license_str = props.get('license', 'Open (Panoramax)')
        providers = [p.get('name', '') for p in feat.get('providers', []) if p.get('name')]

        street_dir = base_dir / safe_slug(street)
        street_dir.mkdir(parents=True, exist_ok=True)
        filename = f'{dt_tag}_{heading_tag}_{fid[:8]}.jpg'
        dest = street_dir / filename
        if not dest.exists():
            try:
                dest.write_bytes(http_get(img_url, timeout=30))
            except Exception as exc:
                print(f'  [WARN] Panoramax {fid[:8]} fallito: {exc}')
                continue

        records.append({
            'source': 'Panoramax',
            'id': fid,
            'street': street,
            'street_dist_m': dist_m,
            'lat': round(lat, 6),
            'lon': round(lon, 6),
            'heading_deg': round(heading, 1) if isinstance(heading, (int, float)) else None,
            'datetime': dt,
            'license': license_str,
            'attribution': ', '.join(providers) if providers else 'Panoramax contributors',
            'url': img_url,
            'local_path': str(dest.relative_to(out_dir)).replace('\\', '/'),
        })
        if idx % 20 == 0 or idx == len(selected):
            print(f'  Panoramax scaricate: {len(records)}/{len(selected)}')
    return records


def collect_wikimedia_titles() -> set[str]:
    titles: set[str] = set()
    visited_cats: set[str] = set()
    queue = ['Category:Volpiano']

    while queue:
        cat = queue.pop(0)
        if cat in visited_cats or cat in WIKI_SKIP_CATS:
            continue
        visited_cats.add(cat)
        url = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode({
            'action': 'query', 'list': 'categorymembers', 'cmtitle': cat,
            'cmtype': 'file|subcat', 'cmlimit': 100, 'format': 'json',
        })
        try:
            data = http_json(url)
        except Exception as exc:
            print(f'  [WARN] Wikimedia categoria {cat}: {exc}')
            continue
        for m in data.get('query', {}).get('categorymembers', []):
            if m.get('ns') == 14:
                queue.append(m['title'])
            elif m.get('ns') == 6:
                titles.add(m['title'])

    # Geosearch nel raggio di Volpiano
    geo_url = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode({
        'action': 'query', 'list': 'geosearch', 'gscoord': f'{ORIGIN[0]}|{ORIGIN[1]}',
        'gsradius': 2500, 'gsnamespace': 6, 'gslimit': 50, 'format': 'json',
    })
    try:
        geo = http_json(geo_url)
        for m in geo.get('query', {}).get('geosearch', []):
            titles.add(m['title'])
    except Exception as exc:
        print(f'  [WARN] Wikimedia geosearch: {exc}')

    # Filtra mappe SVG, foto satellitari e quadri storici
    filtered = set()
    for t in titles:
        low = t.lower()
        if not low.endswith(('.jpg', '.jpeg', '.png')):
            continue
        if any(k in low for k in WIKI_SKIP_KEYWORDS):
            continue
        filtered.add(t)
    return filtered


def fetch_wikimedia(out_dir: Path) -> list[dict]:
    titles = sorted(collect_wikimedia_titles())
    print(f'Wikimedia Commons: trovati {len(titles)} file fotografici di Volpiano.')
    if not titles:
        return []

    records = []
    wm_dir = out_dir / 'wikimedia'
    wm_dir.mkdir(parents=True, exist_ok=True)

    # Richiedi imageinfo a blocchi di 20
    for start in range(0, len(titles), 20):
        batch = titles[start:start + 20]
        url = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode({
            'action': 'query',
            'titles': '|'.join(batch),
            'prop': 'imageinfo|coordinates',
            'iiprop': 'url|extmetadata',
            'iiurlwidth': 1600,
            'format': 'json',
        })
        try:
            data = http_json(url)
        except Exception as exc:
            print(f'  [WARN] Wikimedia batch fallito: {exc}')
            continue

        for page in data.get('query', {}).get('pages', {}).values():
            title = page.get('title', '')
            infos = page.get('imageinfo', [])
            if not infos:
                continue
            info = infos[0]
            img_url = info.get('thumburl') or info.get('url')
            if not img_url:
                continue
            meta = info.get('extmetadata', {})
            lic = meta.get('LicenseShortName', {}).get('value', 'Wikimedia Commons')
            artist = re.sub(r'<[^>]+>', '', meta.get('Artist', {}).get('value', '')).strip()
            coords = page.get('coordinates', [{}])[0]

            fname = safe_slug(title.removeprefix('File:'))
            dest = wm_dir / fname
            if not dest.exists():
                try:
                    dest.write_bytes(http_get(img_url, timeout=30))
                    time.sleep(0.25)
                except Exception as exc:
                    print(f'  [WARN] Wikimedia download {title}: {exc}')
                    continue

            records.append({
                'source': 'Wikimedia Commons',
                'id': title,
                'street': 'Monumenti_e_luoghi_Wikimedia',
                'street_dist_m': None,
                'lat': coords.get('lat'),
                'lon': coords.get('lon'),
                'heading_deg': None,
                'datetime': meta.get('DateTimeOriginal', {}).get('value', ''),
                'license': lic,
                'attribution': artist or 'Wikimedia Commons contributors',
                'url': info.get('descriptionurl') or img_url,
                'local_path': str(dest.relative_to(out_dir)).replace('\\', '/'),
            })
    print(f'Wikimedia Commons: scaricate {len(records)} foto.')
    return records


def write_index(out_dir: Path, records: list[dict]) -> None:
    (out_dir / 'metadata.json').write_text(
        json.dumps({'bbox': BBOX, 'count': len(records), 'items': records}, indent=2, ensure_ascii=False),
        encoding='utf-8',
    )

    by_street: dict[str, list[dict]] = {}
    for rec in records:
        by_street.setdefault(rec['street'], []).append(rec)

    lines = [
        '# Riferimenti fotografici open di Volpiano',
        '',
        'Immagini scaricate solo in locale (`local/`, esclusa da Git e Godot) come riferimento visivo architettonico e stradale.',
        'Nessuna foto va usata come texture o distribuita nel gioco senza rispettare le rispettive licenze open.',
        '',
        f'- **Totale foto scaricate:** {len(records)}',
        f'- **Fonti:** Panoramax (street-level open) + Wikimedia Commons',
        '',
        '## Riepilogo per via / luogo',
        '',
        '| Via / Luogo | Foto | Fonte | Cartella |',
        '| --- | ---: | --- | --- |',
    ]
    for street in sorted(by_street, key=lambda s: (-len(by_street[s]), s)):
        items = by_street[street]
        sources = ', '.join(sorted({i['source'] for i in items}))
        folder = str(Path(items[0]['local_path']).parent).replace('\\', '/')
        lines.append(f'| {street} | {len(items)} | {sources} | `{folder}/` |')

    lines.append('')
    lines.append('## Dettaglio file')
    lines.append('')
    for street in sorted(by_street):
        lines.append(f'### {street}')
        lines.append('')
        for rec in by_street[street]:
            coord = f"({rec['lat']}, {rec['lon']})" if rec['lat'] is not None else ''
            heading = f", dir {rec['heading_deg']}°" if rec['heading_deg'] is not None else ''
            dt = str(rec['datetime'])[:10] if rec['datetime'] else ''
            lines.append(
                f"- [`{rec['local_path']}`]({rec['local_path']}) — {rec['source']} {dt} {coord}{heading} | Licenza: {rec['license']}"
            )
        lines.append('')

    (out_dir / 'INDICE.md').write_text('\n'.join(lines), encoding='utf-8')


def main() -> None:
    parser = argparse.ArgumentParser(description='Scarica foto open di Volpiano in local/riferimenti_vie/.')
    parser.add_argument('--min-spacing', type=float, default=15.0,
                        help='Distanza minima in metri fra foto Panoramax consecutive (default: 15, 0 = tutte).')
    parser.add_argument('--quality', choices=('sd', 'hd', 'thumb'), default='sd',
                        help='Qualita immagini Panoramax (default: sd = 2048px).')
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    streets = load_osm_streets(OSM_PATH)
    print(f'Caricati {len(streets)} tratti stradali nominati da {OSM_PATH.name}.')

    records = []
    records.extend(fetch_panoramax(streets, OUT_DIR, args.min_spacing, args.quality))
    records.extend(fetch_wikimedia(OUT_DIR))
    write_index(OUT_DIR, records)
    print(f'Completato! {len(records)} foto salvate in {OUT_DIR}')


if __name__ == '__main__':
    main()
