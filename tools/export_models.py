# 고도용 3D 모델(glb) 내보내기 — GitHub Actions의 Blender에서 실행 (모델마다 따로)
#   blender -b --factory-startup -P tools/export_models.py -- godot/assets/models [이름필터]
import bpy, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUTM = os.path.abspath(argv[0] if argv else 'godot/assets/models'); os.makedirs(OUTM, exist_ok=True)
ONLY = argv[1].split(',') if len(argv) > 1 and argv[1] else None
import render_sprites as R
import mh_human as MHH

# ---------- 재질: glTF로 넘어가는 단순 재질 (이름으로 고도에서 실사 재질을 다시 입힘) ----------
def _hex(c): return tuple(pow(int(c[i:i + 2], 16) / 255, 2.2) for i in (1, 3, 5)) + (1,)
_cache = {}
def simple(name, color='#808080', rough=0.8, metal=0.0, alpha=1.0, **kw):
    key = (name, color, rough, metal, alpha)
    if key in _cache: return _cache[key]
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = _hex(color); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha; m.blend_method = 'BLEND'
    _cache[key] = m; return m
R.mat = lambda name, color='#808080', rough=0.75, metal=0.0, noise=0, scale=0, alpha=1.0, bump=0: simple(name, color, rough, metal, alpha)
R.fabric = lambda name, color, sheen=0.4: simple(name, color, 0.9)
R.skin_mat = lambda color: simple('skin', color, 0.55)
R.ph_mat = lambda name, tex, scale=1.0, tint=None, rough=None, bump=1.0: simple('ph_' + tex, tint or '#b0a898', 0.85)
R.straw_mat = lambda: simple('ph_thatch_roof_angled', '#c8a860', 0.95)
R.tile_roof_mat = lambda: simple('ph_grey_roof_tiles', '#3a3c40', 0.6)
R.look_setup = lambda sc: None
R._orig_mat = R.mat
_reset0 = R.reset
def _reset():
    _cache.clear(); return _reset0()
R.reset = _reset

def clean_scene():
    for n in ('ground', 'sun', 'rim', 'cam'):
        o = bpy.data.objects.get(n)
        if o: bpy.data.objects.remove(o, do_unlink=True)
    for o in bpy.data.objects:
        for m in list(o.modifiers):
            if m.type in ('SUBSURF', 'DISPLACE') and o.type == 'MESH' and len(o.data.vertices) > 2000: o.modifiers.remove(m)

def export(name, anim=False):
    clean_scene()
    bpy.ops.export_scene.gltf(filepath=f'{OUTM}/{name}.glb', export_format='GLB', export_apply=True, export_animations=anim,
                              export_animation_mode='ACTIONS', export_yup=True, export_lights=False, export_cameras=False,
                              export_image_format='AUTO', export_force_sampling=True, export_frame_step=1)
    print('exported', name, os.path.getsize(f'{OUTM}/{name}.glb') // 1024, 'KB', flush=True)

# ---------- 사람 + 동작 ----------
ANIMS = [('idle', 1, 1, False), ('walk', 4, 5, True), ('attack', 4, 5, False), ('hit', 2, 4, False), ('death', 4, 6, False)]
def person(name, look, anims=ANIMS):
    R.reset()
    print('step: build', flush=True)
    rig, arm = R.person(look)
    print('step: built', len(bpy.data.objects), 'objects', flush=True)
    arm.animation_data_create()
    for kind, nf, step, loop in anims:
        act = bpy.data.actions.new(kind); act.use_fake_user = True; arm.animation_data.action = act
        frames = list(range(nf)) + ([0] if loop else [])
        for i, f in enumerate(frames):
            MHH.pose(arm, kind, f, nf); t = 1 + i * step
            for pb in arm.pose.bones:
                pb.keyframe_insert('rotation_quaternion', frame=t); pb.keyframe_insert('location', frame=t)
            arm.keyframe_insert('location', frame=t); arm.keyframe_insert('rotation_euler', frame=t)
    print('step: keyed', flush=True)
    MHH.clear_pose(arm); arm.animation_data.action = bpy.data.actions['idle']
    export(name, anim=True)

def static(name, build):
    R.reset(); build(bpy.context.scene); export(name)

def ph(name, model, tris=8000, **kw):
    R.reset(); root = R.import_ph(model, **kw)
    for o in bpy.data.objects:
        if o.type == 'MESH':
            n = len(o.data.polygons)
            if n > tris:
                d = o.modifiers.new('dec', 'DECIMATE'); d.ratio = max(0.02, tris / n)
    export(name)

# ---------- 네발 짐승 · 거미 · 이무기 (물체 단위 동작) ----------
from mathutils import Vector
def keyed(objs_fn, pose_fn, anims):
    for kind, nf, step, loop in anims:
        act_objs = objs_fn()
        frames = list(range(nf)) + ([0] if loop else [])
        for o in act_objs:
            o.animation_data_create(); o.animation_data.action = bpy.data.actions.new(f'{kind}')
            o.animation_data.action.use_fake_user = True
        for i, f in enumerate(frames):
            pose_fn(kind, f, nf); t = 1 + i * step
            for o in act_objs:
                o.keyframe_insert('location', frame=t); o.keyframe_insert('rotation_euler', frame=t)
        # 동작마다 NLA 트랙에 쌓아 glTF에서 이름별 애니메이션으로 나오게
        for o in act_objs:
            tr = o.animation_data.nla_tracks.new(); tr.name = kind
            tr.strips.new(kind, 1, o.animation_data.action); o.animation_data.action = None

def quadruped(name, fur_col, body=(0.55, 0.28, 0.3), leg=0.32, head_col=None, stripes=None, tusks=False, ears=True, tail=True):
    R.reset(); M = R.mat
    fur = M('fur', fur_col, 0.95); root = R.empty((0, 0, 0)); bodyE = R.empty((0, 0, 0), root)
    bl, bw, bh = body; hip = leg + bh * 0.4
    R.ball(1, (0, 0, hip + bh * 0.3), fur, bodyE, scale=(bl, bw, bh), sub=3)
    R.ball(0.7, (bl * 0.85, 0, hip + bh * 0.7), M('head', head_col or fur_col, 0.9), bodyE, scale=(bw * 0.75, bw * 0.6, bw * 0.6), sub=3)
    R.cyl(bw * 0.28, bw * 0.6, (bl * 1.2, 0, hip + bh * 0.55), M('snout', head_col or fur_col, 0.9), bodyE, r2=bw * 0.18, rot=(0, math.radians(95), 0))
    R.ball(0.03, (bl * 1.42, 0, hip + bh * 0.58), M('nose', '#111111', 0.3), bodyE)
    for y in (bw * 0.3, -bw * 0.3):
        R.ball(0.022, (bl * 1.12, y, hip + bh * 0.85), M('eye', '#0a0a0a', 0.2), bodyE)
        if ears: R.cyl(0.05, 0.12, (bl * 0.9, y * 1.2, hip + bh * 1.15), fur, bodyE, r2=0.005, verts=8)
        if tusks: R.cyl(0.02, 0.12, (bl * 1.35, y * 0.6, hip + bh * 0.4), M('tusk', '#eee6d0', 0.4), bodyE, r2=0.002, rot=(0, math.radians(-35), 0))
    if stripes:
        for i in range(6): R.cyl(bw * 1.02, 0.03, (bl * (0.5 - i * 0.2), 0, hip + bh * 0.3), M('stripe', stripes, 0.9), bodyE, rot=(0, math.radians(90), 0), verts=24)
    if tail: R.cyl(0.035, 0.45, (-bl * 1.15, 0, hip + bh * 0.6), fur, bodyE, r2=0.01, rot=(0, math.radians(-60), 0), verts=8)
    legs = []
    for x, y in ((bl * 0.6, bw * 0.55), (bl * 0.6, -bw * 0.55), (-bl * 0.6, bw * 0.55), (-bl * 0.6, -bw * 0.55)):
        piv, lg = R.limb((x, y, hip), leg + 0.02, 0.05, fur, bodyE, r2=0.035); legs.append(piv)
    def pose(kind, f, nf):
        for lp in legs: lp.rotation_euler = (0, 0, 0)
        bodyE.location = (0, 0, 0); bodyE.rotation_euler = (0, 0, 0)
        if kind == 'walk':
            a = math.sin(f / nf * 2 * math.pi) * math.radians(32)
            for lp, sg in zip(legs, (1, -1, -1, 1)): lp.rotation_euler.y = a * sg
            bodyE.location.z = abs(math.sin(f / nf * 2 * math.pi)) * 0.02
        elif kind == 'attack':
            bodyE.location.x = [0, -0.08, 0.18, 0.05][f]; bodyE.rotation_euler.y = math.radians([0, -8, 12, 3][f])
        elif kind == 'death':
            bodyE.rotation_euler.x = math.radians([20, 50, 80, 90][f]); bodyE.location.z = -0.05 * f
    keyed(lambda: legs + [bodyE], pose, [('idle', 1, 1, False), ('walk', 4, 4, True), ('attack', 4, 4, False), ('death', 4, 5, False)])
    export(name, anim=True)

def spider(name, col, size=1.0):
    R.reset(); M = R.mat; c = M('chitin', col, 0.35)
    root = R.empty((0, 0, 0)); root.scale = (size, size, size); bodyE = R.empty((0, 0, 0), root)
    R.ball(0.32, (-0.25, 0, 0.42), c, bodyE, scale=(1.3, 1.1, 0.9)); R.ball(0.18, (0.15, 0, 0.38), c, bodyE)
    for y in (0.05, -0.05): R.ball(0.035, (0.3, y, 0.45), M('eyes', '#c01010', 0.1), bodyE)
    legs = []
    for i in range(4):
        for sd in (1, -1):
            piv = R.empty((0.1 - i * 0.12, 0.12 * sd, 0.4), bodyE); piv.rotation_euler = (math.radians(-60 * sd), 0, math.radians((i - 1.5) * 25 * sd))
            R.cyl(0.025, 0.55, (0, 0, -0.27), c, piv, r2=0.012, verts=8); legs.append(piv)
    base = [l.rotation_euler.copy() for l in legs]
    def pose(kind, f, nf):
        bodyE.location = (0, 0, 0); bodyE.rotation_euler = (0, 0, 0)
        for l, b in zip(legs, base): l.rotation_euler = b.copy()
        if kind == 'walk':
            for k, l in enumerate(legs): l.rotation_euler.z += math.radians(18) * math.sin(f / nf * 2 * math.pi + k * 1.6)
        elif kind == 'attack':
            bodyE.location.x = [0, -0.1, 0.2, 0.05][f]; bodyE.rotation_euler.y = math.radians([0, -15, 10, 0][f])
        elif kind == 'death':
            bodyE.location.z = -0.08 * f; bodyE.rotation_euler.x = math.radians(45 * f)
    keyed(lambda: legs + [bodyE], pose, [('idle', 1, 1, False), ('walk', 4, 3, True), ('attack', 4, 4, False), ('death', 4, 5, False)])
    export(name, anim=True)

def serpent(name, col, length=3.2):
    R.reset(); M = R.mat; sk = M('scale', col, 0.4); belly = M('belly', '#c8b890', 0.6)
    root = R.empty((0, 0, 0)); segs = []
    n = 14
    for i in range(n):
        e = R.empty((0.6 - i * length / n, 0, 0.18), root); r = 0.2 * (1 - i / n * 0.7)
        R.ball(r, (0, 0, 0), sk, e, scale=(1.4, 1, 0.9)); segs.append(e)
    head = segs[0]
    for y in (0.08, -0.08):
        R.ball(0.03, (0.18, y, 0.1), M('eye', '#e0c020', 0.1), head)
        R.cyl(0.03, 0.2, (0.05, y, 0.22), M('horn', '#e8e0c8', 0.4), head, r2=0.004, rot=(math.radians(-30 if y > 0 else 30), math.radians(-30), 0), verts=8)
    base = [s_.location.copy() for s_ in segs]
    def pose(kind, f, nf):
        for i, (s_, b) in enumerate(zip(segs, base)):
            s_.location = b.copy(); s_.rotation_euler = (0, 0, 0)
            ph = f / nf * 2 * math.pi
            if kind in ('idle', 'walk'): s_.location.y = math.sin(i * 0.7 - ph) * 0.18 * (i / n + 0.2)
            if kind == 'attack' and i < 4: s_.location.z = b.z + [0, 0.25, 0.1, 0][f] * (1 - i / 4); s_.location.x = b.x + [0, -0.1, 0.25, 0][f]
            if kind == 'death': s_.location.z = b.z - 0.04 * f
    keyed(lambda: segs, pose, [('idle', 4, 6, True), ('walk', 4, 4, True), ('attack', 4, 4, False), ('death', 4, 5, False)])
    export(name, anim=True)

H = R
JOBS = [
    ('hero', lambda: person('hero', {'targets': R.HERO, 'height': 1.62, 'robe': '#7a1a1a', 'trousers': '#d8d0c0', 'belt': '#1c2a4a', 'sword': True, 'blade': 0.82,
                                      'armor': True, 'helm': True, 'sleeve': 0.06, 'skirt_bottom': 0.42, 'skirt_r': (0.17, 0.28)})),
    ('npc_guide', lambda: person('npc_guide', {'targets': R.OLD, 'robe': '#4d6a48', 'belt': '#2e2a22', 'beard': True, 'skirt_bottom': 0.18, 'skin': '#c08a6c'}, ANIMS[:1])),
    ('npc_shop', lambda: person('npc_shop', {'targets': R.FEMALE, 'robe': '#a8385c', 'trousers': '#efe4dc', 'hat': 'bun', 'skirt_top': 0.2, 'skirt_bottom': 0.02,
                                             'skirt_r': (0.15, 0.36), 'skirt_rigid': 0.75, 'sleeve': 0.08, 'skin': '#d6a488'}, ANIMS[:1])),
    ('npc_smith', lambda: person('npc_smith', {'targets': R.HEAVY, 'robe': '#6e5e4c', 'hat': 'band', 'apron': '#3a2e22', 'belt': '#222222', 'sleeve': 0.04,
                                               'skirt_bottom': 0.5, 'skin': '#b07a5a'}, ANIMS[:1])),
    ('m_bandit', lambda: person('m_bandit', {'targets': R.MALE, 'robe': '#3a4250', 'trousers': '#5a564c', 'belt': '#2a1a10', 'hat': 'band', 'band_color': '#1a1a1a',
                                             'mask': '#1a1a1a', 'sword': True, 'blade': 0.6, 'skin': '#b88a6a'})),
    ('m_bandit_ar', lambda: person('m_bandit_ar', {'targets': R.MALE, 'robe': '#3d5a3a', 'trousers': '#5a564c', 'belt': '#2a1a10', 'hat': 'band', 'band_color': '#3a2a1a',
                                                   'mask': '#2a3a2a', 'club': True, 'skin': '#b88a6a'})),
    ('m_bandit_boss', lambda: person('m_bandit_boss', {'targets': R.HEAVY, 'height': 1.95, 'robe': '#2a3440', 'trousers': '#3a3630', 'belt': '#7a1a1a', 'helm': True,
                                                       'armor': True, 'sword': True, 'blade': 0.95, 'skin': '#a87a5a'})),
    ('m_dokkaebi', lambda: person('m_dokkaebi', {'targets': R.HEAVY, 'height': 1.75, 'robe': '#6a4a2a', 'trousers': '#4a3a22', 'skin': '#3d7a52', 'hat': None,
                                                 'horns': '#e8dcc0', 'club': True, 'sleeve': 0.0, 'skirt_bottom': 0.55, 'hair': '#1a1008'})),
    ('m_skeleton', lambda: person('m_skeleton', {'targets': {'universal-male-young-averagemuscle-averageweight': 0.3, 'asian-male-young': 0.5},
                                                 'robe': '#3a3228', 'trousers': '#5a5040', 'skin': '#e4dcc4', 'hat': None, 'hair': None, 'sword': True, 'blade': 0.6,
                                                 'sleeve': 0.1, 'skirt_bottom': 0.5})),
    ('m_wonggwi', lambda: person('m_wonggwi', {'targets': R.FEMALE, 'robe': '#e8ecf0', 'trousers': '#e8ecf0', 'skin': '#c8d0d8', 'hat': None, 'hair': '#050505',
                                               'skirt_top': 0.2, 'skirt_bottom': 0.0, 'skirt_r': (0.16, 0.42), 'skirt_rigid': 0.75, 'sleeve': 0.2})),
    ('m_skel_knight', lambda: person('m_skel_knight', {'targets': R.MALE, 'height': 1.75, 'robe': '#2a2420', 'trousers': '#3a3430', 'skin': '#d8d0b8', 'hat': None, 'hair': None,
                                                       'armor': True, 'helm': True, 'sword': True, 'blade': 0.85})),
    ('m_rat', lambda: quadruped('m_rat', '#7d6e60', body=(0.24, 0.13, 0.12), leg=0.08, head_col='#8a7a6a', tail=True)),
    ('m_boar', lambda: quadruped('m_boar', '#4a3426', body=(0.5, 0.28, 0.3), leg=0.28, tusks=True)),
    ('m_dog', lambda: quadruped('m_dog', '#8a7254', body=(0.42, 0.18, 0.2), leg=0.34)),
    ('m_wolf', lambda: quadruped('m_wolf', '#6a6a72', body=(0.5, 0.2, 0.22), leg=0.4, head_col='#7a7a82')),
    ('m_tiger', lambda: quadruped('m_tiger', '#c47a2c', body=(0.62, 0.24, 0.26), leg=0.4, stripes='#2a1a0a')),
    ('m_spider', lambda: spider('m_spider', '#3a2a3a', 1.0)),
    ('m_spider_k', lambda: spider('m_spider_k', '#1e141e', 1.5)),
    ('m_imugi', lambda: serpent('m_imugi', '#4a2a6a', 3.6)),
    ('choga', lambda: static('choga', R.b_choga2)),
    ('giwa', lambda: static('giwa', R.b_giwa2)),
    ('stonewall', lambda: static('stonewall', R.b_stonewall2)),
    ('fence', lambda: static('fence', R.b_fence)),
    ('scarecrow', lambda: static('scarecrow', R.b_scarecrow)),
    ('tree1', lambda: ph('tree1', 'island_tree_01', 12000, height=3.2)),
    ('tree2', lambda: ph('tree2', 'island_tree_02', 12000, height=3.0)),
    ('pine1', lambda: ph('pine1', 'pine_tree_01', 12000, height=3.8)),
    ('rock1', lambda: ph('rock1', 'boulder_01', 1500, width=1.1)),
    ('rock2', lambda: ph('rock2', 'rock_moss_set_01', 2500, width=1.2)),
    ('shrub1', lambda: ph('shrub1', 'shrub_01', 3000, height=0.7)),
    ('fern', lambda: ph('fern', 'fern_02', 2000, height=0.5)),
    ('barrels', lambda: ph('barrels', 'wooden_barrels_01', 3000)),
    ('crate', lambda: ph('crate', 'wooden_crate_01', 800)),
    ('lantern', lambda: ph('lantern', 'wooden_lantern_01', 1500)),
]
for name, job in JOBS:
    if ONLY and name not in ONLY: continue
    print('== export', name, flush=True)
    try: job()
    except Exception as e:
        import traceback; traceback.print_exc(); print('!! FAILED', name, e, flush=True)
print('done')
