# CC0 오픈소스 에셋 내려받기 (GitHub Actions에서 실행)
#   python3 tools/fetch_assets.py art/vendor
# - Poly Haven (CC0): 바닥 텍스처, 바위 모델
# - Quaternius (CC0): Universal Base Characters, Universal Animation Library (itch.io 무료 다운로드)
import sys, os, re, json, zipfile, io, time
import requests

OUT = sys.argv[1] if len(sys.argv) > 1 else 'art/vendor'
os.makedirs(OUT, exist_ok=True)
S = requests.Session(); S.headers['User-Agent'] = 'Mozilla/5.0 (X11; Linux x86_64) joseon-rpg-asset-fetch'
log = []

def get(url, **kw):
    for i in range(4):
        try:
            r = S.get(url, timeout=120, **kw); r.raise_for_status(); return r
        except Exception as e:
            print('retry', url, e); time.sleep(3)
    raise RuntimeError(url)

# ---------------- Poly Haven ----------------
def polyhaven():
    d = f'{OUT}/polyhaven'; os.makedirs(d, exist_ok=True)
    tex = get('https://api.polyhaven.com/assets?t=textures').json()
    models = get('https://api.polyhaven.com/assets?t=models').json()
    json.dump({k: {'name': v.get('name'), 'categories': v.get('categories'), 'tags': v.get('tags')} for k, v in tex.items()},
              open(f'{d}/_textures_index.json', 'w'), ensure_ascii=False, indent=0)
    json.dump({k: {'name': v.get('name'), 'categories': v.get('categories'), 'tags': v.get('tags')} for k, v in models.items()},
              open(f'{d}/_models_index.json', 'w'), ensure_ascii=False, indent=0)
    # 원하는 바닥 종류별로 이름에 들어간 낱말로 고름 (여러 후보를 받아서 나중에 눈으로 고름)
    want = {
        'grass': ['grass', 'meadow', 'lawn'], 'forest': ['forest_ground', 'forest_floor', 'forest_leaves', 'leaves'],
        'dirt': ['dirt', 'mud', 'soil', 'ground'], 'sand': ['sand', 'beach'], 'cobble': ['cobblestone', 'cobble', 'paving', 'flagstone', 'stone_floor'],
        'rock': ['rock_ground', 'rocky', 'gravel', 'stones'], 'cliff': ['cliff', 'rock_wall', 'rock_face'],
        'thatch': ['thatch', 'straw', 'hay'], 'roof': ['roof_tiles', 'roof'], 'wood': ['wood_planks', 'bark', 'wood'],
        'plaster': ['plaster', 'clay', 'mud_wall', 'stucco'], 'fabric': ['fabric', 'linen', 'cotton'],
    }
    got = {}
    for kind, words in want.items():
        picks = []
        for w in words:
            for k in tex:
                if w in k and k not in picks: picks.append(k)
        for k in picks[:4]:
            if os.path.isdir(f'{d}/tex/{k}'): got.setdefault(kind, []).append(k); continue
            try:
                files = get(f'https://api.polyhaven.com/files/{k}').json()
                maps = {}
                for mname, key in (('diff', 'Diffuse'), ('nor', 'nor_gl'), ('rough', 'Rough'), ('disp', 'Displacement'), ('ao', 'AO')):
                    m = files.get(key) or files.get(mname)
                    if not m: continue
                    res = m.get('1k') or next(iter(m.values()))
                    f = res.get('jpg') or res.get('png')
                    if not f: continue
                    p = f'{d}/tex/{k}/{mname}.{f["url"].rsplit(".", 1)[-1]}'; os.makedirs(os.path.dirname(p), exist_ok=True)
                    open(p, 'wb').write(get(f['url']).content); maps[mname] = p
                got.setdefault(kind, []).append(k); print('texture', kind, k, list(maps))
            except Exception as e:
                print('skip', k, e)
    # 바위·돌·나무 모델 (glTF 1k)
    mwant = ['rock', 'boulder', 'stone', 'tree', 'stump', 'log', 'bush', 'shrub', 'fern', 'grass']
    mpicks = ['pine_tree_01', 'fir_tree_01', 'island_tree_01', 'island_tree_02', 'island_tree_03', 'tree_small_02', 'jacaranda_tree',
              'dead_tree_trunk', 'tree_stump_01', 'shrub_01', 'shrub_02', 'shrub_03', 'shrub_04', 'fern_02', 'grass_medium_01', 'grass_medium_02',
              'nettle_plant', 'weed_plant_02', 'wooden_barrels_01', 'wine_barrel_01', 'wooden_crate_01', 'wooden_crate_02', 'wicker_basket_01',
              'wicker_basket_02', 'wooden_lantern_01', 'stone_fire_pit', 'street_rat', 'ceramic_pot', 'planter_pot_clay', 'pine_roots']
    if os.environ.get('PH_ONLY_LIST') != '1':
        for w in mwant:
            for k in models:
                if w in k and k not in mpicks and len(mpicks) < 60: mpicks.append(k)
    for k in mpicks:
        if os.path.exists(f'{d}/models/{k}/{k}.gltf'): continue
        try:
            files = get(f'https://api.polyhaven.com/files/{k}').json()
            g = files.get('gltf', {}); res = g.get('1k') or g.get('2k') or next(iter(g.values()), None)
            if not res: continue
            base = f'{d}/models/{k}'; os.makedirs(base, exist_ok=True)
            gl = res['gltf']; open(f'{base}/{k}.gltf', 'wb').write(get(gl['url']).content)
            for rel, inc in gl.get('include', {}).items():
                p = f'{base}/{rel}'; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(get(inc['url']).content)
            got.setdefault('models', []).append(k); print('model', k)
        except Exception as e:
            print('skip model', k, e)
    log.append(('Poly Haven', 'https://polyhaven.com', 'CC0', got))

# ---------------- itch.io (Quaternius) ----------------
def itch(game_url, name, pick=None):
    d = f'{OUT}/quaternius/{name}'; os.makedirs(d, exist_ok=True)
    page = get(game_url).text
    csrf = re.search(r'name="csrf_token" content="([^"]+)"', page).group(1)
    r = S.post(game_url + '/download_url', data={'csrf_token': csrf}, timeout=60).json()
    dl = get(r['url']).text
    csrf2 = re.search(r'name="csrf_token" content="([^"]+)"', dl).group(1)
    key = re.search(r'/download/([A-Za-z0-9_-]+)', r['url']).group(1)
    uploads = re.findall(r'data-upload_id="(\d+)".*?class="name"[^>]*title="([^"]+)"', dl, re.S) or \
              [(u, u) for u in re.findall(r'data-upload_id="(\d+)"', dl)]
    print(name, 'uploads:', uploads)
    files = []
    for uid, fname in uploads:
        if pick and not any(p.lower() in fname.lower() for p in pick): continue
        j = S.post(f'{game_url}/file/{uid}?source=game_download&key={key}', data={'csrf_token': csrf2}, timeout=60).json()
        data = get(j['url']).content
        print('downloaded', fname, len(data) // 1024, 'KB')
        if fname.lower().endswith('.zip'):
            z = zipfile.ZipFile(io.BytesIO(data))
            for n in z.namelist():
                low = n.lower()
                if any(low.endswith(e) for e in ('.gltf', '.glb', '.bin', '.png', '.jpg', '.txt', '.md', '.fbx', '.blend')):
                    p = os.path.join(d, n); os.makedirs(os.path.dirname(p), exist_ok=True)
                    if not n.endswith('/'): open(p, 'wb').write(z.read(n))
        else:
            open(os.path.join(d, fname), 'wb').write(data)
        files.append(fname)
    log.append((f'Quaternius — {name}', game_url, 'CC0', files))

for fn, args in ((polyhaven, ()),):
    try: fn(*args)
    except Exception as e: print('FAILED', fn.__name__, args, repr(e))

with open(f'{OUT}/CREDITS.md', 'a') as f:
    for title, url, lic, items in log:
        f.write(f'## {title}\n- 출처: {url}\n- 라이선스: {lic}\n- 받은 것: {json.dumps(items, ensure_ascii=False)}\n\n')
# 받은 파일 목록
for root, _, fs in os.walk(OUT):
    for f in fs:
        if f.endswith(('.gltf', '.glb', '.fbx', '.blend')): print('FILE', os.path.join(root, f), os.path.getsize(os.path.join(root, f)) // 1024, 'KB')
print('done')
