# 0 A.D. 동물(CC BY-SA)을 게임 시점 8방향 × 동작 프레임으로 찍기 (Blender, CI에서 실행)
#   blender -b -P tools/render_0ad.py -- 출력폴더 [이름,...]
import bpy, math, os, sys, json
from mathutils import Vector

V = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'art/vendor/0ad')
BASE_YAW = 0.7854          # 0 = 남(카메라 쪽)을 보게 하는 회전
C = 160                    # 칸 크기(px)
SET = {
    'm_wolf':  dict(mesh='wolf.dae', tex='wolf_tex.png', idle='wolf_idle_01', walk='wolf_walk', attack='wolf_attack_01', death='wolf_death_01'),
    'm_dog':   dict(mesh='mastiff_no_spikes.dae', tex='mastiff_tex.png', idle='mastiff_idle', walk='mastiff_run', attack='mastiff_attack', death='mastiff_death'),
    'm_tiger': dict(mesh='tiger.dae', tex='tiger_tex.png', idle='feline_idle_01', walk='feline_walk', attack='feline_attack', death='feline_death'),
    'm_boar':  dict(mesh='animal_boar_idle_01.dae', tex='boar_tex.png', idle='animal_boar_idle_01', walk='animal_boar_walk_01', attack='animal_boar_attack_01', death='animal_boar_death_01'),
}
FRAMES = {'idle': 4, 'walk': 8, 'attack': 6, 'death': 5}
ORDER = ['idle', 'walk', 'attack', 'death']

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = argv[0] if argv else '/tmp/out0ad'
ONLY = argv[1].split(',') if len(argv) > 1 and argv[1] else list(SET)

def look(obj, target):
    d = (target - obj.location)
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.wm.collada_import(filepath=path)
    return [o for o in bpy.data.objects if o not in before]

def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = C
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.7, 0.74, 0.82, 1); bg.inputs[1].default_value = 0.55
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 3.2
    sun.rotation_euler = Vector((1, -0.25, -1.6)).to_track_quat('-Z', 'Y').to_euler()
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam)
    cam.data.type = 'ORTHO'; cam.data.clip_end = 200; sc.camera = cam
    return sc, cam

meta = {}
os.makedirs(OUT, exist_ok=True)
for name in ONLY:
    s = SET[name]
    sc, cam = setup_scene()
    objs = imp(f"{V}/{s['mesh']}")
    arm = [o for o in objs if o.type == 'ARMATURE'][0]
    meshes = [o for o in objs if o.type == 'MESH']
    mat = bpy.data.materials.new('tex'); mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']
    img = nt.nodes.new('ShaderNodeTexImage'); img.image = bpy.data.images.load(f"{V}/{s['tex']}")
    nt.links.new(img.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.85
    for m in meshes:
        m.data.materials.clear(); m.data.materials.append(mat)
    # 동작 가져오기 (뼈 이름 같음)
    acts = {}
    for an in ORDER:
        new = imp(f"{V}/{s[an]}.dae")
        na = [o for o in new if o.type == 'ARMATURE'][0]
        act = na.animation_data.action if na.animation_data else None
        if act: act.use_fake_user = True; acts[an] = act
        for o in new: bpy.data.objects.remove(o, do_unlink=True)
    # 회전 받침
    piv = bpy.data.objects.new('piv', None); sc.collection.objects.link(piv)
    for o in objs:
        if o.parent is None:
            mw = o.matrix_world.copy(); o.parent = piv; o.matrix_world = mw
    if not arm.animation_data: arm.animation_data_create()
    # 크기: 서 있는 모습
    arm.animation_data.action = acts.get('idle')
    sc.frame_set(int(acts['idle'].frame_range[0]) if 'idle' in acts else 1)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for m in meshes:
        ev = m.evaluated_get(dg)
        pts += [ev.matrix_world @ v.co for v in ev.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    size = mx - mn
    ext = max(size.x, size.y, size.z) * 1.45
    cam.data.ortho_scale = ext
    tgt = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, size.z * 0.45))
    cam.location = tgt + Vector((1, -1, 0.8165)).normalized() * 40
    look(cam, tgt)
    anims = {}; row = 0
    for an in ORDER:
        act = acts.get(an)
        n = FRAMES[an]
        anims[an] = [row, n]
        if act: arm.animation_data.action = act
        f0, f1 = act.frame_range if act else (1, 1)
        for f in range(n):
            t = f0 + (f1 - f0) * f / (n if an in ('idle', 'walk') else max(1, n - 1))
            sc.frame_set(int(t), subframe=t - int(t))
            for k in range(8):
                piv.rotation_euler.z = BASE_YAW - k * math.pi / 4
                sc.render.filepath = f"{OUT}/{name}/{row:02d}_{k}.png"
                bpy.ops.render.render(write_still=True)
            row += 1
            print('step:', name, an, f, flush=True)
    meta[name] = {'w': C, 'h': C, 'unit_px': C / ext, 'anims': anims, 'rows': row}
    json.dump(meta[name], open(f"{OUT}/{name}/meta.json", 'w'))
print('done')
