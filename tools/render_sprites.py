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
    sc.cycles.samples = 48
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
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.62, 0.70, 0.82, 1); bg.inputs[1].default_value = 0.55
    # 해: 화면 왼쪽 위에서
    sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.6; sun.angle = math.radians(6); sun.color = (1.0, 0.95, 0.86)
    so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
    d = Vector((1.0, 0.25, -1.25)).normalized(); so.rotation_euler = (-d).to_track_quat('Z', 'Y').to_euler()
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
        ball(0.112, (-0.025, 0, 0.03), mat('hair', look.get('hair', '#151210'), 0.5, noise=0.1), head, scale=(1, 1, 1))
    if look.get('beard'):
        ball(0.05, (0.08, 0, -0.08), blk, head, scale=(0.7, 1.2, 1.4))
    hat = look.get('hat', 'gat')
    if hat == 'gat':        # 갓: 넓은 챙 + 원통 모자
        cyl(0.30, 0.012, (0, 0, 0.085), mat('gatbrim', '#0d0d0d', 0.4, noise=0.0, alpha=0.82), head, verts=40)
        cyl(0.085, 0.16, (0, 0, 0.17), blk, head, r2=0.075, verts=24)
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
    cyl(0.06, 1.3, (0, 0, 2.47), mat('ridge', '#e8e4dc', 0.6, noise=0), rot=(0, math.radians(90), 0))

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

JOBS = [
    ('choga', lambda: render_static('choga', b_choga, 360, 340, 0.74)),
    ('giwa', lambda: render_static('giwa', b_giwa, 520, 480, 0.74)),
    ('tree1', lambda: render_static('tree1', b_tree(1), 260, 340, 0.88)),
    ('tree2', lambda: render_static('tree2', b_tree(2), 260, 340, 0.88)),
    ('tree3', lambda: render_static('tree3', b_tree(3), 260, 340, 0.88)),
    ('pine1', lambda: render_static('pine1', b_pine(1), 240, 380, 0.88)),
    ('pine2', lambda: render_static('pine2', b_pine(2), 240, 380, 0.88)),
    ('rock1', lambda: render_static('rock1', b_rock(1), 200, 150, 0.7)),
    ('rock2', lambda: render_static('rock2', b_rock(2), 200, 150, 0.7)),
    ('fence', lambda: render_static('fence', b_fence, 120, 200, 0.85)),
    ('stonewall', lambda: render_static('stonewall', b_stonewall, 160, 140, 0.72)),
    ('scarecrow', lambda: render_static('scarecrow', b_scarecrow, 160, 240, 0.85)),
    ('hero', lambda: render_human('hero', {'robe': '#2d4f8a', 'sword': True}, [('idle', 1), ('walk', 4), ('attack', 4)])),
    ('npc_guide', lambda: render_human('npc_guide', {'robe': '#4a7a4a', 'beard': True, 'skirt': 0.62, 'belt': '#3a3a2a'}, [('idle', 1)])),
    ('npc_shop', lambda: render_human('npc_shop', {'robe': '#b5466a', 'trousers': '#f0e6e0', 'hat': 'bun', 'skirt': 0.8, 'belt': '#f0e0c0', 'belt_tail': False}, [('idle', 1)])),
    ('npc_smith', lambda: render_human('npc_smith', {'robe': '#7a6a58', 'hat': 'band', 'apron': '#4a3a2a', 'belt': '#2a2a2a'}, [('idle', 1)])),
    ('rat', lambda: render_beast('rat', 'rat', [('idle', 1), ('walk', 4), ('attack', 4)], 140, 110)),
    ('boar', lambda: render_beast('boar', 'boar', [('idle', 1), ('walk', 4), ('attack', 4)], 220, 180)),
]
for name, job in JOBS:
    if ONLY and name not in ONLY: continue
    print('== render', name, flush=True)
    job()
mf = f'{OUT}/manifest.json'
old = json.load(open(mf)) if os.path.exists(mf) else {}
old.update(MANIFEST)
json.dump(old, open(mf, 'w'), ensure_ascii=False, indent=1)
print('done', len(MANIFEST))
