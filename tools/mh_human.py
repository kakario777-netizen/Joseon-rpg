# MakeHuman(CC0) 기본 인체 → Blender 사람 모델 (뼈대·가중치 포함), 조선 복식 입히기
import bpy, bmesh, json, math, os
from mathutils import Vector, Matrix, kdtree

MH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'art/vendor/makehuman')
HEIGHT = 1.45   # 게임 단위(칸) 키

def _load_obj():
    verts, faces = [], []
    grp = None
    for line in open(f'{MH}/base.obj'):
        if line.startswith('v '):
            _, x, y, z = line.split()[:4]; verts.append([float(x), float(y), float(z)])
        elif line.startswith('g '):
            grp = line.split()[1]
        elif line.startswith('f ') and grp == 'body':
            faces.append([int(p.split('/')[0]) - 1 for p in line.split()[1:]])
    return verts, faces

def _apply_targets(verts, targets):
    for name, w in targets.items():
        if not w: continue
        for line in open(f'{MH}/targets/{name}.target'):
            if not line or line[0] == '#' or not line.strip(): continue
            p = line.split(); i = int(p[0])
            verts[i][0] += w * float(p[1]); verts[i][1] += w * float(p[2]); verts[i][2] += w * float(p[3])

def build(targets, name='human', height=None):
    verts, faces = _load_obj()
    _apply_targets(verts, targets)
    used = sorted({i for f in faces for i in f})
    ys = [verts[i][1] for i in used]; y0, y1 = min(ys), max(ys)
    s = (height or HEIGHT) / (y1 - y0)
    # MakeHuman (x 왼쪽, y 위, z 앞) → Blender (앞 +X, 왼쪽 +Y, 위 +Z)
    B = [Vector((v[2] * s, v[0] * s, (v[1] - y0) * s)) for v in verts]
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in B], [], faces); me.update()
    body = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(body)
    # 뼈대
    sk = json.load(open(f'{MH}/default.mhskel'))
    J = {k: sum((B[i] for i in idx), Vector()) / len(idx) for k, idx in sk['joints'].items()}
    ad = bpy.data.armatures.new(name + '_rig'); arm = bpy.data.objects.new(name + '_rig', ad)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for bn, b in sk['bones'].items():
        eb = ad.edit_bones.new(bn); eb.head = J[b['head']]; eb.tail = J[b['tail']]
        if (eb.tail - eb.head).length < 1e-4: eb.tail = eb.head + Vector((0, 0, 0.01))
    for bn, b in sk['bones'].items():
        if b.get('parent'): ad.edit_bones[bn].parent = ad.edit_bones[b['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    # 가중치
    W = json.load(open(f'{MH}/default_weights.mhw'))['weights']
    for bn, pairs in W.items():
        vg = body.vertex_groups.new(name=bn)
        for vi, w in pairs: vg.add([vi], w, 'REPLACE')
    # 쓰지 않는 보조 꼭짓점 지우기
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    sub = body.modifiers.new('sub', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    m = body.modifiers.new('arm', 'ARMATURE'); m.object = arm
    body.modifiers.move(1, 0)   # 뼈대 → 매끈하게 순서
    body.parent = arm
    return body, arm, J

def dominant_bone(obj, v):
    best, bw = None, 0
    for g in v.groups:
        if g.weight > bw: bw = g.weight; best = obj.vertex_groups[g.group].name
    return best or ''

def region_of(bone):
    b = bone
    if b.startswith(('foot', 'toe')): return 'feet'
    if b.startswith(('upperleg', 'lowerleg')): return 'legs'
    if b.startswith(('wrist', 'finger', 'metacarpal')): return 'hands'
    if b.startswith(('head', 'neck', 'jaw', 'eye', 'oculi', 'orbicularis', 'levator', 'temporalis', 'risorius', 'oris', 'tongue', 'special')): return 'head'
    return 'torso'   # 척추, 골반, 어깨, 팔

def assign_regions(body, mats):
    """얼굴·손=피부, 몸통·팔=옷, 다리=바지, 발=신"""
    me = body.data
    for m in ('skin', 'torso', 'legs', 'feet'): me.materials.append(mats[m])
    idx = {'head': 0, 'hands': 0, 'torso': 1, 'legs': 2, 'feet': 3}
    reg = [region_of(dominant_bone(body, v)) for v in me.vertices]
    for p in me.polygons:
        rs = [reg[i] for i in p.vertices]
        r = max(set(rs), key=rs.count); p.material_index = idx[r]
    return reg

def copy_weights(src, dst, mix_root=0.0):
    """dst 각 꼭짓점에 src에서 가장 가까운 꼭짓점의 가중치를 복사"""
    kd = kdtree.KDTree(len(src.data.vertices))
    for v in src.data.vertices: kd.insert(v.co, v.index)
    kd.balance()
    names = [g.name for g in src.vertex_groups]
    for n in names:
        if n not in dst.vertex_groups: dst.vertex_groups.new(name=n)
    root = dst.vertex_groups.get('root') or dst.vertex_groups.new(name='root')
    for v in dst.data.vertices:
        co, i, _ = kd.find(v.co)
        for g in src.data.vertices[i].groups:
            dst.vertex_groups[names[g.group]].add([v.index], g.weight * (1 - mix_root), 'REPLACE')
        if mix_root: root.add([v.index], mix_root, 'ADD')

def shell(body, keep_regions, reg, offset, mat, name, extra=None):
    """몸을 복제해 옷 겉감을 만듦 (법선 방향으로 부풀림)"""
    me = body.data.copy(); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    for g in body.vertex_groups: ob.vertex_groups.new(name=g.name)
    for v in me.vertices:
        for g in body.data.vertices[v.index].groups: ob.vertex_groups[g.group].add([v.index], g.weight, 'REPLACE')
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    kill = [f for f in bm.faces if sum(1 for v in f.verts if reg[v.index] in keep_regions) < len(f.verts)]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    bm.normal_update()
    for v in bm.verts:
        d = offset + (extra(v) if extra else 0)
        v.co += v.normal * d
    bm.to_mesh(me); bm.free()
    me.materials.clear(); me.materials.append(mat)
    for p in me.polygons: p.use_smooth = True
    ob.modifiers.new('sub', 'SUBSURF').levels = 1
    m = ob.modifiers.new('arm', 'ARMATURE'); m.object = body.parent; ob.modifiers.move(1, 0)
    sol = ob.modifiers.new('thick', 'SOLIDIFY'); sol.thickness = 0.006
    ob.parent = body.parent
    return ob

def attach(obj, arm, bone):
    """물체를 뼈에 붙임 (지금 자리 그대로)"""
    mw = obj.matrix_world.copy()
    obj.parent = arm; obj.parent_type = 'BONE'; obj.parent_bone = bone
    bpy.context.view_layer.update()
    obj.matrix_world = mw

# ---------- 자세 ----------
def rot(arm, bone, axis, deg, pre=None):
    """뼈를 세상 축 기준으로 회전 (뼈 roll과 무관)"""
    pb = arm.pose.bones[bone]; pb.rotation_mode = 'QUATERNION'
    M = arm.data.bones[bone].matrix_local
    R = Matrix.Rotation(math.radians(deg), 4, axis)
    if pre is not None: R = R @ pre
    pb.rotation_quaternion = (M.inverted() @ R @ M).to_quaternion()
    return R

def rest_arm_angle(arm, side):
    b = arm.data.bones['upperarm01.' + side]
    d = (b.tail_local - b.head_local).normalized()
    return math.degrees(math.atan2(abs(d.y), -d.z))     # 수직에서 벌어진 각도

def clear_pose(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    arm.rotation_euler = (0, 0, 0); arm.location = (0, 0, 0)

def pose(arm, kind, f, nf):
    clear_pose(arm)
    X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))
    aL = rest_arm_angle(arm, 'L') - 10; aR = rest_arm_angle(arm, 'R') - 10
    downL = Matrix.Rotation(math.radians(-aL), 4, X); downR = Matrix.Rotation(math.radians(aR), 4, X)
    t = f / max(1, nf)
    if kind == 'idle':
        rot(arm, 'upperarm01.L', Y, -4, downL); rot(arm, 'upperarm01.R', Y, -10, downR)
        rot(arm, 'lowerarm01.R', Y, -18)
    elif kind == 'walk':
        a = math.sin(t * 2 * math.pi) * 28
        rot(arm, 'upperleg01.L', Y, -a); rot(arm, 'upperleg01.R', Y, a)
        rot(arm, 'lowerleg01.L', Y, max(0, a) * 1.1 + 6); rot(arm, 'lowerleg01.R', Y, max(0, -a) * 1.1 + 6)
        rot(arm, 'upperarm01.L', Y, a * 0.8, downL); rot(arm, 'upperarm01.R', Y, -a * 0.8, downR)
        rot(arm, 'lowerarm01.L', Y, -12); rot(arm, 'lowerarm01.R', Y, -16)
        arm.location.z = -abs(math.sin(t * 2 * math.pi)) * 0.012
    elif kind == 'attack':
        sh = [-60, -160, -95, -25][f]; el = [-40, -30, -10, -15][f]
        rot(arm, 'upperarm01.R', Y, sh, downR); rot(arm, 'lowerarm01.R', Y, el)
        rot(arm, 'upperarm01.L', Y, [5, 15, -10, 0][f], downL)
        rot(arm, 'spine03', Vector((0, 0, 1)), [10, 18, -14, -6][f])
        rot(arm, 'upperleg01.L', Y, [-10, -15, -24, -12][f]); rot(arm, 'upperleg01.R', Y, [8, 12, 16, 8][f])
        rot(arm, 'lowerleg01.L', Y, 10); rot(arm, 'lowerleg01.R', Y, 14)
    elif kind == 'hit':
        rot(arm, 'spine03', Y, [8, 14][f]); rot(arm, 'neck01', Y, 10)
        rot(arm, 'upperarm01.L', Y, 20, downL); rot(arm, 'upperarm01.R', Y, 20, downR)
    elif kind == 'death':
        k = [0.25, 0.55, 0.85, 1.0][f]
        rot(arm, 'lowerleg01.L', Y, 50 * k); rot(arm, 'lowerleg01.R', Y, 40 * k)
        rot(arm, 'upperleg01.L', Y, -30 * k); rot(arm, 'upperleg01.R', Y, -20 * k)
        rot(arm, 'upperarm01.L', Y, -40 * k, downL); rot(arm, 'upperarm01.R', Y, -60 * k, downR)
        arm.rotation_euler.y = math.radians(-82 * k); arm.location.x = -0.25 * k; arm.location.z = 0.05 * k
