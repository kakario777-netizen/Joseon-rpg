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

H = R
JOBS = [
    ('hero', lambda: person('hero', {'targets': R.HERO, 'height': 1.62, 'robe': '#7a1a1a', 'trousers': '#d8d0c0', 'belt': '#1c2a4a', 'sword': True, 'blade': 0.82,
                                      'armor': True, 'helm': True, 'sleeve': 0.06, 'skirt_bottom': 0.42, 'skirt_r': (0.17, 0.28)})),
    ('npc_guide', lambda: person('npc_guide', {'targets': R.OLD, 'robe': '#4d6a48', 'belt': '#2e2a22', 'beard': True, 'skirt_bottom': 0.18, 'skin': '#c08a6c'}, ANIMS[:1])),
    ('npc_shop', lambda: person('npc_shop', {'targets': R.FEMALE, 'robe': '#a8385c', 'trousers': '#efe4dc', 'hat': 'bun', 'skirt_top': 0.2, 'skirt_bottom': 0.02,
                                             'skirt_r': (0.15, 0.36), 'skirt_rigid': 0.75, 'sleeve': 0.08, 'skin': '#d6a488'}, ANIMS[:1])),
    ('npc_smith', lambda: person('npc_smith', {'targets': R.HEAVY, 'robe': '#6e5e4c', 'hat': 'band', 'apron': '#3a2e22', 'belt': '#222222', 'sleeve': 0.04,
                                               'skirt_bottom': 0.5, 'skin': '#b07a5a'}, ANIMS[:1])),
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
