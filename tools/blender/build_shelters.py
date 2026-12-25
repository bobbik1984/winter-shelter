"""Build the seven shelter models (plus BasicCave) procedurally in Blender 4.x.

Run:  blender --background --python tools/blender/build_shelters.py -- assets/models/shelters [--only RaisedCave,LeanTo] [--preview <dir>]

For every shelter two files:
  <Preset>.glb          the shelter seen from outside. One object per build part, named
                        "s<a>_<b>__<label>": visible while a <= stage <= b. Materials are named
                        (Snow, SnowIn, Dark, Bough, Wood, Rock, Glow, Metal, Bag) and the game swaps
                        in its own snow / wood / bough materials by name.
  <Preset>_section.glb  the finished shelter cut along its entrance axis (local x = 0), only the
                        x <= 0 half, for the "Enter the shelter" view. Cut faces get their own lighter
                        material, and lighting (sky, sun from the camera side, ambient occlusion, the
                        candle) is baked into vertex colours: the game draws it unshaded, like a diagram.

Everything is modelled in Godot site-local coordinates (+Y up, +Z = entrance direction, origin on the
ground) and converted to Blender's Z-up only at export, so the numbers here match shelter_site.gd and
shelter_interior.gd (labels, figure spot, camera).
"""
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = ARGS[0] if ARGS else "assets/models/shelters"
ONLY = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else []
PREVIEW = ARGS[ARGS.index("--preview") + 1] if "--preview" in ARGS else ""

# Godot (x, y, z) -> Blender (x, -z, y)
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

COLORS = {
    "Snow": (0.86, 0.90, 0.97), "SnowIn": (0.50, 0.62, 0.84), "SnowCut": (0.97, 0.98, 1.0),
    # 2026-11-09 枝条 / 木头 / 干草的颜色跟来源物体走（scripts/world/env_palette.gd）：枝条 = 云杉的蓝绿，
    # 木头 = 枯木的灰褐，干草 = 草丛的稻草色。洞内剖面不受光、按 1.5 倍直接显示，所以数值比世界里的材质低（色相相同）。
    "Dark": (0.05, 0.07, 0.12), "Bough": (0.05, 0.13, 0.085), "BoughCut": (0.10, 0.19, 0.14),
    "Wood": (0.17, 0.15, 0.13), "WoodCut": (0.27, 0.24, 0.21), "Rock": (0.36, 0.34, 0.32),
    "RockCut": (0.52, 0.50, 0.47), "Bag": (0.52, 0.24, 0.11), "Pad": (0.78, 0.46, 0.08),
    "Glow": (1.0, 0.66, 0.30), "Candle": (0.95, 0.90, 0.75), "Metal": (0.40, 0.48, 0.60),
    "Grass": (0.50, 0.42, 0.27), "Pack": (0.26, 0.32, 0.19),
}
CUT_OF = {"Snow": "SnowCut", "SnowIn": "SnowCut", "Wood": "WoodCut", "Rock": "RockCut", "Bough": "BoughCut",
          "Bag": "Bag", "Pad": "Pad", "Metal": "Metal", "Grass": "Grass", "Pack": "Pack", "Candle": "Candle", "Glow": "Glow"}

rng = random.Random(7)

# ---------------------------------------------------------------- scene helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    c = COLORS[name]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1.0)
    m.diffuse_color = (*c, 1.0)
    if name == "Glow":
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Emission Color"].default_value = (*c, 1.0)
        b.inputs["Emission Strength"].default_value = 3.0
    return m

def to_obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(material))
    return o

def apply_mod(o, mod):
    with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):
        bpy.ops.object.modifier_apply(modifier=mod.name)

def boolean(o, cutter, op="DIFFERENCE"):
    """Exact boolean; new faces take the cutter's material (so a cavity cutter paints the inside)."""
    m = o.modifiers.new("b", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    m.use_hole_tolerant = True
    m.material_mode = "TRANSFER"
    apply_mod(o, m)

def kill(o):
    bpy.data.objects.remove(o, do_unlink=True)

# ---------------------------------------------------------------- shapes (Godot coordinates)
def bm_ell(c, r, segs=40, rings=20):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(r), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return bm

def bm_box(c, size, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.45), segments=2, affect="EDGES", profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return bm

def bm_cyl(a, b, r1, r2=None, segs=10):
    r2 = r1 if r2 is None else r2
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=d.length)
    m = Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm

def lumpy(bm, amp, scale=1.2, seed=0.0, up_only=False):
    """Organic snow: push vertices along their normal by smooth 3-D noise."""
    bm.normal_update()
    off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in bm.verts:
        n = noise.noise(v.co * scale + off) + 0.5 * noise.noise(v.co * scale * 2.3 + off)
        if up_only and v.normal.y < 0.2:
            continue
        v.co += v.normal * amp * n
    return bm

def transform(bm, m):
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm

def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")

def rot_x(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")

def rot_z(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")

# ---------------------------------------------------------------- parts
class Part:
    """One build part. make() returns a fresh bmesh in Godot coords.
    stages: (a, b) exterior visibility, or None = section only. sec: drawn in the section.
    cut: 'bool' (closed solid, boolean-cut at x = 0), 'drop' (keep whole if its centre is at x <= 0.05),
    'none' (keep as is)."""
    def __init__(self, label, make, material, stages=(1, 5), sec=True, cut="bool", cutters=(), shade=True):
        self.label, self.make, self.material, self.stages, self.sec, self.cut = label, make, material, stages, sec, cut
        self.cutters = cutters  # [(make, material)] subtracted before anything else (cavities, doors)
        self.shade = shade

def build_obj(p, name, half=False):
    # 精确布尔偶尔会退化（整件只剩几个顶点）：换一个切面位置重来
    for off in (0.0123, 0.0171, 0.0237, 0.0309, 0.0052, 0.0381, -0.0145, -0.0271, 0.0432):
        o = _build_once(p, name, half, off)
        if not half or len(o.data.vertices) >= 40 or len(p.make().verts) < 60:
            return o
        print("WARN boolean degenerated for", name, "at", off, "- retrying")
        kill(o)
    raise RuntimeError(f"Degenerate cutaway: {name}")

def _build_once(p, name, half, off):
    o = to_obj(name, p.make(), p.material)
    if half:
        # 剖面：先把实体切成一半，再挖洞（顺序反过来时，挖空后的网格切开会退化）
        # 切面放在 x ≈ 0.01：正好 x = 0 会穿过通风管 / 隧道圆柱的顶点，精确布尔会退化
        cutter = to_obj("cutter", bm_box((50.0 + off, 0, 0), (100, 100, 100)), CUT_OF.get(p.material, p.material))
        boolean(o, cutter)
        kill(cutter)
    for mk, m in p.cutters:
        c = to_obj(name + "_cut", mk(), m)
        boolean(o, c)
        kill(c)
    return o

# ---------------------------------------------------------------- shared furniture
def bed_parts(x, y, z, half_w=0.36, length=2.0, bag=True):
    out = [Part("bed", lambda: lumpy(bm_box((x, y + 0.035, z), (half_w * 2, 0.07, length), 0.03), 0.015, 6.0, 3), "Bough", None)]
    # Uneven overlapping spruce tips along the visible edge of the sleeping mat.
    fringe = [lambda i=i: bm_cyl((x, y + 0.04, z - length * 0.46 + i * length / 22),
                                  (x + half_w + 0.065 * math.sin(i * 7), y + 0.048 + 0.018*math.cos(i*5), z - length * 0.39 + 0.06*math.sin(i*3) + i * length / 22),
                                  0.054, 0.009, 6) for i in range(20)]
    out.append(Part("fringe", merge(*fringe), "Bough", None, cut="none"))
    if bag:
        def quilt():
            # Round the foot end and pinch transverse seams into one continuous shell.
            bm = bm_ell((0, 0, 0), (1, 1, 1), 36, 18)
            for v in bm.verts:
                u, h, t = v.co
                seam = 0.90 + 0.10 * math.cos(8 * math.pi * t)
                v.co = (x + half_w * 0.88 * u, y + 0.13 + 0.086 * h * seam,
                        z + length * 0.46 * math.copysign(abs(t) ** 0.74, t))
            return bm
        out.append(Part("bag", quilt, "Bag", None))
        out.append(Part("pillow", lambda: bm_ell((x, y + 0.13, z - length * 0.44), (half_w * 0.74, 0.07, 0.16), 12, 8), "Pad", None))
    return out

def candle_parts(p):
    x, y, z = p
    return [Part("candle", lambda: bm_cyl((x, y, z), (x, y + 0.12, z), 0.03), "Candle", None),
            Part("flame", lambda: bm_ell((x, y + 0.16, z), (0.022, 0.04, 0.022), 10, 6), "Glow", None)]

def gear_parts(x, z, yaw=20.0, y=0.0):
    """Backpack leaning on the wall + a snow shovel: the north star's cave has the same."""
    return [Part("pack", lambda: transform(bm_box((0, 0.3, 0), (0.42, 0.6, 0.26), 0.07), Matrix.Translation((x, y, z)) @ rot_y(yaw) @ rot_x(-10)), "Pack", None),
            Part("packlid", lambda: transform(bm_box((0, 0.62, 0), (0.40, 0.12, 0.28), 0.05), Matrix.Translation((x, y, z)) @ rot_y(yaw) @ rot_x(-10)), "Bag", None),
            Part("shovel_shaft", lambda: bm_cyl((x + 0.35, y, z - 0.15), (x + 0.30, y + 0.85, z - 0.32), 0.018), "Wood", None),
            Part("shovel_blade", lambda: transform(bm_box((0, 0.12, 0), (0.22, 0.26, 0.02), 0.01), Matrix.Translation((x + 0.36, y, z - 0.1)) @ rot_x(-18)), "Metal", None)]

def bough_clump(c, size, length_dir, up_hint=(0, 1, 0), spin=0.0):
    """One spruce bough: a flat, slightly arched spray (low poly). Its length runs along `length_dir`
    and it lies flat against the surface whose normal is roughly `up_hint` (a roof, the ground)."""
    za = Vector(length_dir).normalized()
    xa = Vector(up_hint).cross(za)
    if xa.length < 1e-4:
        xa = Vector((1, 0, 0))
    xa.normalize()
    ya = za.cross(xa).normalized()
    basis = Matrix((xa, ya, za)).transposed().to_4x4()
    # Seed by position, not the export pass: occlusion, exterior and cutaway agree.
    seed = sum(round(v * 997) * k for v, k in zip(c, (113, 47, 31)))
    def mk():
        rng = random.Random(seed)
        bm = bmesh.new()
        def spray(start, end, width, loft):
            # Closed keeled fans with independent lengths, not a serrated sheet.
            a, b = Vector(start), Vector(end)
            mid = a.lerp(b, rng.uniform(0.38, 0.58))
            side = Vector((b.z-a.z, 0, a.x-b.x)).normalized() * width
            up = Vector((0, loft, 0))
            ring = [bm.verts.new(v * size) for v in
                    (mid+side, mid+up, mid-side, mid-up*0.55)]
            root, tip = bm.verts.new(a*size), bm.verts.new(b*size)
            for i, v in enumerate(ring):
                w = ring[(i+1)%4]
                bm.faces.new((root,w,v))
                bm.faces.new((tip,v,w))
        lean = rng.uniform(-0.11, 0.11)
        spray((0,0,-0.55), (lean,-0.085,0.62), 0.145, 0.115)
        for side in (-1,1):
            for i in range(4):
                z = -0.44 + i*0.19 + rng.uniform(-0.055,0.055)
                reach = rng.uniform(0.26,0.43) * (1-0.11*i)
                spray((lean*(z+0.45),0.02,z),
                      (side*reach+lean*(z+0.5), rng.uniform(-0.14,0.06), z+rng.uniform(0.28,0.53)),
                      rng.uniform(0.085,0.15), rng.uniform(0.065,0.135))
        return transform(bm, Matrix.Translation(c) @ basis @ Matrix.Rotation(math.radians(spin), 4, "Y"))
    return mk

def thatch(origin, along, down, n_along, n_down, size, jitter=0.12, seed=1):
    """Shingled boughs over a roof plane: rows from the top (origin) going `down`, each row along `along`."""
    r = random.Random(seed)
    o, a, d = Vector(origin), Vector(along), Vector(down)
    normal = a.cross(d).normalized()
    if normal.y < 0:
        normal = -normal
    makers = []
    for i in range(n_down):
        for k in range(n_along):
            t = (k + (0.5 if i % 2 else 0.0)) / max(n_along - 1, 1)
            if t > 1.0:
                continue
            # Scatter within each cell in roof coordinates. Keep ground mats compressed.
            roof = abs(d.y) > 0.5
            spread = jitter if roof else jitter * 0.6
            c = o + a*t + d*(i / max(n_down-1, 1))
            c += a.normalized()*r.uniform(-spread,spread) + d.normalized()*r.uniform(-spread,spread)
            c += normal*(r.uniform(0.015,0.16) if roof else 0.025)
            makers.append(bough_clump(tuple(c), size*r.uniform(0.79,1.22), d, normal, r.uniform(-39,39)))
    def mk():
        bm = bmesh.new()
        for m in makers:
            b = m()
            me = bpy.data.meshes.new("tmp")
            b.to_mesh(me)
            b.free()
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        return bm
    return mk

def roof_slab(origin, along, down, thick=0.12, sag=0.0):
    """Solid thatch layer under the bough clumps: a parallelogram plate (closed, so it cuts cleanly and
    the section shows a continuous green roof line)."""
    def mk():
        o, a, d = Vector(origin), Vector(along), Vector(down)
        n = a.cross(d).normalized()
        if n.y < 0:
            n = -n
        bm = bmesh.new()
        steps = 6
        top, bot = [], []
        for i in range(steps + 1):
            t = i / steps
            for j in (0, 1):
                p = o + d * t + a * j - n * (sag * math.sin(t * math.pi))
                top.append(bm.verts.new(p))
                bot.append(bm.verts.new(p - n * thick))
        for i in range(steps):
            a0, a1, b0, b1 = i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 3
            bm.faces.new((top[a0], top[a1], top[b1], top[b0]))
            bm.faces.new((bot[a0], bot[b0], bot[b1], bot[a1]))
            bm.faces.new((top[a0], top[b0], bot[b0], bot[a0]))
            bm.faces.new((top[a1], bot[a1], bot[b1], top[b1]))
        bm.faces.new((top[0], bot[0], bot[1], top[1]))
        k = steps * 2
        bm.faces.new((top[k], top[k + 1], bot[k + 1], bot[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    return mk

def merge(*makers):
    def mk():
        bm = bmesh.new()
        for m in makers:
            b = m()
            me = bpy.data.meshes.new("tmp")
            b.to_mesh(me)
            b.free()
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        return bm
    return mk

def half_ell_cutter(c, r):
    """Ellipsoid with everything below y = 0 removed: a cavity with a flat floor."""
    def mk():
        o = to_obj("tmp_cav", bm_ell(c, r, 40, 20), "SnowIn")
        g = to_obj("tmp_ground", bm_box((0, -5.0, 0), (20, 10, 20)), "SnowIn")
        boolean(o, g)
        kill(g)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        kill(o)
        return bm
    return mk

# ---------------------------------------------------------------- presets
def cave(raised):
    """Snow cave dug into a deep drift. A higher vault follows the raised bench; tunnel to +Z."""
    cav_c, cav_r = (0, 0, -0.3), (1.66, 1.96 if raised else 1.52, 1.88 if raised else 1.68)
    # 拱形隧道：方盒 + 圆柱。尺寸故意错开（盒宽 0.80、圆柱半径 0.43、高度不同），重合的面会让精确布尔退化
    tunnel = [(lambda: bm_box((0, 0.303, 1.9), (0.80, 0.6, 2.6)), "SnowIn"),
              (lambda: bm_cyl((0, 0.553, 0.61), (0, 0.553, 3.21), 0.43, 0.43, 15), "SnowIn")]
    drift = lambda: lumpy(bm_ell((0, -0.35, -0.25), (2.38, 2.79 if raised else 2.40, 2.55 if raised else 2.40), 56, 28), 0.08, 1.1, 1)
    ground = (lambda: bm_box((0, -5.3, 0), (20, 10, 20)), "Snow")
    parts = [Part("mound", drift, "Snow", (1, 5), cutters=[ground, (half_ell_cutter(cav_c, cav_r), "SnowIn")] + tunnel
                  + ([(lambda: bm_cyl((0, 1.0, 0.1), (0, 3.1, 0.1), 0.07), "SnowIn")] if True else []))]
    # 入口前挖出的引道：两侧弃雪埂 + 弃雪堆（外观）
    for sx in (-1, 1):
        parts.append(Part(f"berm{sx}", lambda sx=sx: lumpy(bm_ell((sx * 0.95, -0.1, 3.0), (0.42, 0.45, 0.9), 16, 10), 0.06, 2.0, 2 + sx), "Snow", (1, 5), sec=False))
    for i, (px, pz, s0) in enumerate([(-1.9, 2.6, 1), (1.8, 2.9, 1), (-2.4, 1.6, 2), (2.3, 1.9, 2)]):
        parts.append(Part(f"spoil{i}", lambda px=px, pz=pz, i=i: lumpy(bm_ell((px, -0.05, pz), (0.55, 0.42, 0.5), 14, 8), 0.07, 2.5, 5 + i), "Snow", (s0, 5), sec=False))
    if raised:
        # 高床：后半个洞的雪台（顺着洞壁），前半低下去就是冷气坑
        plat = Part("platform", lambda: bm_box((0, 0.225, -0.77), (2.8, 0.45, 2.2)), "SnowIn", (3, 5),
                    cutters=[])
        plat_cav = half_ell_cutter(cav_c, cav_r)
        def plat_mk():
            o = to_obj("tmp_plat", bm_box((0, 0.225, -0.77), (2.8, 0.45, 2.2)), "SnowIn")
            c = to_obj("tmp_cav2", plat_cav(), "SnowIn")
            boolean(o, c, "INTERSECT")
            kill(c)
            bm = bmesh.new()
            bm.from_mesh(o.data)
            kill(o)
            return bm
        plat.make = plat_mk
        parts.append(plat)
        parts += bed_parts(-0.55, 0.45, -0.65, 0.36, 1.9)
        parts += candle_parts((-0.95, 0.45, -1.2))
        parts += gear_parts(-1.0, 0.75, 70.0)
    else:
        parts += bed_parts(-0.55, 0.0, -0.4, 0.36, 2.0)
        parts += candle_parts((-1.0, 0.0, -1.05))
        parts += gear_parts(-1.05, 0.65, 70.0)
        # 第 5 阶段：入口挡风的雪砖
        parts.append(Part("doorblock", lambda: lumpy(bm_box((0.32, 0.32, 2.75), (0.5, 0.64, 0.32), 0.05), 0.02, 4.0, 9), "Snow", (5, 5)))
    # 通风管（第 4 阶段）+ 醒目防雪帽 + 第二根（只在 vent_count >= 2 时显示，见 shelter_site.gd）
    parts.append(Part("vent", lambda: bm_cyl((0, 1.84 if raised else 1.39, 0.1), (0, 2.86 if raised else 2.34, 0.1), 0.048, 0.045, 10), "Metal", (4, 5)))
    if raised:
        # Sculpted overhanging snow brow arch cleanly framing the dark tunnel doorway (never plugging it!).
        parts.append(Part("brow", lambda: merge(
            lambda: lumpy(bm_ell((0.0, 1.24, 2.04), (0.86, 0.24, 0.38), 14, 8), 0.04, 2.8, 31),
            lambda: lumpy(bm_ell((-0.88, 0.54, 2.08), (0.28, 0.56, 0.42), 12, 8), 0.04, 2.8, 32),
            lambda: lumpy(bm_ell((0.88, 0.52, 2.06), (0.28, 0.54, 0.40), 12, 8), 0.04, 2.8, 33),
        )(), "Snow", (5, 5), sec=False, cut="none"))
        parts.append(Part("ventcap", lambda: bm_cyl((0, 2.82, 0.1), (0, 2.94, 0.1), 0.088, 0.068, 10), "Bag", (4, 5), sec=False, cut="none"))
    parts.append(Part("vent2", lambda: bm_cyl((-0.55, 0.9, -0.8), (-0.55, 2.62 if raised else 2.18, -0.8), 0.045, 0.045, 10), "Metal", (4, 5), sec=False,
                      cutters=[]))
    parts.append(Part("offcuts", merge(bough_clump((1.15, 0.08, 2.3), 0.9, (1, 0, 0.4)), bough_clump((1.3, 0.14, 2.0), 0.8, (0.6, 0, -1))), "Bough", (3, 5), sec=False, cut="none"))
    # 完工：洞口的烛光（外观；灯光由 shelter_site.gd 加）
    parts.append(Part("glow", lambda: bm_box((0, 0.35, 1.25), (0.7, 0.6, 0.04)), "Glow", (5, 5), sec=False, cut="none"))
    return parts

def quinzhee():
    cav_c, cav_r = (0, 0, 0), (1.68, 1.62, 1.82)
    def mound():
        bm = lumpy(bm_ell((0, -0.3, 0), (2.38, 2.42, 2.48), 48, 24), 0.09, 1.3, 11)
        for v in bm.verts:
            # A hand-piled heap spreads at its foot; its crown sits off-centre.
            h = max(0.0, (v.co.y + 0.3) / 2.42)
            v.co.x = v.co.x * (1.10 - 0.10 * h) - 0.18 * h
            v.co.z = v.co.z * (1.08 - 0.08 * h) - 0.15 * h
        return bm
    ground = (lambda: bm_box((0, -5.3, 0), (20, 10, 20)), "Snow")
    door = [(lambda: bm_box((0, 0.303, 1.9), (0.80, 0.6, 1.6)), "SnowIn"), (lambda: bm_cyl((0, 0.553, 1.01), (0, 0.553, 2.81), 0.43, 0.43, 15), "SnowIn")]
    vent = (lambda: bm_cyl((0.0, 0.9, -0.1), (0.0, 2.55, -0.1), 0.06), "SnowIn")
    parts = [Part("heap", mound, "Snow", (1, 2), sec=False, cutters=[ground]),
             Part("mound", mound, "Snow", (3, 5), cutters=[ground, (half_ell_cutter(cav_c, cav_r), "SnowIn")] + door + [vent])]
    # 厚度标尺：插进去的木棍（第 2 阶段露在外面，掏空后从里面看得到棍头）
    sticks = []
    for i in range(9):
        a = 2 * math.pi * i / 9 + 0.3
        e = math.radians(25 + 40 * ((i * 37) % 3) / 2)
        out = Vector((math.cos(a) * math.cos(e) * 2.38, -0.3 + math.sin(e) * 2.42, math.sin(a) * math.cos(e) * 2.38))
        inn = out + (Vector((0, 0.1, 0)) - out).normalized() * 0.42
        sticks.append((tuple(out + (out - Vector((0, -0.3, 0))).normalized() * 0.12), tuple(inn)))
    parts.append(Part("sticks", merge(*[lambda a=a, b=b: bm_cyl(a, b, 0.018, 0.018, 6) for a, b in sticks]), "Wood", (2, 5), cut="drop"))
    parts.append(Part("vent", lambda: bm_cyl((0.0, 1.49, -0.1), (0.0, 2.40, -0.1), 0.04, 0.04, 10), "Wood", (4, 5)))
    parts.append(Part("vent2", lambda: bm_cyl((-0.55, 0.9, -0.6), (-0.55, 2.28, -0.6), 0.04, 0.04, 10), "Wood", (4, 5), sec=False))
    parts += bed_parts(-0.6, 0.0, -0.3, 0.36, 2.0)
    parts.append(Part("floor", lambda: lumpy(bm_box((0.0, 0.025, -0.1), (2.2, 0.05, 2.2)), 0.012, 6.0, 12), "Bough", (5, 5), sec=False))
    parts += candle_parts((-1.05, 0.0, -0.6))
    parts += gear_parts(-1.0, 0.85, 75.0)
    parts.append(Part("doorblock", lambda: lumpy(transform(bm_box((0, 0, 0), (0.66, 0.52, 0.34), 0.08), Matrix.Translation((0.52, 0.24, 2.05)) @ rot_y(18)), 0.02, 4.0, 13), "Snow", (5, 5), sec=False))
    for i, (px, pz) in enumerate([(-1.7, 2.4), (1.6, 2.6)]):
        parts.append(Part(f"spoil{i}", lambda px=px, pz=pz, i=i: lumpy(bm_ell((px, -0.05, pz), (0.5, 0.38, 0.45), 14, 8), 0.06, 2.5, 14 + i), "Snow", (3, 5), sec=False))
    parts.append(Part("glow", lambda: bm_box((0, 0.3, 1.45), (0.7, 0.55, 0.04)), "Glow", (5, 5), sec=False, cut="none"))
    return parts

def trench():
    """Snow-block trench, body length along Z (closed end at -Z), open end at +Z."""
    parts = []
    z0, z1 = -2.0, 1.0
    parts.append(Part("floor_cut", lambda: bm_box((0, 0.015, (z0 + z1) / 2), (1.24, 0.03, z1 - z0)), "Dark", (1, 2), sec=False, cut="none"))
    # 弃雪：沟两侧挖出来的雪（第 1 阶段）
    for sx in (-1, 1):
        parts.append(Part(f"spoil{sx}", lambda sx=sx: lumpy(bm_ell((sx * 1.6, -0.15, -0.5), (0.6, 0.45, 1.9), 20, 10), 0.06, 1.8, 20 + sx), "Snow", (1, 1), sec=False))
    # 雪砖墙：每边三层，错缝（第 2 阶段起）
    blocks = []
    for sx in (-1, 1):
        for row in range(3):
            n = 6
            for k in range(n + (1 if row % 2 else 0)):
                step = (z1 - z0) / n
                raw_start = z0 + (k - (0.5 if row % 2 else 0.0)) * step
                left, right = max(z0, raw_start), min(z1, raw_start + step)
                c = (sx * 0.80, 0.16 + row * 0.315, (left + right) * 0.5)
                blocks.append(lambda c=c, length=right-left, s=(row * 7 + k + sx):
                              lumpy(bm_box(c, (0.36, 0.32, length - 0.01), 0.047), 0.024, 5.0, s))
    parts.append(Part("walls", merge(*blocks), "Snow", (2, 5), cut="drop"))
    bedding = thatch((-0.28, 0.05, z0 + 0.35), (0.58, 0, 0), (0, 0, 2.10),
                     3, 5, 0.85, jitter=0.06, seed=25)
    parts.append(Part("boughs", bedding, "Bough", (3, 5), cut="drop"))
    # 屋顶：横木 + 雪板（第 4 阶段）
    poles = [lambda zz=zz: bm_cyl((-1.05, 0.99, zz), (1.05, 0.99, zz), 0.06, 0.055, 8) for zz in [z0 + 0.25 + i * 0.45 for i in range(7)]]
    parts.append(Part("poles", merge(*poles), "Wood", (4, 5)))
    # Separate overlapping snow plates leave transverse seams and a stepped
    # eave above the poles. The front pole stays visible from the opening.
    plates = []
    for i, (width, tilt) in enumerate([(2.05, 1), (2.13, -2), (2.02, 2), (1.94, -1)]):
        centre = (0.035 * math.sin(i), 1.11 + 0.018 * math.cos(i), -1.73 + i * 0.70)
        plates.append(lambda c=centre, w=width, t=tilt: transform(
            bm_box((0, 0, 0), (w, 0.23, 0.74), 0.06), Matrix.Translation(c) @ rot_y(t) @ rot_z(t)))
    # Cut the overlapping plate solids individually for the section. They
    # stay batched into a single mesh in the ordinary world view.
    parts.append(Part("slabs", merge(*plates), "Snow", (4, 5), sec=False))
    for i, plate in enumerate(plates):
        parts.append(Part(f"slab{i}", plate, "Snow", None))
    # 封住上风那头（第 5 阶段）
    parts.append(Part("endwall", lambda: lumpy(bm_box((0, 0.57, z0 - 0.18), (2.0, 1.14, 0.36), 0.05), 0.02, 4.0, 27), "Snow", (5, 5)))
    parts += bed_parts(-0.3, 0.07, -0.6, 0.26, 1.9)
    parts += candle_parts((-0.5, 0.08, z0 + 0.25))
    parts.append(Part("glow", lambda: bm_box((0, 0.35, z1 - 0.05), (0.9, 0.55, 0.04)), "Glow", (5, 5), sec=False, cut="none"))
    return parts

def leanto():
    """Ridgepole on two forked posts at z = 1.0, roof thatch slopes back to the ground at z = -1.75;
    bed under the roof, fire at z = 2.0 (Campfire node from code), log reflector wall at z = 3.0."""
    parts = []
    ridge_y, ridge_z, back_z = 1.82, 1.0, -1.75
    posts = [lambda x=x: bm_cyl((x, 0.0, ridge_z), (x, ridge_y + 0.15, ridge_z), 0.06, 0.05, 8) for x in (-1.45, 1.45)]
    forks = [lambda x=x, s=s: bm_cyl((x, ridge_y - 0.05, ridge_z), (x + s * 0.12, ridge_y + 0.2, ridge_z), 0.03, 0.025, 6) for x in (-1.45, 1.45) for s in (-1, 1)]
    parts.append(Part("posts", merge(*posts, *forks), "Wood", (1, 5), cut="drop"))   # 不跨切面；叉枝和柱子相交，不能布尔
    parts.append(Part("ridge", lambda: bm_cyl((-1.75, ridge_y, ridge_z), (1.75, ridge_y, ridge_z), 0.07, 0.06, 10), "Wood", (1, 5)))
    rafters = [lambda x=x: bm_cyl((x, ridge_y + 0.05, ridge_z + 0.15), (x, -0.05, back_z - 0.1), 0.04, 0.035, 8) for x in (-1.3, -0.65, 0.0, 0.65, 1.3)]
    parts.append(Part("rafters", merge(*rafters), "Wood", (1, 5)))   # 不相交的圆柱：可以一起布尔切开
    # Distances follow the roof normal so the layers grow outward, never into the bed.
    fall = Vector((0, -ridge_y - 0.10, back_z - ridge_z - 0.28))
    normal = Vector((0, -fall.z, fall.y)).normalized()
    edge = Vector((-1.55, ridge_y + 0.05, ridge_z + 0.15))
    along = Vector((3.10, 0, 0))
    laths = []
    for i in range(12):
        start = edge + fall * (i / 11) + normal * 0.06
        laths.append(lambda a=start: bm_cyl(a, a + along, 0.032, 0.022, 7))
    parts.append(Part("laths", merge(*laths), "Wood", (2, 5)))
    parts.append(Part("roofmat", roof_slab(edge + normal * 0.37, along, fall, 0.28, 0.035), "Bough", (2, 5)))
    for i, offset in enumerate((0.29, 0.49)):
        parts.append(Part(f"thatch{i}", thatch(edge + normal * offset + fall * (0.05 + 0.04 * i),
                          along, fall * 0.92, 10, 7, 0.88, jitter=0.16, seed=31+i), "Bough", (2+i, 5)))
    # The final skirt hangs over the exposed end grain, with irregular tips.
    rng = random.Random(762)
    skirt = []
    for i in range(25):
        x = -1.55 + 3.10*i/24 + rng.uniform(-0.08,0.08)
        skirt.append(bough_clump((x, ridge_y+rng.uniform(0.20,0.46), rng.uniform(0.94,1.21)),
                     rng.uniform(0.58,0.99), (rng.uniform(-0.5,0.5),rng.uniform(-1.0,-0.4),1),
                     spin=rng.uniform(-40,40)))
    parts.append(Part("thatchEaves", merge(*skirt), "Bough", (5, 5)))
    # Woven triangular cheeks, always open toward the fire.
    for side in (-1, 1):
        x = side * 1.43
        rails, brush = [], []
        for row in range(6):
            y = 0.12 + row * 0.277
            rear = back_z + (ridge_z - back_z) * y / ridge_y
            rails.append(lambda y=y, rear=rear, x=x: bm_cyl((x,y,rear),(x,y,ridge_z),0.037,0.026,7))
            for k in range(max(1, math.ceil((ridge_z-rear)/0.31))):
                brush.append(bough_clump((x+side*rng.uniform(0.04,0.14), y+rng.uniform(0.02,0.13), ridge_z-rng.uniform(0.06,0.23)-k*0.31),
                             0.80+0.06*math.sin(row+k), (0,-1,-0.48), (side,0,0), rng.uniform(-34,34)))
        parts.append(Part(f"weave{side}", merge(*rails), "Wood", (3,5)))
        parts.append(Part(f"thatchSide{side}", merge(*brush), "Bough", (4,5)))
    # Lashings visibly wrap the post/ridge joints at the two ends of the eave.
    ties = []
    for x in (-1.45,1.45):
        for j in range(3):
            z = ridge_z + (j-1)*0.038
            corners = [(x-0.08,ridge_y-0.07,z-0.055),(x+0.08,ridge_y-0.06,z-0.045),
                       (x+0.08,ridge_y+0.08,z+0.055),(x-0.08,ridge_y+0.08,z+0.045)]
            for a,b in zip(corners,corners[1:]+corners[:1]):
                ties.append(lambda a=a,b=b: bm_cyl(a,b,0.014,0.014,5))
    parts.append(Part("lashings",merge(*ties),"Grass",(1,5),cut="none"))
    # The front section keeps both gables and removes the foreground reflector.
    for part in parts:
        part.cut = "none"
    for part in bed_parts(0, 0.02, 0, 0.43, 2.15):
        part.make = (lambda make=part.make: transform(make(), Matrix.Translation((0,0,0.20)) @ rot_y(90)))
        part.cut = "none"
        parts.append(part)
    parts.append(Part("grass", lambda: lumpy(bm_box((0, 0.05, 0.20), (2.22, 0.10, 0.94), 0.04), 0.02, 6.0, 33), "Grass", (3, 5), sec=False))
    stakes = [lambda x=x: bm_cyl((x, 0, 3.05), (x, 0.95, 3.05), 0.05, 0.045, 8) for x in (-1.3, 1.3)]
    logs = [lambda k=k: bm_cyl((-1.4, 0.13 + k * 0.23, 3.0 - (k % 2) * 0.02), (1.4, 0.13 + k * 0.23, 3.0 + (k % 2) * 0.02), 0.115, 0.11, 12) for k in range(4)]
    parts.append(Part("reflector", merge(*stakes, *logs), "Wood", (4, 5), sec=False))
    return parts

def treewell():
    """Pit scooped around the trunk (origin) inside a berm of snow, the spruce's lower boughs as roof.
    Outside, the real tree stands in the world; the section draws its own trunk and boughs."""
    parts = []
    pit = lambda: bm_cyl((0, -0.4, 0), (0, 1.3, 0), 1.75, 1.45, 32)
    def berm():
        bm = lumpy(bm_ell((0, -0.30, -0.10), (2.55, 1.25, 2.55), 42, 18), 0.11, 1.4, 41)
        for v in bm.verts:
            # Snow rests deeper against the back of the trunk and drops away
            # toward the approach; the rim isn't a level circular parapet.
            v.co.y -= 0.19 * v.co.z + 0.08 * v.co.x
        return bm
    ground = (lambda: bm_box((0, -5.3, 0), (20, 10, 20)), "Snow")
    door = (lambda: bm_box((0, 0.45, 2.2), (0.9, 0.9, 1.6)), "SnowIn")
    parts.append(Part("berm", berm, "Snow", (1, 5), cutters=[ground, (pit, "SnowIn"), door]))
    parts.append(Part("pitfloor", lambda: bm_cyl((0, 0.0, 0), (0, 0.02, 0), 1.7, 1.7, 32), "Dark", (1, 2), sec=False, cut="none"))
    parts.append(Part("trimmings", merge(bough_clump((2.4, 0.12, -1.6), 1.0, (0.5, 0, -1)), bough_clump((2.75, 0.18, -1.0), 0.9, (1, 0, -0.3))), "Bough", (2, 5), sec=False, cut="none"))
    # One body-length bed alongside the trunk. The remaining floor stays
    # open for entry; the bed and figure share an axis in the cutaway.
    bed = thatch((-1.12, 0.11, -1.06), (0.64, 0, 0.12), (0.09, 0, 1.76),
                 3, 5, 0.92, jitter=0.07, seed=42)
    parts.append(Part("floor", bed, "Bough", (3, 5), cut="drop"))
    # 补顶（第 4 阶段，外观）：围着树干一圈向外斜下的枝条，补在真树的低枝之间
    ring = []
    for tier, (y, rad, n) in enumerate([(1.45, 1.75, 12), (1.85, 1.4, 10)]):
        for k in range(n):
            a = 2 * math.pi * (k + 0.5 * tier) / n
            out = Vector((math.sin(a), 0, math.cos(a)))
            if out.z > 0.80:
                continue  # Keep the chosen entrance visible beneath the live spruce.
            c = out * rad * 0.66 + Vector((0, y + 0.14 * math.sin(a * 3), 0))
            ring.append(bough_clump(tuple(c), rad * 0.95, out + Vector((0, -0.45, 0)), (0, 1, 0)))
    parts.append(Part("roof", merge(*ring), "Bough", (4, 5), cut="drop"))
    # A wind screen of overlapping cut branches laid along one jamb.
    screen = thatch((0.50, 0.54, 1.55), (0.46, -0.09, -0.32), (0.15, -0.40, 0.36),
                    2, 2, 0.78, jitter=0.04, seed=43)
    parts.append(Part("door", screen, "Bough", (5, 5), sec=False))
    # 剖面专用：自己的树（外面是世界里那棵真树）——树干 + 一层层圆锥形的枝条层，切开后是绿色的截面。
    # 最低一层就是庇护所的屋顶（第 4 阶段补过的枝条），低到雪墙上。
    parts.append(Part("trunk", lambda: bm_cyl((-1.46, -0.1, 0), (-1.28, 4.2, 0), 0.2, 0.08, 12), "Wood", None))   # 在切面后面：看到的是圆树干
    # Live limbs radiate from the trunk. Drooping ends frame the darker bed pocket.
    for tier, (height, reach) in enumerate(((2.15,1.97),(2.86,1.62),(3.50,1.16),(4.0,0.78))):
        sprays, stems = [], []
        for k in range(9):
            a = math.tau*(k+0.36*tier)/9
            direction = Vector((math.sin(a),-0.27,math.cos(a))).normalized()
            root = Vector((-1.4,height,0))
            end = root + direction*reach
            stems.append(lambda a=root,b=end: bm_cyl(a,b,0.045,0.012,7))
            for fraction in (0.42,0.71,0.98):
                sprays.append(bough_clump(tuple(root.lerp(end,fraction)),reach*0.55,
                                          direction+Vector((0,-fraction*0.32,0))))
        parts.append(Part(f"limbs{tier}",merge(*stems),"Wood",None,cut="drop"))
        parts.append(Part(f"needles{tier}",merge(*sprays),"Bough",None,cut="drop"))
    parts += bed_parts(-0.85, 0.06, -0.3, 0.34, 1.8)
    parts += candle_parts((-0.35, 0.06, -1.15))
    parts.append(Part("glow", lambda: bm_box((0, 0.4, 1.55), (0.7, 0.6, 0.04)), "Glow", (5, 5), sec=False, cut="none"))
    return parts

def rock_overhang():
    """A rock wall along Z on the -X side, poles leaning from its top to the ground at +X, thatched;
    entrance at +Z, the far (-Z) end blocked with a log at stage 5."""
    parts = []
    def rock():
        # Broken bedding planes. Upper ledges project beyond the darker,
        # narrow base; broad facets remain legible behind the brush roof.
        strata = [((-1.80, 0.34, -0.25), (0.85, 0.62, 2.12)),
                  ((-1.96, 1.05, -0.36), (0.87, 0.46, 2.05)),
                  ((-1.55, 1.74, -0.45), (1.18, 0.32, 2.32))]
        bm = bmesh.new()
        outline = [(-0.93, -0.65), (-0.65, -1), (0.52, -1), (0.93, -0.75),
                   (0.99, 0.44), (0.48, 1), (-0.64, 0.92), (-1, 0.63)]
        for i, ((cx, cy, cz), (rx, ry, rz)) in enumerate(strata):
            rings = []
            for lift, width in [(-1.0, 0.78), (-0.53, 1.0), (0.76, 0.98), (1.0, 0.85)]:
                ring = []
                for j, (x, z) in enumerate(outline):
                    edge = 0.12 * math.sin(j * 2.3 + i)
                    # A fractured nose at the opening and changing bedding dip.
                    dip = z * (-0.22 + i * 0.17) + x * 0.11 * math.cos(i)
                    setback = 0.38 * math.sin(j * 1.7 + i * 2.0)
                    ring.append(bm.verts.new((cx + rx * (x + edge) * width,
                                              cy + ry * lift + dip + edge,
                                              cz + rz * z * width + setback)))
                rings.append(ring)
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
            for lower, upper in zip(rings, rings[1:]):
                for j in range(len(outline)):
                    k = (j + 1) % len(outline)
                    bm.faces.new((lower[j], lower[k], upper[k], upper[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    parts.append(Part("rock", rock, "Rock", (1, 5), cut="drop"))   # 石块彼此相交，不能布尔；整体在切面后面
    parts.append(Part("cleared", lambda: bm_box((0.0, 0.012, -0.3), (2.4, 0.024, 4.0)), "Dark", (1, 2), sec=False, cut="none"))
    poles = [lambda zz=zz: bm_cyl((-0.75, 1.95, zz), (1.45, -0.05, zz), 0.045, 0.04, 8) for zz in (-0.45, 0.15, 0.85, 1.5)]
    parts.append(Part("poles", merge(*poles), "Wood", (2, 5)))
    parts += bed_parts(-0.55, 0.0, -0.35, 0.4, 2.0)
    parts.append(Part("bedthick", lambda: lumpy(bm_box((-0.55, 0.03, -0.35), (0.95, 0.06, 2.1), 0.03), 0.015, 6.0, 52), "Bough", (3, 5)))
    parts.append(Part("roofmat", roof_slab((-0.75, 2.02, 1.75), (0, 0, -2.25), (2.25, -2.07, 0), 0.13), "Bough", (4, 5)))
    parts.append(Part("thatch", thatch((-0.7, 2.04, 1.7), (0, 0, -2.20), (2.2, -2.0, 0), 8, 5, 0.78, jitter=0.16, seed=53), "Bough", (4, 5), cut="drop"))
    parts.append(Part("thatchCap", thatch((-0.62,2.19,1.72), (0,0,-2.20), (2.2,-2.0,0),
                      8,5,1.06,jitter=0.20,seed=97), "Bough", (4,5), cut="drop"))
    parts.append(Part("endlog", lambda: bm_cyl((-1.1, 0.16, -2.35), (1.5, 0.16, -2.35), 0.16, 0.15, 12), "Wood", (5, 5)))
    parts.append(Part("endlog2", lambda: bm_cyl((-0.8, 0.46, -2.35), (1.0, 0.46, -2.35), 0.14, 0.13, 12), "Wood", (5, 5)))
    return parts

def fallen_log():
    """Fallen trunk as the ridge along Z (underside ~1.25 m), lying just behind the section cut so it shows
    as a round log; ribs lean on both sides, thatch, bed inside, snow banked on the windward (-X) side."""
    parts = []
    lx = -0.27
    # Multi-segment gnarled trunk with subtle natural bow & bark relief (keeps exact shelter clearance).
    def gnarled_log():
        segs = [
            ((lx - 0.02, 1.44, -2.35), (lx - 0.04, 1.47, -0.95), 0.26, 0.23),
            ((lx - 0.04, 1.47, -0.95), (lx - 0.01, 1.52, 0.65), 0.23, 0.205),
            ((lx - 0.01, 1.52, 0.65), (lx + 0.02, 1.54, 2.05), 0.205, 0.18),
            ((lx + 0.02, 1.54, 2.05), (lx + 0.06, 1.48, 2.82), 0.18, 0.12),
        ]
        bm = merge(*[lambda a=a, b=b, r1=r1, r2=r2: bm_cyl(a, b, r1, r2, 12) for a, b, r1, r2 in segs])()
        return lumpy(bm, 0.024, 3.2, 59)
    parts.append(Part("log", gnarled_log, "Wood", (1, 5)))
    # Multi-lobe irregular earthy rootball instead of a flat pancake disc.
    def rootball():
        return merge(
            lambda: lumpy(bm_ell((lx, 0.96, -2.52), (0.68, 0.86, 0.29), 12, 7), 0.12, 2.8, 61),
            lambda: lumpy(bm_ell((lx - 0.36, 0.64, -2.62), (0.46, 0.56, 0.26), 10, 6), 0.10, 3.1, 62),
            lambda: lumpy(bm_ell((lx + 0.34, 0.78, -2.58), (0.42, 0.52, 0.24), 10, 6), 0.09, 3.1, 63),
        )()
    parts.append(Part("rootplate", rootball, "Wood", (1, 5)))
    parts.append(Part("rootsnow", lambda: merge(
        lambda: lumpy(bm_ell((lx - 0.06, 1.46, -2.55), (0.58, 0.26, 0.28), 10, 6), 0.06, 3.2, 67),
        lambda: lumpy(bm_ell((lx - 0.02, 1.69, -1.25), (0.17, 0.09, 0.85), 10, 5), 0.025, 3.4, 68),
        lambda: lumpy(bm_ell((lx + 0.01, 1.72, 0.72), (0.15, 0.08, 0.92), 10, 5), 0.025, 3.4, 69),
    )(), "Snow", (1, 5), sec=False, cut="none"))
    # Tangled crooked roots fanning into the snow + supporting forked limb at the crown end.
    roots = []
    for i, (sx, sy, sz, jx, jy, jz, tx, ty, tz) in enumerate([
        (-0.26, 0.42, -2.54, -0.68, 0.16, -2.84, -1.04, -0.14, -3.02),
        (0.24, 0.56, -2.56, 0.66, 0.24, -2.82, 0.96, -0.10, -2.96),
        (-0.42, 1.12, -2.52, -0.88, 0.92, -2.82, -1.16, 0.42, -2.98),
        (0.32, 1.24, -2.54, 0.76, 1.14, -2.76, 1.02, 0.68, -2.92),
        (-0.08, 1.56, -2.56, -0.28, 1.84, -2.86, -0.44, 1.98, -3.05),
        (0.18, 0.26, -2.58, 0.48, -0.02, -2.86, 0.74, -0.18, -3.10),
    ]):
        a = (lx + sx, sy, sz)
        b = (lx + jx, jy, jz)
        c = (lx + tx, ty, tz)
        roots.extend([lambda a=a, b=b: bm_cyl(a, b, 0.11, 0.062, 6),
                      lambda a=b, b=c: bm_cyl(a, b, 0.062, 0.018, 5)])
    # Supporting forked prop limb & crown split at +Z
    roots.append(lambda: bm_cyl((lx + 0.02, 1.50, 1.72), (lx + 0.42, 0.72, 1.86), 0.125, 0.092, 7))
    roots.append(lambda: bm_cyl((lx + 0.42, 0.72, 1.86), (lx + 0.68, -0.12, 1.98), 0.092, 0.062, 6))
    roots.append(lambda: bm_cyl((lx + 0.04, 1.50, 2.25), (lx - 0.36, 1.78, 2.92), 0.085, 0.024, 6))
    parts.append(Part("groundroots", merge(*roots), "Wood", (1, 5), cut="drop"))
    parts.append(Part("stubs", merge(*[
        lambda z=z, s=s, dy=dy: bm_cyl((lx, 1.54, z), (lx + s * 0.46, 1.54 + dy, z + 0.24), 0.042, 0.016, 6)
        for z, s, dy in ((-1.35, -1, 0.34), (-0.35, 1, 0.26), (0.65, -1, 0.38), (1.55, -1, 0.28))
    ]), "Wood", (1, 5)))
    ribs = []
    for zz in [-1.9 + i * 0.4 for i in range(11)]:
        for sx in (-1, 1):
            ribs.append(lambda zz=zz, sx=sx: bm_cyl((lx + sx * 0.18, 1.63, zz), (lx + sx * 1.25, -0.05, zz), 0.035, 0.03, 6))
    parts.append(Part("ribs", merge(*ribs), "Wood", (2, 5)))
    for sx in (-1, 1):
        parts.append(Part(f"roofmat{sx}", roof_slab((lx + sx * 0.16, 1.73, 2.4), (0, 0, -4.6), (sx * 1.12, -1.75, 0), 0.12), "Bough", (3, 5)))
        parts.append(Part(f"thatch{sx}", thatch((lx + sx * 0.2, 1.75, 2.35), (0, 0, -4.5), (sx * 1.05, -1.63, 0), 8, 4, 0.87, jitter=0.14, seed=62 + sx), "Bough", (3, 5), cut="drop"))
        parts.append(Part(f"thatchCap{sx}", thatch((lx+sx*0.31,1.86,2.35), (0,0,-4.5),
                          (sx*1.05,-1.63,0),8,4,1.05,jitter=0.21,seed=91+sx), "Bough", (3,5), cut="drop"))
    parts += bed_parts(-0.4, 0.0, -0.3, 0.34, 1.9)
    # 上风侧堆雪（第 5 阶段）：贴在斜墙外面，只到半高
    parts.append(Part("snowbank", lambda: lumpy(bm_ell((lx - 1.55, -0.2, 0.15), (0.6, 0.85, 2.7), 28, 14), 0.08, 1.5, 64), "Snow", (5, 5)))
    return parts

PRESETS = {
    "RaisedCave": lambda: cave(True), "BasicCave": lambda: cave(False), "Quinzhee": quinzhee,
    "SnowTrench": trench, "LeanTo": leanto, "TreeWell": treewell, "RockOverhang": rock_overhang, "FallenLog": fallen_log,
}

# ---------------------------------------------------------------- section: cut + baked light
SUN = Vector((0.55, 1.0, 0.45)).normalized()      # from the camera's side (+X), above, a little toward the door

def section_objects(parts):
    objs = []
    for p in parts:
        if not p.sec:
            continue
        if p.stages is not None and p.stages[1] < 5:
            continue
        if p.label.startswith("snowload") and p.cut == "bool":
            o = _build_once(p, "sec_" + p.label, True, 0.0123)
        else:
            o = build_obj(p, "sec_" + p.label, half=(p.cut == "bool"))
        if p.cut == "drop":
            # 散件（枝条、木棍）：整件留下或整件去掉，不切
            bm = bmesh.new()
            bm.from_mesh(o.data)
            for isl in _islands(bm):
                if max(v.co.x for v in isl) > 0.15:
                    bmesh.ops.delete(bm, geom=list(isl), context="VERTS")
            bm.to_mesh(o.data)
            bm.free()
        if len(o.data.vertices) == 0:
            kill(o)
            continue
        objs.append(o)
    return objs

def _islands(bm):
    bm.verts.ensure_lookup_table()
    seen = set()
    out = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        isl = []
        seen.add(v.index)
        while stack:
            a = stack.pop()
            isl.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    stack.append(b)
        out.append(isl)
    return out

def full_occluder(parts):
    """The finished shelter uncut (both halves): light is baked as if the cave were closed, so the inside
    is dim and the candle carries it, the way it really is, even though we look in through the cut."""
    bm_all = bmesh.new()
    for p in parts:
        if p.label.startswith("snowload") or not p.sec or (p.stages is not None and p.stages[1] < 5):
            continue
        o = build_obj(p, "occ_" + p.label)
        bm_all.from_mesh(o.data)
        kill(o)
    return bm_all

def bake(objs, candle, occluder, open_front=False):
    """Per-corner colour = material colour x (sky AO + sun with shadow + candle). Godot draws it unshaded.
    Cut faces get a flat bright tone (a diagram's section fill) with a faint warm edge near the candle."""
    bm_all = occluder
    g = bmesh.ops.create_grid(bm_all, x_segments=1, y_segments=1, size=12.0)   # 地面（只挡光，不导出）
    for v in g["verts"]:
        v.co = Vector((v.co.x, -0.02, v.co.y))
    bvh = BVHTree.FromBMesh(bm_all)
    bm_all.free()
    dirs = []
    r = random.Random(3)
    while len(dirs) < 20:
        d = Vector((r.uniform(-1, 1), r.uniform(0, 1), r.uniform(-1, 1)))
        if 0.05 < d.length <= 1.0:
            dirs.append(d.normalized())
    for o in objs:
        me = o.data
        if hasattr(me, "calc_normals_split"):  # automatic since Blender 4.1
            me.calc_normals_split()
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        cache = {}
        mats = [m.name.split(".")[0] for m in me.materials]
        for poly in me.polygons:
            mname = mats[poly.material_index]
            base = Vector(COLORS[mname])
            glow = mname in ("Glow",)
            is_cut = mname.endswith("Cut") and poly.normal.x > 0.9
            for li in poly.loop_indices:
                loop = me.loops[li]
                p = me.vertices[loop.vertex_index].co
                n = Vector(loop.normal)
                key = (round(p.x, 3), round(p.y, 3), round(p.z, 3), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    cache[key] = _light(bvh, p + n * 0.012, n, dirs, candle)
                if glow:
                    c = Vector((1.0, 0.82, 0.52))
                elif is_cut:
                    k = 0.92 + 0.08 * min(max(p.y / 2.0, 0.0), 1.0)
                    c = base * k
                    if candle is not None:
                        d = (Vector(candle) - p).length
                        c += Vector((0.14, 0.06, -0.02)) * max(0.0, 1.0 - d / 2.4)
                else:
                    sky, warm = cache[key]
                    # 面向剖面相机（+X 偏上）的轮廓漫反射补光：让树枝、圆木、岩壁和床铺在剖面里层次分明，不会糊成纯黑
                    cam_fill = max(0.0, n.dot(Vector((0.80, 0.45, 0.38)).normalized())) * 0.36
                    eff_sky = sky + cam_fill
                    c = Vector((base.x * eff_sky, base.y * eff_sky, base.z * eff_sky)) + warm * (base + Vector((0.42, 0.31, 0.20))) * 0.55
                # Open-front view sees the dark underside against bright snow.
                # Lift shadow detail on wood and needles without tinting the sleeper.
                if open_front and mname in ("Bough", "BoughCut"):
                    luminance = c.dot(Vector((0.21,0.72,0.07)))
                    c = Vector((luminance*0.85, luminance, luminance*0.91)).lerp(c,0.23)
                    c = Vector(tuple(value ** 0.81 for value in c))
                if open_front and mname == "Wood":
                    c = Vector(tuple(value ** 0.59 for value in c))
                    if mname == "Wood":
                        c *= 1.15
                col.data[li].color = (min(c.x, 1.0), min(c.y, 1.0), min(c.z, 1.0), 1.0)
        me.color_attributes.active_color = col

def _light(bvh, p, n, dirs, candle):
    # 天光遮蔽：法线半球内的方向
    open_ = 0
    tot = 0
    for d in dirs:
        if d.dot(n) <= 0.05:
            d = -d if (-d).dot(n) > 0.05 else None
        if d is None:
            continue
        tot += 1
        if bvh.ray_cast(p, d, 1.6)[0] is None:
            open_ += 1
    ao = open_ / max(tot, 1)
    sun = max(0.0, n.dot(SUN))
    if sun > 0 and bvh.ray_cast(p, SUN, 8.0)[0] is not None:
        sun *= 0.25
    sky = 0.45 + 0.42 * ao + 0.3 * sun     # 洞里也有雪透进来的蓝光：底子不能太暗
    warm = Vector((0, 0, 0))
    if candle is not None:
        to = Vector(candle) - p
        dist = to.length
        if dist < 3.4 and n.dot(to) > 0:
            hit = bvh.ray_cast(p, to.normalized(), dist - 0.05)[0]
            if hit is None:
                k = (1.0 - dist / 3.4) ** 2 * (0.4 + 0.6 * n.dot(to.normalized()))
                warm = Vector((1.0, 0.55, 0.2)) * k * 1.55
    return sky, warm

# ---------------------------------------------------------------- export
def export(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.data.transform(TO_BLENDER)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    props = bpy.ops.export_scene.gltf.get_rna_type().properties
    colors = {"export_colors": True} if "export_colors" in props else {"export_vertex_color": "ACTIVE"}
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_normals=True, export_materials="EXPORT", **colors)

def stage_name(p):
    a, b = p.stages
    return f"s{a}_{b}__{p.label}"

def roof_snow(preset):
    # Geometry in shelter space. Each lobe follows its supporting roof plane.
    patches = []
    def patch(c, radii, pitch=0, roll=0):
        index = len(patches)
        matrix = Matrix.Translation(c) @ rot_x(pitch) @ rot_z(roll)
        def shape():
            return transform(lumpy(bm_ell((0,0,0), radii, 18, 10), 0.035, 2.1, 17+index), matrix)
        patches.append(Part(f"snowload{index}", shape, "Snow", (5,5),
                            cut="none" if preset == "LeanTo" else "bool"))
    if preset == "LeanTo":
        for x,z,w,l in [(-0.79,-0.33,0.98,1.58),(0.57,-0.23,1.16,1.66),
                        (-0.65,0.78,1.02,0.78),(0.68,0.71,0.95,0.86)]:
            patch((x,1.82+(z-1)*0.66+0.68,z),(w,0.28,l),-34)
    elif preset == "RockOverhang":
        patch((-1.52,2.14,-0.32),(1.16,0.25,2.15))
        for z in (0.58,):
            patch((0.54,1.35,z),(1.57,0.23,1.23),roll=-42)
    elif preset == "FallenLog":
        for side in (-1,1):
            for z in (-1.23,0.84):
                patch((-0.27+side*0.82,1.11,z),(1.12,0.22,1.37),roll=-side*55)
    elif preset == "TreeWell":
        for i in range(7):
            a = i*math.tau/7
            patch((1.34*math.sin(a),1.67,1.34*math.cos(a)),(0.59,0.21,0.69))
    elif preset == "SnowTrench":
        for x,z in [(-0.24,-1.45),(0.20,-0.55),(-0.13,0.32)]:
            patch((x,1.20,z),(0.95,0.16,0.84))
    return patches

def build(preset):
    os.makedirs(OUT_DIR, exist_ok=True)
    reset()
    parts = PRESETS[preset]() + roof_snow(preset)
    if preset in ("RaisedCave", "BasicCave", "Quinzhee"):
        # Low irregular spoil at both jambs, leaving the tunnel clear.
        rng = random.Random(87)
        for side in (-1, 1):
            chunks = []
            for i in range(7 if side == -1 else 2):
                center = (side*rng.uniform(0.75,1.44), 0.02, rng.uniform(2.0,2.86))
                radii = (rng.uniform(0.15,0.31), rng.uniform(0.10,0.25), rng.uniform(0.16,0.34))
                chunks.append(lambda c=center, r=radii, k=i: lumpy(bm_ell(c,r,9,5),0.035,4,k))
            parts.append(Part(f"jamb{side}", merge(*chunks), "Snow", (3,5), sec=False))
    # 外观
    ext = []
    for p in parts:
        if p.stages is None:
            continue
        o = build_obj(p, stage_name(p))
        for poly in o.data.polygons:
            poly.use_smooth = p.material in ("Snow", "SnowIn")
        ext.append(o)
    export(ext, f"{OUT_DIR}/{preset}.glb")
    tris_ext = sum(len(pp.vertices) - 2 for o in ext for pp in o.data.polygons)
    for o in ext:
        kill(o)
    # 剖面
    sec = section_objects(parts)
    candle = None
    for p in parts:
        if p.label == "flame":
            bm = p.make()
            candle = tuple(sum((v.co for v in bm.verts), Vector()) / len(bm.verts) + Vector((0.06, 0.08, 0.0)))
            bm.free()
    bake(sec, candle, full_occluder(parts), open_front=preset in ("LeanTo", "FallenLog", "TreeWell", "RockOverhang"))
    for o in sec:
        for poly in o.data.polygons:
            poly.use_smooth = True
    tris_sec = sum(len(pp.vertices) - 2 for o in sec for pp in o.data.polygons)
    if PREVIEW:
        _preview(sec, preset)
    export(sec, f"{OUT_DIR}/{preset}_section.glb")
    print("BUILT", preset, "exterior tris", tris_ext, "section tris", tris_sec)

def _preview(objs, preset):
    """Quick look at the baked section from the game's section camera direction (before export transform)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light = "FLAT"
    sh.color_type = "VERTEX"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("W")
    world.color = (0.18, 0.22, 0.30)
    scene.world = world
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(36)
    scene.collection.objects.link(cam)
    scene.camera = cam
    # Godot 相机：aim + (cos26*5.6, sin26*5.6, -0.9) → 转成 Blender 坐标
    aim = Vector((0, 0.75, 0.3))
    loc = aim + Vector((math.cos(math.radians(24)) * 6.4, math.sin(math.radians(24)) * 6.4, -0.9))
    tb = lambda v: Vector((v.x, -v.z, v.y))
    for o in objs:
        o.matrix_world = TO_BLENDER
    cam.location = tb(loc)
    cam.rotation_euler = (tb(aim) - tb(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = f"{PREVIEW}/{preset}_section.png"
    bpy.ops.render.render(write_still=True)
    for o in objs:
        o.matrix_world = Matrix.Identity(4)
    bpy.data.objects.remove(cam, do_unlink=True)

for name in PRESETS:
    if ONLY and name not in ONLY:
        continue
    build(name)
