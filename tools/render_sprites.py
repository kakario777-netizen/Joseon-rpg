# Blender 스프라이트 렌더러 — GitHub Actions에서 실행
#   blender -b -P tools/render_sprites.py -- <출력폴더> [이름필터]
# 3D 모델을 쿼터뷰(2:1, 고도 30°) 직교 카메라로 8방향 렌더 → 투명 PNG
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix, Euler

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else 'sprites')
ONLY = argv[1].split(',') if len(argv) > 1 and argv[1] else None
os.makedirs(OUT, exist_ok=True)
PPU = 128 / math.sqrt(2)          # 1칸(1m) = 화면 가로 128px (2배 해상도)
MANIFEST = {}

_mats = {}
# ---------------- 장면 ----------------
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 32
    sc.cycles.use_denoising = True
    try: sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception: pass
    sc.cycles.max_bounces = 4
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_percentage = 100
    # 하늘빛 (은은한 주변광)
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.62, 0.70, 0.82, 1); bg.inputs[1].default_value = 0.75
    # 해: 화면 왼쪽 위에서
    sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.2; sun.angle = math.radians(14); sun.color = (1.0, 0.95, 0.86)
    so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
    d = Vector((1.0, 0.3, -2.4)).normalized(); so.rotation_euler = (-d).to_track_quat('Z', 'Y').to_euler()
    # 그림자 받는 바닥
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0)); pl = bpy.context.object; pl.is_shadow_catcher = True; pl.name = 'ground'
    # 카메라 (게임 좌표 x→블렌더 x, y→블렌더 -y)
    cam = bpy.data.cameras.new('cam'); cam.type = 'ORTHO'; cam.sensor_fit = 'HORIZONTAL'
    co = bpy.data.objects.new('cam', cam); sc.collection.objects.link(co); sc.camera = co
    co.rotation_euler = (math.radians(60), 0, math.radians(45))
    fwd = co.rotation_euler.to_matrix() @ Vector((0, 0, -1)); co.location = -fwd * 40
    return sc, co

def frame(sc, co, w, h, ay=0.72):
    sc.render.resolution_x = w; sc.render.resolution_y = h
    co.data.ortho_scale = w / PPU
    co.data.shift_y = (ay - 0.5) * h / w
    return {'w': w, 'h': h, 'ax': w / 2, 'ay': round(h * ay, 2)}

# ---------------- 재질 ----------------
_mats = {}
def mat(name, color, rough=0.75, metal=0.0, noise=0.18, scale=18.0, alpha=1.0, bump=0.0):
    key = (name, color, rough, metal, noise, scale, alpha, bump)
    if key in _mats: return _mats[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    c = tuple(pow(int(color[i:i + 2], 16) / 255, 2.2) for i in (1, 3, 5)) + (1,)
    b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if noise > 0:   # 얼룩 (천·나무·돌 느낌)
        nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = scale; nz.inputs['Detail'].default_value = 6
        ramp = nt.nodes.new('ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].color = tuple(x * (1 - noise) for x in c[:3]) + (1,)
        ramp.color_ramp.elements[1].color = tuple(min(1, x * (1 + noise)) for x in c[:3]) + (1,)
        nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
        if bump > 0:
            bn = nt.nodes.new('ShaderNodeBump'); bn.inputs['Strength'].default_value = bump
            nt.links.new(nz.outputs['Fac'], bn.inputs['Height']); nt.links.new(bn.outputs['Normal'], b.inputs['Normal'])
    else:
        b.inputs['Base Color'].default_value = c
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha
    _mats[key] = m
    return m

def straw_mat():   # 이엉 (볏짚) — 줄무늬 + 요철
    m = bpy.data.materials.new('straw'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    wave = nt.nodes.new('ShaderNodeTexWave'); wave.inputs['Scale'].default_value = 14; wave.inputs['Distortion'].default_value = 6; wave.inputs['Detail'].default_value = 4
    wave.wave_profile = 'SAW'
    nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 40
    mix = nt.nodes.new('ShaderNodeMath'); mix.operation = 'MULTIPLY'
    nt.links.new(wave.outputs['Fac'], mix.inputs[0]); nt.links.new(nz.outputs['Fac'], mix.inputs[1])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.25, 0.17, 0.06, 1); ramp.color_ramp.elements[1].color = (0.78, 0.62, 0.30, 1)
    nt.links.new(mix.outputs[0], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    bn = nt.nodes.new('ShaderNodeBump'); bn.inputs['Strength'].default_value = 0.6
    nt.links.new(mix.outputs[0], bn.inputs['Height']); nt.links.new(bn.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.95
    return m

def tile_roof_mat():   # 기와 — 골 줄무늬
    m = bpy.data.materials.new('giwa'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    wave = nt.nodes.new('ShaderNodeTexWave'); wave.inputs['Scale'].default_value = 22; wave.wave_type = 'BANDS'; wave.bands_direction = 'X'
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.06, 0.065, 0.07, 1); ramp.color_ramp.elements[1].color = (0.20, 0.21, 0.23, 1)
    nt.links.new(wave.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    bn = nt.nodes.new('ShaderNodeBump'); bn.inputs['Strength'].default_value = 0.8
    nt.links.new(wave.outputs['Fac'], bn.inputs['Height']); nt.links.new(bn.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.6
    return m

# ---------------- 모양 도우미 ----------------
def put(o, m, parent=None, smooth=True):
    if m: o.data.materials.append(m)
    if smooth and o.type == 'MESH':
        for p in o.data.polygons: p.use_smooth = True
    if parent: o.parent = parent
    return o
def cyl(r, depth, loc, m, parent=None, r2=None, verts=20, rot=(0, 0, 0)):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
    return put(bpy.context.object, m, parent)
def ball(r, loc, m, parent=None, scale=(1, 1, 1), sub=3):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.object; o.scale = scale
    return put(o, m, parent)
def box(size, loc, m, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = size
    return put(o, m, parent, smooth=False)
def empty(loc, parent=None):
    o = bpy.data.objects.new('e', None); bpy.context.scene.collection.objects.link(o); o.location = loc
    if parent: o.parent = parent
    return o
def limb(pivot_loc, length, r, m, parent, r2=None):
    """회전축(관절)이 위쪽 끝에 있는 팔다리"""
    piv = empty(pivot_loc, parent)
    o = cyl(r, length, (0, 0, 0), m, None, r2=r2, verts=14)
    o.data.transform(Matrix.Translation((0, 0, -length / 2))); o.parent = piv
    return piv, o
def displace(o, strength=0.15, scale=1.2, seed=0):
    tex = bpy.data.textures.new('d%d' % seed, 'CLOUDS'); tex.noise_scale = scale / 3
    md = o.modifiers.new('disp', 'DISPLACE'); md.texture = tex; md.strength = strength
    md.texture_coords = 'OBJECT'
    e = empty((seed * 3.7, seed * 1.3, 0)); md.texture_coords_object = e
    return o

def render(sc, path):
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)

# ---------------- 사람 ----------------
def human(sc, look):
    root = empty((0, 0, 0))
    skin = mat('skin', look.get('skin', '#e8c09a'), 0.6, noise=0.05)
    robe = mat('robe', look['robe'], 0.85, noise=0.14, scale=30, bump=0.05)
    trou = mat('trou', look.get('trousers', '#e6dfcf'), 0.9, noise=0.08)
    blk = mat('blk', '#141414', 0.5, noise=0.05)
    belt = mat('belt', look.get('belt', '#a52a2a'), 0.7, noise=0.05)
    P = {}
    # 다리 · 신발
    for side, y in (('L', 0.09), ('R', -0.09)):
        piv, leg = limb((0, y, 0.62), 0.56, 0.062, trou, root, r2=0.055)
        cyl(0.055, 0.07, (0.03, 0, -0.58), blk, None).parent = piv
        bpy.context.object.scale = (1.5, 1, 1)
        P['leg' + side] = piv
    # 치마폭 (철릭 아랫단) — 다리를 덮음
    skirt_len = look.get('skirt', 0.52)
    cyl(0.27, skirt_len, (0, 0, 0.86 - skirt_len / 2), robe, root, r2=0.17, verts=28)
    # 몸통
    cyl(0.165, 0.30, (0, 0, 0.94), robe, root, r2=0.14, verts=24)
    tor = bpy.context.object; tor.scale = (0.9, 1.1, 1)
    if look.get('apron'):
        box((0.04, 0.26, 0.5), (0.2, 0, 0.6), mat('apron', look['apron'], 0.9), root)
    cyl(0.175, 0.05, (0, 0, 0.83), belt, root, verts=24)       # 띠
    if look.get('belt_tail', True):
        box((0.02, 0.04, 0.2), (0.16, -0.07, 0.72), belt, root)
    # 깃 (흰 동정)
    cyl(0.12, 0.04, (0, 0, 1.08), mat('collar', '#f0ece0', 0.8, noise=0), root, verts=20)
    # 팔
    for side, y in (('L', 0.2), ('R', -0.2)):
        piv, arm = limb((0, y, 1.04), 0.40, 0.052, robe, root, r2=0.065)
        ball(0.045, (0, 0, -0.43), skin, piv)
        P['arm' + side] = piv
    # 머리
    head = empty((0, 0, 1.18), root); P['head'] = head
    ball(0.11, (0, 0, 0), skin, head, scale=(1, 0.95, 1.08))
    ball(0.015, (0.1, 0.035, 0.01), blk, head); ball(0.015, (0.1, -0.035, 0.01), blk, head)   # 눈
    if look.get('hair', '#151210'):
        ball(0.104, (-0.04, 0, 0.035), mat('hair', look.get('hair', '#151210'), 0.5, noise=0.1), head, scale=(1, 1, 1))
    if look.get('beard'):
        ball(0.05, (0.08, 0, -0.08), blk, head, scale=(0.7, 1.2, 1.4))
    hat = look.get('hat', 'gat')
    if look.get('helm'): hat = None
    if hat == 'gat':        # 갓: 넓은 챙 + 원통 모자
        cyl(0.27, 0.01, (0, 0, 0.11), mat('gatbrim', '#0d0d0d', 0.4, noise=0.0, alpha=0.55), head, verts=40)
        cyl(0.08, 0.15, (0, 0, 0.19), mat('gatcrown', '#0d0d0d', 0.4, noise=0.0, alpha=0.85), head, r2=0.07, verts=24)
    elif hat == 'bun':      # 쪽진 머리
        ball(0.06, (-0.1, 0, 0.0), mat('hair', '#151210', 0.5), head)
        cyl(0.006, 0.18, (-0.1, 0, 0.0), mat('binyeo', '#d8b048', 0.3, metal=0.8, noise=0), head, rot=(math.radians(90), 0, 0))
    elif hat == 'band':     # 머리띠 (대장장이)
        cyl(0.114, 0.035, (0, 0, 0.04), mat('band', '#c9c0a8', 0.9), head, verts=24)
    # 무기 (오른손)
    if look.get('sword'):
        hand = empty((0, 0, -0.43), P['armR'])
        sw = empty((0, 0, 0), hand); sw.rotation_euler = (0, math.radians(-75), 0)
        steel = mat('steel', '#c8ccd2', 0.25, metal=0.9, noise=0.04)
        box((0.025, 0.012, 0.62), (0, 0, 0.36), steel, sw)
        box((0.03, 0.12, 0.025), (0, 0, 0.04), mat('guard', '#8a6a2a', 0.4, metal=0.6), sw)
        cyl(0.018, 0.12, (0, 0, -0.03), mat('grip', '#3a2416', 0.8), sw, verts=10)
    return root, P

def pose_human(P, kind, f):
    for k in ('legL', 'legR', 'armL', 'armR'): P[k].rotation_euler = (0, 0, 0)
    P['head'].rotation_euler = (0, 0, 0)
    if kind == 'walk':
        a = math.sin(f / 4 * 2 * math.pi) * math.radians(26)
        P['legL'].rotation_euler.y = -a; P['legR'].rotation_euler.y = a
        P['armL'].rotation_euler.y = a * 0.9; P['armR'].rotation_euler.y = -a * 0.9
    elif kind == 'attack':
        sh = [-70, -165, -95, -30][f]
        P['armR'].rotation_euler = (math.radians(-12), math.radians(sh), 0)
        P['armL'].rotation_euler.y = math.radians([10, 20, -10, 0][f])
        P['legL'].rotation_euler.y = math.radians([-8, -12, -18, -8][f]); P['legR'].rotation_euler.y = math.radians([8, 10, 14, 6][f])
    elif kind == 'idle':
        P['armR'].rotation_euler.y = math.radians(-12); P['armL'].rotation_euler.y = math.radians(4)

def dir_angle(d):   # 게임 방향 d*45° (게임 y는 블렌더 -y)
    return -d * math.pi / 4

def render_human(name, look, anims):
    sc, co = reset()
    root, P = human(sc, look)
    info = frame(sc, co, 200, 240, 0.78)
    info['anims'] = {}
    for kind, nf in anims:
        info['anims'][kind] = nf
        for d in range(8):
            root.rotation_euler.z = dir_angle(d)
            for f in range(nf):
                pose_human(P, kind, f)
                render(sc, f'{OUT}/{name}_{kind}_{d}_{f}.png')
    MANIFEST[name] = info

# ---------------- 네발 짐승 ----------------
def beast(sc, kind):
    root = empty((0, 0, 0)); P = {}
    if kind == 'rat':
        root.scale = (1.35, 1.35, 1.35)
        fur = mat('fur', '#7d6e60', 0.95, noise=0.25, scale=60, bump=0.3)
        body = empty((0, 0, 0), root); P['body'] = body
        ball(0.2, (0, 0, 0.13), fur, body, scale=(1.5, 0.85, 0.75))
        ball(0.09, (0.27, 0, 0.15), fur, body, scale=(1.3, 0.9, 0.9))
        ball(0.02, (0.39, 0, 0.15), mat('nose', '#e0a0a0', 0.5, noise=0), body)
        for y in (0.06, -0.06):
            ball(0.045, (0.23, y, 0.24), mat('ear', '#c89a8a', 0.7, noise=0.1), body, scale=(0.4, 1, 1))
            ball(0.013, (0.33, y * 0.6, 0.18), mat('eye', '#080808', 0.2, noise=0), body)
        t = cyl(0.015, 0.4, (-0.45, 0, 0.1), mat('tail', '#c8a090', 0.7, noise=0.05), body, r2=0.004, rot=(0, math.radians(100), 0))
        legs = [(0.15, 0.07), (0.15, -0.07), (-0.15, 0.07), (-0.15, -0.07)]; L = 0.1; r = 0.025; hip = 0.1
    else:   # boar
        fur = mat('fur', '#4a3426', 0.95, noise=0.3, scale=45, bump=0.4)
        body = empty((0, 0, 0), root); P['body'] = body
        ball(0.32, (0, 0, 0.42), fur, body, scale=(1.55, 0.85, 0.85))
        ball(0.2, (0.42, 0, 0.46), fur, body, scale=(1.1, 0.85, 0.95))          # 어깨 혹
        head = cyl(0.17, 0.32, (0.62, 0, 0.36), fur, body, r2=0.09, rot=(0, math.radians(100), 0))
        cyl(0.07, 0.05, (0.79, 0, 0.33), mat('snout', '#7a5a50', 0.6, noise=0.05), body, rot=(0, math.radians(100), 0))
        for y in (0.06, -0.06):
            cyl(0.018, 0.12, (0.74, y, 0.29), mat('tusk', '#eee6d0', 0.4, noise=0), body, r2=0.002, rot=(0, math.radians(-30), 0))
            ball(0.018, (0.66, y * 1.6, 0.45), mat('eye', '#080808', 0.2, noise=0), body)
            ball(0.06, (0.52, y * 2, 0.56), fur, body, scale=(0.5, 0.8, 1.2))
        for i in range(7):   # 갈기
            ball(0.06, (0.45 - i * 0.1, 0, 0.66 - abs(i - 2) * 0.02), mat('mane', '#2a1c14', 1, noise=0.2, bump=0.3), body, scale=(0.8, 0.5, 1))
        legs = [(0.3, 0.13), (0.3, -0.13), (-0.3, 0.13), (-0.3, -0.13)]; L = 0.3; r = 0.05; hip = 0.32
    for i, (x, y) in enumerate(legs):
        piv, lg = limb((x, y, hip), L, r, fur, P['body'], r2=r * 0.8)
        ball(r * 1.05, (0.01, 0, -L), mat('hoof', '#1a1410', 0.6, noise=0), piv)
        P['leg%d' % i] = piv
    return root, P

def pose_beast(P, kind, f):
    for i in range(4): P['leg%d' % i].rotation_euler = (0, 0, 0)
    P['body'].location = (0, 0, 0); P['body'].rotation_euler = (0, 0, 0)
    if kind == 'walk':
        a = math.sin(f / 4 * 2 * math.pi) * math.radians(30)
        for i, s in enumerate((1, -1, -1, 1)): P['leg%d' % i].rotation_euler.y = a * s
        P['body'].location.z = abs(math.sin(f / 4 * 2 * math.pi)) * 0.015
    elif kind == 'attack':
        P['body'].location.x = [0, -0.06, 0.14, 0.05][f]
        P['body'].rotation_euler.y = math.radians([0, -6, 10, 3][f])

def render_beast(name, kind, anims, w, h):
    sc, co = reset()
    root, P = beast(sc, kind)
    info = frame(sc, co, w, h, 0.7); info['anims'] = {}
    for an, nf in anims:
        info['anims'][an] = nf
        for d in range(8):
            root.rotation_euler.z = dir_angle(d)
            for f in range(nf):
                pose_beast(P, an, f)
                render(sc, f'{OUT}/{name}_{an}_{d}_{f}.png')
    MANIFEST[name] = info

# ---------------- 건물 · 자연물 ----------------
def render_static(name, build, w, h, ay=0.72):
    sc, co = reset()
    build(sc)
    MANIFEST[name] = frame(sc, co, w, h, ay)
    render(sc, f'{OUT}/{name}.png')

def b_choga(sc):
    wood = mat('wood', '#5c4028', 0.8, noise=0.25, scale=8, bump=0.2)
    wall = mat('mudwall', '#d6c39a', 0.95, noise=0.18, scale=12, bump=0.25)
    base = mat('stonebase', '#7a7466', 0.9, noise=0.3, scale=6, bump=0.4)
    box((1.9, 1.9, 0.14), (0, 0, 0.07), base)                         # 기단
    box((1.55, 1.55, 0.78), (0, 0, 0.53), wall)                       # 흙벽
    for x in (-0.78, 0, 0.78):
        for y in (-0.78, 0.78):
            cyl(0.05, 0.8, (x, y, 0.54), wood, verts=10)
    for y in (-0.78, 0, 0.78): cyl(0.05, 0.8, (0.78, y, 0.54), wood, verts=10); cyl(0.05, 0.8, (-0.78, y, 0.54), wood, verts=10)
    box((1.62, 1.62, 0.06), (0, 0, 0.93), wood)                       # 도리
    # 문 (앞: +x면), 창호지 창 (+x, -y면)
    box((0.04, 0.42, 0.6), (0.79, 0.3, 0.44), mat('door', '#6b4a2a', 0.8, noise=0.2, scale=10))
    paper = mat('paper', '#f2ead2', 0.9, noise=0.05)
    box((0.04, 0.4, 0.34), (0.79, -0.32, 0.58), paper)
    box((0.42, 0.04, 0.34), (0.2, -0.79, 0.58), paper)
    lat = mat('lattice', '#5a3e24', 0.8, noise=0)
    for k in (-0.1, 0.1): box((0.05, 0.015, 0.34), (0.2 + k, -0.8, 0.58), lat); box((0.05, 0.4, 0.015), (0.8, -0.32, 0.58 + k), lat)
    # 둥근 이엉 지붕
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0, location=(0, 0, 0.9))
    roof = bpy.context.object; roof.scale = (1.28, 1.28, 0.62)
    bm = bmesh.new(); bm.from_mesh(roof.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.05], context='VERTS'); bm.to_mesh(roof.data); bm.free()
    put(roof, straw_mat())
    sol = roof.modifiers.new('s', 'SOLIDIFY'); sol.thickness = 0.06
    # 새끼줄 그물
    rope = mat('rope', '#4a3818', 0.9, noise=0.1)
    for i in range(-3, 4):
        cyl(0.012, 2.4, (i * 0.3, 0, 1.25), rope, rot=(math.radians(90), 0, 0), verts=6).scale = (1, 1, 1)
        o = bpy.context.object; o.modifiers.new('sh', 'SHRINKWRAP').target = roof
    for i in range(-3, 4):
        cyl(0.012, 2.4, (0, i * 0.3, 1.25), rope, rot=(0, math.radians(90), 0), verts=6)
        o = bpy.context.object; o.modifiers.new('sh', 'SHRINKWRAP').target = roof

def b_giwa(sc):
    wood = mat('wood', '#6a3a22', 0.7, noise=0.2, scale=8, bump=0.2)
    wall = mat('lime', '#e8e2d2', 0.9, noise=0.1, scale=10, bump=0.15)
    base = mat('stonebase', '#8a8476', 0.85, noise=0.3, scale=5, bump=0.4)
    box((2.7, 2.7, 0.3), (0, 0, 0.15), base)
    box((2.2, 2.2, 0.9), (0, 0, 0.75), wall)
    for x in (-1.1, -0.37, 0.37, 1.1):
        for y in (-1.1, 1.1): cyl(0.07, 1.0, (x, y, 0.8), wood, verts=12); cyl(0.07, 1.0, (y, x, 0.8), wood, verts=12)
    box((2.3, 2.3, 0.12), (0, 0, 1.28), mat('dancheong', '#2f6a5a', 0.6, noise=0.2, scale=20))   # 단청 띠
    paper = mat('paper', '#f2ead2', 0.9, noise=0.05)
    for y in (-0.6, 0, 0.6): box((0.04, 0.42, 0.55), (1.11, y, 0.78), paper)
    lat = mat('lattice', '#6a3a22', 0.8, noise=0)
    for y in (-0.6, 0, 0.6):
        for k in (-0.1, 0.1): box((0.05, 0.015, 0.55), (1.12, y + k, 0.78), lat)
    # 팔작지붕: 처마가 살짝 들린 지붕
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=24, y_subdivisions=24, size=3.6, location=(0, 0, 1.35))
    rf = bpy.context.object; me = rf.data
    for v in me.vertices:
        x, y = v.co.x / 1.8, v.co.y / 1.8; m_ = max(abs(x), abs(y))
        v.co.z = (1 - m_) * 1.05 + (m_ ** 6) * 0.22          # 가운데 높고, 끝이 들림
        if abs(y) < 0.18 and abs(x) < 0.55: v.co.z += 0.12   # 용마루
    put(rf, tile_roof_mat()); rf.modifiers.new('s', 'SOLIDIFY').thickness = 0.08
    sub = rf.modifiers.new('ss', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1

def b_tree(seed):
    def f(sc):
        random.seed(seed)
        bark = mat('bark', '#4a3424', 0.95, noise=0.35, scale=14, bump=0.6)
        trunk = cyl(0.12, 1.4, (0, 0, 0.7), bark, r2=0.07, verts=12)
        for i in range(3):
            a = random.uniform(0, 6.28)
            cyl(0.045, 0.7, (math.cos(a) * 0.2, math.sin(a) * 0.2, 1.2), bark, r2=0.02, verts=8, rot=(math.cos(a) * 0.7, math.sin(a) * 0.7, 0))
        greens = ['#2e4e22', '#3a6128', '#466f2e']
        for i in range(9):
            a = random.uniform(0, 6.28); rr = random.uniform(0, 0.45)
            loc = (math.cos(a) * rr, math.sin(a) * rr, random.uniform(1.25, 1.95))
            o = ball(random.uniform(0.38, 0.55), loc, mat('leaf%d' % (i % 3), random.choice(greens), 0.85, noise=0.35, scale=26, bump=0.6), sub=4)
            displace(o, 0.22, 2.0, seed * 10 + i)
    return f

def b_pine(seed):
    def f(sc):
        random.seed(seed)
        bark = mat('pbark', '#5a3420', 0.9, noise=0.4, scale=10, bump=0.7)
        cyl(0.11, 2.2, (0, 0, 1.1), bark, r2=0.05, verts=10)
        needle = mat('needle', '#1f3a22', 0.9, noise=0.4, scale=40, bump=0.8)
        for i in range(5):
            z = 0.9 + i * 0.42; rad = 0.85 - i * 0.15
            o = cyl(rad, 0.55, (0, 0, z), needle, r2=0.05, verts=18); o.rotation_euler.z = random.uniform(0, 3)
            displace(o, 0.12, 3, seed * 7 + i)
    return f

def b_rock(seed):
    def f(sc):
        o = ball(0.45, (0, 0, 0.2), mat('rock', '#7a756a', 0.9, noise=0.35, scale=6, bump=0.6), scale=(1.2, 1, 0.7), sub=4)
        displace(o, 0.25, 1.5, seed)
        if seed % 2:
            o2 = ball(0.25, (0.45, -0.25, 0.1), mat('rock', '#7a756a', 0.9, noise=0.35, scale=6, bump=0.6), scale=(1, 1, 0.7), sub=4)
            displace(o2, 0.12, 1.5, seed + 5)
    return f

def b_fence(sc):
    wood = mat('log', '#5a3e26', 0.9, noise=0.3, scale=6, bump=0.5)
    cyl(0.09, 1.0, (0, 0, 0.5), wood, verts=10); cyl(0.09, 0.2, (0, 0, 1.1), wood, r2=0.0, verts=10)
    cyl(0.04, 1.0, (0, 0, 0.6), wood, verts=8, rot=(0, math.radians(90), math.radians(45)))

def b_stonewall(sc):
    st = mat('wallstone', '#857c6a', 0.95, noise=0.35, scale=4, bump=0.6)
    random.seed(3)
    for row in range(3):
        for i in range(3):
            o = ball(0.2, (-0.33 + i * 0.33 + (row % 2) * 0.12, 0, 0.13 + row * 0.2), st, scale=(1.05, 0.9, 0.62), sub=3)
            displace(o, 0.06, 2, row * 3 + i)
    box((1.0, 0.4, 0.06), (0, 0, 0.68), mat('cap', '#6e6656', 0.9, noise=0.2, scale=8))

def b_scarecrow(sc):
    wood = mat('stick', '#6a4a2a', 0.9, noise=0.2)
    cyl(0.04, 1.3, (0, 0, 0.65), wood, verts=8)
    cyl(0.035, 0.9, (0, 0, 1.0), wood, verts=8, rot=(math.radians(90), 0, 0))
    straw = straw_mat()
    ball(0.16, (0, 0, 1.32), straw, scale=(1, 1, 1.1))
    o = cyl(0.3, 0.42, (0, 0, 0.82), mat('rag', '#8a7a5a', 0.95, noise=0.3, scale=12, bump=0.3), r2=0.16, verts=12)
    cyl(0.28, 0.02, (0, 0, 1.45), straw, verts=24); cyl(0.12, 0.12, (0, 0, 1.52), straw, r2=0.06, verts=16)

# ================= 오픈소스 에셋 기반 (MakeHuman · Poly Haven) =================
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mh_human as MHH
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PH = f'{ROOT}/art/vendor/polyhaven'

def look_setup(sc):
    """입체감: 주광 + 반대쪽 테두리광 + 부드러운 하늘빛, 사진 같은 톤"""
    try:
        sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Punchy'
    except Exception: pass
    rim = bpy.data.lights.new('rim', 'SUN'); rim.energy = 2.6; rim.angle = math.radians(20); rim.color = (0.75, 0.85, 1.0)
    ro = bpy.data.objects.new('rim', rim); sc.collection.objects.link(ro)
    d = Vector((-0.6, -1.0, -0.5)).normalized(); ro.rotation_euler = (-d).to_track_quat('Z', 'Y').to_euler()
    for o in sc.objects:
        if o.name == 'sun': o.data.energy = 5.0

def ph_mat(name, tex, scale=1.0, tint=None, rough=None, bump=1.0):
    """Poly Haven 텍스처 재질 (상자 투영이라 UV 없이도 입힘)"""
    d = f'{PH}/tex/{tex}'
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale, scale, scale)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    def img(file, non_color=False):
        p = f'{d}/{file}'
        if not os.path.exists(p): return None
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(p); n.projection = 'BOX'; n.projection_blend = 0.25
        if non_color: n.image.colorspace_settings.name = 'Non-Color'
        nt.links.new(mp.outputs['Vector'], n.inputs['Vector']); return n
    df = img('diff.jpg')
    if df:
        if tint:
            mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1.0
            mix.inputs[7].default_value = tuple(pow(int(tint[i:i + 2], 16) / 255, 2.2) for i in (1, 3, 5)) + (1,)
            nt.links.new(df.outputs['Color'], mix.inputs[6]); nt.links.new(mix.outputs[2], b.inputs['Base Color'])
        else: nt.links.new(df.outputs['Color'], b.inputs['Base Color'])
    rg = img('rough.jpg', True)
    if rg and rough is None: nt.links.new(rg.outputs['Color'], b.inputs['Roughness'])
    elif rough is not None: b.inputs['Roughness'].default_value = rough
    nm = img('nor.jpg', True)
    if nm:
        nmap = nt.nodes.new('ShaderNodeNormalMap'); nmap.inputs['Strength'].default_value = bump
        nt.links.new(nm.outputs['Color'], nmap.inputs['Color']); nt.links.new(nmap.outputs['Normal'], b.inputs['Normal'])
    return m

def fabric(name, color, sheen=0.4):
    """천: 결 요철 + 주름 얼룩"""
    m = mat(name, color, 0.9, noise=0.16, scale=60, bump=0.15)
    b = m.node_tree.nodes['Principled BSDF']
    try: b.inputs['Sheen Weight'].default_value = sheen
    except Exception: pass
    return m

def skin_mat(color):
    m = mat('skin', color, 0.5, noise=0.06, scale=40, bump=0.05)
    b = m.node_tree.nodes['Principled BSDF']
    try:
        b.inputs['Subsurface Weight'].default_value = 0.25; b.inputs['Subsurface Radius'].default_value = (0.02, 0.01, 0.006)
    except Exception: pass
    return m

def import_ph(name, height=None, width=None, loc=(0, 0, 0), rotz=0.0):
    p = f'{PH}/models/{name}/{name}.gltf'
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=p)
    objs = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in objs if o.type == 'MESH']
    root = empty((0, 0, 0))
    for o in objs:
        if o.parent is None: o.parent = root
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    mn = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    mx = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    sz = mx - mn
    k = height / sz.z if height else (width / max(sz.x, sz.y) if width else 1)
    root.scale = (k, k, k)
    root.location = (loc[0] - (mn.x + mx.x) / 2 * k, loc[1] - (mn.y + mx.y) / 2 * k, loc[2] - mn.z * k)
    root.rotation_euler.z = rotz
    return root

# ---------- 사람 (MakeHuman 인체 + 조선 복식) ----------
def person(look):
    body, arm, J = MHH.build(look['targets'], 'body', look.get('height'))
    rig = empty((0, 0, 0)); arm.parent = rig
    skin = skin_mat(look.get('skin', '#c99476'))
    robe = fabric('robe', look['robe']); trou = fabric('trou', look.get('trousers', '#e4ddcc'), 0.2)
    shoes = mat('shoes', '#17130f', 0.55, noise=0.08, bump=0.1)
    reg = MHH.assign_regions(body, {'skin': skin, 'torso': robe, 'legs': trou, 'feet': shoes})
    hipz = (J['upperleg01.L____head'].z + J['upperleg01.R____head'].z) / 2
    # 겉옷: 몸통·팔을 부풀린 겉감 (팔 끝으로 갈수록 넓은 소매)
    def sleeve(v):
        return max(0.0, abs(v.co.y) - 0.16) * look.get('sleeve', 0.16)
    MHH.shell(body, {'torso'}, reg, 0.010, robe, 'jacket', extra=sleeve)
    # 치마폭 (철릭 아랫단 / 치마)
    top = hipz + look.get('skirt_top', 0.06); bot = look.get('skirt_bottom', 0.38)
    R0 = look.get('skirt_r', (0.16, 0.27))
    rings, segs = 10, 48; vs = []; fs = []
    for i in range(rings + 1):
        t = i / rings; z = top + (bot - top) * t; r = R0[0] + (R0[1] - R0[0]) * (t ** 0.8)
        for j in range(segs):
            a = j / segs * 2 * math.pi; rr = r * (1 + 0.035 * math.sin(a * 14) * t)      # 주름
            vs.append((math.cos(a) * rr * 0.95, math.sin(a) * rr * 1.08, z))
    for i in range(rings):
        for j in range(segs):
            a0 = i * segs + j; a1 = i * segs + (j + 1) % segs
            fs.append((a0, a1, a1 + segs, a0 + segs))
    me = bpy.data.meshes.new('skirt'); me.from_pydata(vs, [], fs); me.update()
    sk = bpy.data.objects.new('skirt', me); bpy.context.scene.collection.objects.link(sk)
    me.materials.append(robe); [setattr(p_, 'use_smooth', True) for p_ in me.polygons]
    MHH.copy_weights(body, sk, mix_root=look.get('skirt_rigid', 0.45))
    sk.modifiers.new('arm', 'ARMATURE').object = arm; sk.modifiers.new('sol', 'SOLIDIFY').thickness = 0.008
    sk.modifiers.new('sub', 'SUBSURF').levels = 1; sk.parent = arm
    # 띠
    if look.get('belt'):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.17, minor_radius=0.014, location=(0, 0, top + 0.01))
        bt = bpy.context.object; bt.scale = (0.95, 1.05, 1); put(bt, fabric('belt', look['belt']))
        bpy.ops.object.transform_apply(scale=True)
        MHH.copy_weights(body, bt, 0.6); bt.modifiers.new('arm', 'ARMATURE').object = arm; bt.parent = arm
    # 머리 부위 정보
    hv = [body.data.vertices[i].co for i, r in enumerate(reg) if r == 'head']
    topz = max(v.z for v in hv); cx = sum(v.x for v in hv) / len(hv); eyez = J['eye.L____head'].z
    # 머리카락 (이마 위·뒤통수)
    reg2 = ['hair' if (r == 'head' and (body.data.vertices[i].co.z > eyez + 0.035 or (body.data.vertices[i].co.x < cx - 0.02 and body.data.vertices[i].co.z > eyez - 0.06))) else 'x'
            for i, r in enumerate(reg)]
    hair = mat('hair', look.get('hair') or '#0e0b09', 0.45, noise=0.2, scale=200, bump=0.3)
    if look.get('hair', '#0e0b09'): MHH.shell(body, {'hair'}, reg2, 0.006, hair, 'hair')
    # 눈
    eye = mat('eye', '#120d0a', 0.15, noise=0)
    for sd in ('L', 'R'):
        ball(0.0105, J[f'eye.{sd}____head'] + Vector((0.004, 0, 0)), eye, sub=2)
        MHH.attach(bpy.context.object, arm, 'head')
    hat = look.get('hat', 'gat')
    if hat == 'gat':        # 갓: 반투명한 챙 + 원통 모자 + 갓끈
        c = Vector((cx, 0, topz))
        cyl(0.155, 0.005, c + Vector((0, 0, -0.012)), mat('gatbrim', '#0b0b0b', 0.35, noise=0.0, alpha=0.42), verts=48); MHH.attach(bpy.context.object, arm, 'head')
        cyl(0.052, 0.10, c + Vector((0, 0, 0.04)), mat('gatcrown', '#0b0b0b', 0.35, noise=0.0, alpha=0.8), r2=0.045, verts=32); MHH.attach(bpy.context.object, arm, 'head')
        bead = mat('bead', '#5a2a1a', 0.3, noise=0.05)
        for i in range(7):
            ball(0.006, c + Vector((0.05, 0.055 - i * 0.002, -0.06 - i * 0.022)), bead, sub=1); MHH.attach(bpy.context.object, arm, 'head')
    elif hat == 'bun':
        ball(0.045, Vector((cx - 0.075, 0, eyez - 0.02)), hair, scale=(1, 1.2, 0.9)); MHH.attach(bpy.context.object, arm, 'head')
        cyl(0.004, 0.13, Vector((cx - 0.08, 0, eyez - 0.02)), mat('binyeo', '#d0a040', 0.25, metal=0.9, noise=0), rot=(math.radians(90), 0, 0)); MHH.attach(bpy.context.object, arm, 'head')
    elif hat == 'band':
        bpy.ops.mesh.primitive_torus_add(major_radius=0.085, minor_radius=0.011, location=(cx, 0, eyez + 0.045)); put(bpy.context.object, fabric('band', look.get('band_color', '#cfc6ae')))
        MHH.attach(bpy.context.object, arm, 'head')
    if look.get('mask'):      # 복면 (코 아래를 가림)
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.098, depth=0.075, location=(cx + 0.012, 0, eyez - 0.06)); put(bpy.context.object, fabric('mask', look['mask']))
        MHH.attach(bpy.context.object, arm, 'head')
    if look.get('horns'):     # 뿔 (도깨비)
        for sd in (1, -1):
            cyl(0.03, 0.12, Vector((cx, 0.05 * sd, topz + 0.02)), mat('horn', look['horns'], 0.5, noise=0.2), r2=0.003, rot=(math.radians(-25 * sd), 0, 0), verts=12)
            MHH.attach(bpy.context.object, arm, 'head')
    if look.get('club'):      # 방망이
        hand = J['wrist.R____tail']; g = empty(hand)
        cyl(0.03, 0.75, (0, 0, 0.36), mat('club', '#5a3a1e', 0.8, noise=0.3), g, r2=0.06, verts=12)
        for i in range(5): ball(0.02, (0.05 * math.cos(i * 1.3), 0.05 * math.sin(i * 1.3), 0.5 + i * 0.05), mat('stud', '#888070', 0.4, metal=0.7), g, sub=1)
        g.rotation_euler = (0, math.radians(70), 0); bpy.context.view_layer.update()
        for ch in list(g.children): MHH.attach(ch, arm, 'wrist.R')
    if look.get('topknot', hat == 'gat'):
        ball(0.025, Vector((cx - 0.01, 0, topz + 0.01)), hair); MHH.attach(bpy.context.object, arm, 'head')
    if look.get('beard'):
        chin = min((v for v in hv if v.x > cx + 0.03), key=lambda v: v.z)
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.035, radius2=0.004, depth=0.09, location=(chin.x + 0.005, 0, chin.z - 0.03), rotation=(0, math.radians(180), 0))
        put(bpy.context.object, mat('beard', '#d8d4cc', 0.8, noise=0.3, scale=80, bump=0.4)); MHH.attach(bpy.context.object, arm, 'head')
    if look.get('apron'):
        box((0.01, 0.26, 0.5), (0.16, 0, hipz - 0.08), fabric('apron', look['apron']))
        ap = bpy.context.object; bpy.ops.object.transform_apply(scale=True)
        MHH.copy_weights(body, ap, 0.7); ap.modifiers.new('arm', 'ARMATURE').object = arm; ap.parent = arm
    if look.get('armor'):
        gold = mat('gold', '#d8a840', 0.22, metal=1.0, noise=0.05)
        iron = mat('iron', '#5a5e66', 0.28, metal=0.95, noise=0.12, scale=30, bump=0.2)
        # 두정갑 징: 겉옷 표면에 금빛 징을 촘촘히
        jk = bpy.data.objects.get('jacket'); skt = bpy.data.objects.get('skirt')
        studs = []
        for src, step in ((jk, 9), (skt, 5)):
            if not src: continue
            src.data.update()
            for i, v in enumerate(src.data.vertices):
                if i % step: continue
                if src is jk and abs(v.co.y) > 0.2: continue          # 소매엔 징 없음
                studs.append(v.co + v.normal * 0.012)
        bm = bmesh.new()
        for p_ in studs: bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.008, matrix=Matrix.Translation(p_))
        me = bpy.data.meshes.new('studs'); bm.to_mesh(me); bm.free()
        so = bpy.data.objects.new('studs', me); bpy.context.scene.collection.objects.link(so); me.materials.append(gold)
        MHH.copy_weights(body, so, 0.2); so.modifiers.new('arm', 'ARMATURE').object = arm; so.parent = arm
        # 어깨 갑옷
        for sd in ('L', 'R'):
            sh = J[f'upperarm01.{sd}____head']
            bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.075, location=sh + Vector((0, 0.02 if sd == 'L' else -0.02, 0.015)))
            o = bpy.context.object; o.scale = (1.15, 1.0, 0.75); put(o, iron)
            bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.02], context='VERTS'); bm.to_mesh(o.data); bm.free()
            o.modifiers.new('s', 'SOLIDIFY').thickness = 0.01
            MHH.attach(o, arm, f'upperarm01.{sd}')
            bpy.ops.mesh.primitive_torus_add(major_radius=0.07, minor_radius=0.006, location=sh + Vector((0, 0.02 if sd == 'L' else -0.02, 0.0)))
            t = bpy.context.object; t.scale = (1.15, 1.0, 1); put(t, gold); MHH.attach(t, arm, f'upperarm01.{sd}')
    if look.get('helm'):
        hv2 = [body.data.vertices[i].co for i, r in enumerate(reg) if r == 'head']
        top2 = max(v.z for v in hv2); cx2 = sum(v.x for v in hv2) / len(hv2)
        iron = mat('helm', '#4a4e56', 0.25, metal=0.95, noise=0.1, scale=40, bump=0.2)
        gold = mat('gold', '#d8a840', 0.22, metal=1.0, noise=0.05)
        c = Vector((cx2 - 0.005, 0, top2 - 0.06))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.118, location=c)
        hm = bpy.context.object; hm.scale = (1.05, 1.0, 1.05); put(hm, iron)
        bm = bmesh.new(); bm.from_mesh(hm.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context='VERTS'); bm.to_mesh(hm.data); bm.free()
        hm.modifiers.new('s', 'SOLIDIFY').thickness = 0.008; MHH.attach(hm, arm, 'head')
        bpy.ops.mesh.primitive_torus_add(major_radius=0.122, minor_radius=0.009, location=c); put(bpy.context.object, gold); MHH.attach(bpy.context.object, arm, 'head')
        # 챙 (차양)
        cyl(0.05, 0.006, c + Vector((0.12, 0, -0.005)), gold, rot=(0, math.radians(-15), 0), verts=20); bpy.context.object.scale = (1.4, 1.6, 1); MHH.attach(bpy.context.object, arm, 'head')
        # 드림 (목 가리개): 천 원뿔
        cyl(0.13, 0.14, c + Vector((-0.03, 0, -0.08)), fabric('drim', look.get('robe', '#7a1e1e')), r2=0.115, verts=32)
        dr = bpy.context.object
        bm = bmesh.new(); bm.from_mesh(dr.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().x > 0.06 or abs(f.normal.z) > 0.9], context='FACES'); bm.to_mesh(dr.data); bm.free()
        MHH.attach(dr, arm, 'head')
        # 꼭대기 창끝 + 붉은 상모
        cyl(0.012, 0.09, c + Vector((0, 0, 0.16)), gold, r2=0.002, verts=12); MHH.attach(bpy.context.object, arm, 'head')
        red = mat('tassel', '#c01818', 0.8, noise=0.25, scale=80, bump=0.3)
        for i in range(10):
            a_ = i / 10 * 2 * math.pi
            cyl(0.008, 0.09, c + Vector((math.cos(a_) * 0.02, math.sin(a_) * 0.02, 0.1)), red, r2=0.003, rot=(math.sin(a_) * 0.5, -math.cos(a_) * 0.5 - 0.3, 0), verts=6)
            MHH.attach(bpy.context.object, arm, 'head')
    if look.get('sword'):
        hand = J['wrist.R____tail']
        steel = mat('steel', '#dfe4ea', 0.14, metal=1.0, noise=0.03)
        g = empty(hand)
        L = look.get('blade', 0.6)
        box((0.05, 0.014, L), (0, 0, L / 2 + 0.05), steel, g); box((0.014, 0.016, L), (0.016, 0, L / 2 + 0.05), mat('edge', '#f4f8fc', 0.08, metal=1.0, noise=0), g)
        box((0.04, 0.13, 0.025), (0, 0, 0.04), mat('guard', '#c89a3a', 0.25, metal=0.9), g)
        cyl(0.014, 0.11, (0, 0, -0.03), mat('grip', '#2a1a10', 0.8), g, verts=10)
        g.rotation_euler = (0, math.radians(70), 0)        # 칼끝이 앞쪽 위로
        bpy.context.view_layer.update()
        for ch in list(g.children): MHH.attach(ch, arm, 'wrist.R')
    return rig, arm

def render_person(name, look, anims, w=260, h=270, ay=0.8):
    sc, co = reset(); look_setup(sc)
    rig, arm = person(look)
    info = frame(sc, co, w, h, ay); info['anims'] = {}
    for kind, nf in anims:
        info['anims'][kind] = nf
        for d in range(8):
            rig.rotation_euler.z = dir_angle(d)
            for f in range(nf):
                MHH.pose(arm, kind, f, nf); bpy.context.view_layer.update()
                render(sc, f'{OUT}/{name}_{kind}_{d}_{f}.png')
    MANIFEST[name] = info

def render_ph(name, model, w, h, ay, **kw):
    def f(sc):
        look_setup(sc); import_ph(model, **kw)
    render_static(name, f, w, h, ay)

# ---------- 집: Poly Haven 재질 ----------
_orig_mat = mat
def b_choga2(sc):
    look_setup(sc)
    global mat
    repl = {'wood': ph_mat('wood', 'oak_wood_planks', 2.0, tint='#9a7a5a'), 'mudwall': ph_mat('mud', 'clay_plaster', 1.2),
            'stonebase': ph_mat('stone', 'cobblestone_02', 1.5)}
    mat = lambda n, *a, **k: repl.get(n) or _orig_mat(n, *a, **k)
    global straw_mat
    _s = straw_mat; straw_mat = lambda: ph_mat('thatch', 'thatch_roof_angled', 0.9, tint='#e2bf72', bump=1.5)
    try: b_choga(sc)
    finally: mat = _orig_mat; straw_mat = _s

def b_giwa2(sc):
    look_setup(sc)
    global mat, tile_roof_mat
    repl = {'wood': ph_mat('wood', 'oak_wood_planks', 2.0, tint='#8a4a2a'), 'lime': ph_mat('lime', 'clay_plaster', 1.0, tint='#f0ece4'),
            'stonebase': ph_mat('stone', 'cobblestone_02', 1.2)}
    mat = lambda n, *a, **k: repl.get(n) or _orig_mat(n, *a, **k)
    _t = tile_roof_mat; tile_roof_mat = lambda: ph_mat('giwa', 'grey_roof_tiles', 1.4, bump=1.6)
    try: b_giwa(sc)
    finally: mat = _orig_mat; tile_roof_mat = _t

def b_stonewall2(sc):
    look_setup(sc)
    global mat
    rk = ph_mat('ws', 'rock_ground', 2.0)
    mat = lambda n, *a, **k: rk if n in ('wallstone', 'cap') else _orig_mat(n, *a, **k)
    try: b_stonewall(sc)
    finally: mat = _orig_mat

MALE = {'universal-male-young-averagemuscle-averageweight': 0.6, 'universal-male-young-maxmuscle-averageweight': 0.4, 'asian-male-young': 1.0}
OLD = {'universal-male-old-averagemuscle-averageweight': 1.0, 'asian-male-old': 1.0}
FEMALE = {'universal-female-young-averagemuscle-averageweight': 1.0, 'asian-female-young': 1.0}
HERO = {'universal-male-young-maxmuscle-averageweight': 0.85, 'universal-male-young-averagemuscle-averageweight': 0.15, 'asian-male-young': 1.0}
HEAVY = {'universal-male-young-averagemuscle-maxweight': 0.6, 'universal-male-young-maxmuscle-averageweight': 0.4, 'asian-male-young': 1.0}

JOBS = [
    ('choga', lambda: render_static('choga', b_choga2, 420, 360, 0.72)),
    ('giwa', lambda: render_static('giwa', b_giwa2, 520, 480, 0.74)),
    ('stonewall', lambda: render_static('stonewall', b_stonewall2, 160, 140, 0.72)),
    ('fence', lambda: render_static('fence', b_fence, 120, 200, 0.85)),
    ('scarecrow', lambda: render_static('scarecrow', b_scarecrow, 240, 260, 0.82)),
    ('tree1', lambda: render_ph('tree1', 'island_tree_01', 400, 440, 0.86, height=3.2)),
    ('tree2', lambda: render_ph('tree2', 'island_tree_02', 400, 440, 0.86, height=3.0)),
    ('tree3', lambda: render_ph('tree3', 'tree_small_02', 360, 400, 0.86, height=2.6)),
    ('pine1', lambda: render_ph('pine1', 'pine_tree_01', 380, 500, 0.88, height=3.8)),
    ('pine2', lambda: render_ph('pine2', 'fir_tree_01', 380, 500, 0.88, height=3.6)),
    ('rock1', lambda: render_ph('rock1', 'boulder_01', 220, 170, 0.72, width=1.1)),
    ('rock2', lambda: render_ph('rock2', 'rock_moss_set_01', 220, 170, 0.72, width=1.2)),
    ('rock3', lambda: render_ph('rock3', 'namaqualand_boulder_02', 220, 170, 0.72, width=1.0)),
    ('shrub1', lambda: render_ph('shrub1', 'shrub_01', 180, 160, 0.78, height=0.7)),
    ('shrub2', lambda: render_ph('shrub2', 'shrub_02', 180, 160, 0.78, height=0.7)),
    ('fern', lambda: render_ph('fern', 'fern_02', 160, 140, 0.78, height=0.5)),
    ('stump', lambda: render_ph('stump', 'tree_stump_01', 160, 140, 0.75, width=0.6)),
    ('barrels', lambda: render_ph('barrels', 'wooden_barrels_01', 200, 200, 0.78)),
    ('crate', lambda: render_ph('crate', 'wooden_crate_01', 160, 160, 0.78)),
    ('basket', lambda: render_ph('basket', 'wicker_basket_01', 120, 110, 0.75)),
    ('lantern', lambda: render_ph('lantern', 'wooden_lantern_01', 120, 160, 0.82)),
    ('firepit', lambda: render_ph('firepit', 'stone_fire_pit', 200, 160, 0.72)),
    ('hero', lambda: render_person('hero', {'targets': HERO, 'height': 1.62, 'robe': '#7a1a1a', 'trousers': '#d8d0c0', 'belt': '#1c2a4a', 'sword': True, 'blade': 0.82,
                                    'armor': True, 'helm': True, 'sleeve': 0.06, 'skirt_bottom': 0.42, 'skirt_r': (0.17, 0.28)}, w=300, h=320, ay=0.82,
                                   anims=
                                   [('idle', 1), ('walk', 4), ('attack', 4), ('hit', 2), ('death', 4)])),
    ('hero_test', lambda: render_person('hero_test', {'targets': HERO, 'height': 1.62, 'robe': '#7a1a1a', 'trousers': '#d8d0c0', 'belt': '#1c2a4a', 'sword': True, 'blade': 0.82,
                                    'armor': True, 'helm': True, 'sleeve': 0.06, 'skirt_bottom': 0.42, 'skirt_r': (0.17, 0.28)}, [('idle', 1), ('attack', 4)], w=300, h=320, ay=0.82)),
    ('npc_guide', lambda: render_person('npc_guide', {'targets': OLD, 'robe': '#4d6a48', 'belt': '#2e2a22', 'beard': True, 'skirt_bottom': 0.18, 'skin': '#c08a6c'}, [('idle', 1)])),
    ('npc_shop', lambda: render_person('npc_shop', {'targets': FEMALE, 'robe': '#a8385c', 'trousers': '#efe4dc', 'hat': 'bun', 'skirt_top': 0.2,
                                                    'skirt_bottom': 0.02, 'skirt_r': (0.15, 0.36), 'skirt_rigid': 0.75, 'sleeve': 0.08, 'skin': '#d6a488'}, [('idle', 1)])),
    ('npc_smith', lambda: render_person('npc_smith', {'targets': HEAVY, 'robe': '#6e5e4c', 'hat': 'band', 'apron': '#3a2e22', 'belt': '#222222',
                                                      'sleeve': 0.04, 'skirt_bottom': 0.5, 'skin': '#b07a5a'}, [('idle', 1)])),
    ('test', lambda: (render_person('test_hero', {'targets': MALE, 'robe': '#24406e', 'belt': '#8e2222', 'sword': True}, [('idle', 1), ('attack', 4)]),
                      render_person('test_shop', {'targets': FEMALE, 'robe': '#a8385c', 'hat': 'bun', 'skirt_top': 0.2, 'skirt_bottom': 0.02, 'skirt_r': (0.15, 0.36), 'skirt_rigid': 0.75, 'sleeve': 0.08}, [('idle', 1)]))),
    ('rat', lambda: render_beast('rat', 'rat', [('idle', 1), ('walk', 4), ('attack', 4)], 140, 110)),
    ('boar', lambda: render_beast('boar', 'boar', [('idle', 1), ('walk', 4), ('attack', 4)], 220, 180)),
]
for name, job in (JOBS if __name__ == '__main__' else []):
    if ONLY and name not in ONLY: continue
    if not ONLY and name in ('test', 'hero_test'): continue
    print('== render', name, flush=True)
    try: job()
    except Exception as e:
        import traceback; traceback.print_exc(); print('!! FAILED', name, e, flush=True)
    _mf = f'{OUT}/manifest.json'; _old = json.load(open(_mf)) if os.path.exists(_mf) else {}
    _old.update(MANIFEST); json.dump(_old, open(_mf, 'w'), ensure_ascii=False, indent=1)
if __name__ == '__main__':
    mf = f'{OUT}/manifest.json'
    old = json.load(open(mf)) if os.path.exists(mf) else {}
    old.update(MANIFEST)
    json.dump(old, open(mf, 'w'), ensure_ascii=False, indent=1)
    print('done', len(MANIFEST))
