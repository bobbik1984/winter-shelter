"""Build stylized low-poly winter forest hero props in Blender 4.x.

Run:
    blender --background --python tools/blender/build_forest_props.py -- assets/models

Outputs (Godot Y-up, origin on ground, linear vertex colours in "Col"):
  - fallen_log_A.glb, fallen_log_B.glb  (350-500 tris each)
  - spruce_near_A.glb, spruce_near_B.glb, spruce_near_C.glb  (450-620 tris each)
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = Path(ARGS[0]) if ARGS else Path("assets/models")

# Godot (x, y, z) -> Blender (x, -z, y)
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def srgb_to_linear(c):
    # Blender bmesh loops.layers.color stores sRGB BYTE_COLOR and glTF exporter linearizes on export.
    return (max(0.0, min(1.0, c[0])), max(0.0, min(1.0, c[1])), max(0.0, min(1.0, c[2])))


def lerp_col(a, b, t):
    t = max(0.0, min(1.0, t))
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_vcol_material():
    m = bpy.data.materials.new("VCol")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.94
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def orient_face(f, expected_out):
    f.normal_update()
    if f.normal.dot(expected_out) < 0.0:
        f.normal_flip()
        f.normal_update()


def add_tube(bm, col_layer, points, radii, sides, base_col, top_snow_col=None,
             snow_thresh=0.40, bark_jitter=0.0, seed=0.0, cap_start=True, cap_end=True,
             end_col=None):
    """Build a closed organic tube with guaranteed outward normals & per-face linear vertex colours."""
    rings = []
    centers = [Vector(p) for p in points]
    n_pts = len(centers)
    off = Vector((seed * 7.3, seed * 3.1, seed * 11.7))
    prev_side = None
    for idx, (p, rad) in enumerate(zip(centers, radii)):
        if idx == 0:
            tangent = (centers[1] - p).normalized()
        elif idx == n_pts - 1:
            tangent = (p - centers[idx - 1]).normalized()
        else:
            tangent = (centers[idx + 1] - centers[idx - 1]).normalized()
        if prev_side is None:
            ref = Vector((0, 1, 0)) if abs(tangent.y) < 0.85 else Vector((1, 0, 0))
            side = tangent.cross(ref).normalized()
        else:
            side = prev_side - tangent * prev_side.dot(tangent)
            side = side.normalized() if side.length > 1e-4 else tangent.cross(Vector((0, 0, 1))).normalized()
        prev_side = side
        up = side.cross(tangent).normalized()
        ring = []
        for s in range(sides):
            ang = math.tau * s / sides
            radial = side * math.cos(ang) + up * math.sin(ang)
            r = rad * (1.0 + bark_jitter * noise.noise(p * 1.9 + radial * 1.4 + off)) if bark_jitter > 0.0 else rad
            ring.append(bm.verts.new(p + radial * r))
        rings.append(ring)

    def paint_face(f, expected_out, col_override=None):
        orient_face(f, expected_out)
        c = col_override if col_override is not None else base_col
        if col_override is None and top_snow_col is not None and f.normal.y > snow_thresh:
            t = (f.normal.y - snow_thresh) / max(0.01, 1.0 - snow_thresh)
            c = lerp_col(base_col, top_snow_col, min(1.0, t * 1.25))
        elif col_override is None:
            shade = 0.78 + 0.22 * max(0.0, f.normal.y * 0.5 + 0.5)
            c = (c[0] * shade, c[1] * shade, c[2] * shade)
        lin = srgb_to_linear(c)
        for loop in f.loops:
            loop[col_layer] = (lin[0], lin[1], lin[2], 1.0)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        mid_c = (centers[i] + centers[i + 1]) * 0.5
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            fc = (r0[s].co + r0[sn].co + r1[sn].co + r1[s].co) * 0.25
            paint_face(f, fc - mid_c)
    if cap_start:
        f = bm.faces.new(list(reversed(rings[0])))
        paint_face(f, centers[0] - centers[1], end_col or base_col)
    if cap_end:
        f = bm.faces.new(rings[-1])
        paint_face(f, centers[-1] - centers[-2], end_col or base_col)


def add_lumpy_ellipsoid(bm, col_layer, center, radii, segs, rings, amp, scale, seed,
                        base_col, top_snow_col=None, snow_thresh=0.36):
    c_vec = Vector(center)
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(tmp, vec=Vector(radii), verts=tmp.verts)
    bmesh.ops.translate(tmp, vec=c_vec, verts=tmp.verts)
    tmp.normal_update()
    off = Vector((seed * 13.7, seed * 5.9, seed * 9.3))
    for v in tmp.verts:
        n = noise.noise(v.co * scale + off) + 0.4 * noise.noise(v.co * scale * 2.1 + off)
        v.co += v.normal * (amp * n)

    vert_map = {v.index: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vert_map[v.index] for v in f.verts])
        fc = sum((v.co for v in nf.verts), Vector()) / len(nf.verts)
        orient_face(nf, fc - c_vec)
        c = base_col
        if top_snow_col is not None and nf.normal.y > snow_thresh:
            t = (nf.normal.y - snow_thresh) / max(0.01, 1.0 - snow_thresh)
            c = lerp_col(base_col, top_snow_col, min(1.0, t * 1.3))
        else:
            shade = 0.72 + 0.28 * max(0.0, nf.normal.y * 0.5 + 0.5)
            c = (c[0] * shade, c[1] * shade, c[2] * shade)
        lin = srgb_to_linear(c)
        for loop in nf.loops:
            loop[col_layer] = (lin[0], lin[1], lin[2], 1.0)
    tmp.free()


def export_bm(bm, name):
    # Do NOT call recalc_face_normals here; every face has been explicitly oriented outward!
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(make_vcol_material())
    if me.color_attributes:
        me.color_attributes.active_color = me.color_attributes[0]
    for poly in me.polygons:
        poly.use_smooth = False
    me.transform(TO_BLENDER)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    props = bpy.ops.export_scene.gltf.get_rna_type().properties
    colors = {"export_colors": True} if "export_colors" in props else {"export_vertex_color": "ACTIVE"}
    out_path = OUT / f"{name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
        **colors,
    )
    print(f"EXPORTED {name}.glb triangles={len(me.polygons)}")


def build_fallen_log(name, seed, variant):
    """Gnarled fallen spruce trunk with irregular earthy-snowy rootball & broken limbs (350-480 tris)."""
    reset_scene()
    rng = random.Random(seed)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")

    bark = (0.43, 0.33, 0.27) if variant == 0 else (0.39, 0.31, 0.27)
    bark_dark = (0.28, 0.21, 0.17)
    heartwood = (0.72, 0.58, 0.41)
    earth = (0.24, 0.19, 0.16)
    snow = (0.91, 0.95, 0.99)

    bend = 0.15 if variant == 0 else -0.18
    pts = [
        (-1.32, 0.22, -0.04),
        (-0.68, 0.24, bend * 0.35),
        (0.05, 0.27, bend * 0.85),
        (0.84, 0.23, bend * 0.45),
        (1.58, 0.17, -bend * 0.25),
    ]
    rads = [0.24, 0.21, 0.175, 0.13, 0.072]
    add_tube(bm, col_layer, pts, rads, sides=7, base_col=bark, top_snow_col=snow,
             snow_thresh=0.42, bark_jitter=0.14, seed=seed, end_col=heartwood)

    fork_base = Vector(pts[3])
    fork_mid = fork_base + Vector((0.38, 0.15, 0.26 if variant == 0 else -0.28))
    fork_tip = fork_mid + Vector((0.36, 0.05, 0.22 if variant == 0 else -0.20))
    add_tube(bm, col_layer, [fork_base, fork_mid, fork_tip], [0.095, 0.055, 0.018],
             sides=5, base_col=bark, top_snow_col=snow, snow_thresh=0.46, bark_jitter=0.12,
             seed=seed + 2, end_col=heartwood)

    add_lumpy_ellipsoid(bm, col_layer, (-1.42, 0.26, 0.02), (0.30, 0.46, 0.50),
                        segs=7, rings=5, amp=0.10, scale=2.8, seed=seed + 5,
                        base_col=earth, top_snow_col=snow, snow_thresh=0.35)
    add_lumpy_ellipsoid(bm, col_layer, (-1.54, 0.15, -0.18 if variant == 0 else 0.16),
                        (0.24, 0.27, 0.32), segs=6, rings=4, amp=0.08, scale=3.1,
                        seed=seed + 9, base_col=bark_dark, top_snow_col=snow, snow_thresh=0.40)

    for k in range(5):
        ang = -1.25 + k * 0.62 + rng.uniform(-0.15, 0.15)
        r0 = Vector((-1.36, 0.24 + 0.16 * math.sin(k * 1.9), math.sin(ang) * 0.20))
        r1 = r0 + Vector((-0.26 - rng.uniform(0.05, 0.18), rng.uniform(-0.10, 0.20), math.sin(ang) * 0.34))
        r2 = r1 + Vector((-0.22, -0.24 if k % 2 == 0 else 0.08, math.sin(ang) * 0.22))
        add_tube(bm, col_layer, [r0, r1, r2], [0.072, 0.042, 0.014], sides=4,
                 base_col=bark_dark, top_snow_col=snow, snow_thresh=0.58, seed=seed + 20 + k)

    for j in range(4):
        t = 0.22 + j * 0.20
        idx = min(len(pts) - 2, int(t * (len(pts) - 1)))
        seg_t = t * (len(pts) - 1) - idx
        base = Vector(pts[idx]).lerp(Vector(pts[idx + 1]), seg_t)
        side_sign = 1.0 if (j + variant) % 2 == 0 else -1.0
        mid = base + Vector((rng.uniform(0.06, 0.20), rng.uniform(0.14, 0.32), side_sign * rng.uniform(0.18, 0.38)))
        tip = mid + Vector((rng.uniform(0.08, 0.18), rng.uniform(0.04, 0.18), side_sign * rng.uniform(0.12, 0.22)))
        add_tube(bm, col_layer, [base, mid, tip], [0.052, 0.028, 0.010], sides=4,
                 base_col=bark, top_snow_col=snow, snow_thresh=0.52, seed=seed + 40 + j,
                 end_col=heartwood)

    export_bm(bm, name)


def add_spruce_tier(bm, col_layer, y_top, y_bot, r_outer, r_inner, lobes, lean_x, lean_z,
                    wind_bias, seed, foliage_col, foliage_dark, snow_col):
    """Build one sculpted, outward-flaring drooping snow-laden spruce bough tier with deep bough valleys."""
    off = Vector((seed * 5.1, seed * 8.3, seed * 2.7))
    n = lobes
    top_ring = []
    mid_ring = []
    rim_ring = []
    under_ring = []
    for i in range(n):
        ang = math.tau * i / n + seed * 0.47
        ca, sa = math.cos(ang), math.sin(ang)
        wind_scale = 1.0 + wind_bias * ca
        # Pronounced primary boughs alternating with deeper indented valleys so the silhouette reads as distinct winter boughs.
        lobe_wave = 1.0 + (0.30 if i % 2 == 0 else -0.24) + 0.07 * noise.noise(Vector((ca * 2.1, y_top, sa * 2.1)) + off)
        r_here = r_outer * wind_scale * lobe_wave
        r_mid = r_inner + (r_here - r_inner) * 0.72
        droop = (0.20 if i % 2 == 0 else 0.02) * r_outer + 0.06 * max(0.0, ca)
        # Flatter upper snow pillow catching sunlight, then steeper drooping dark green needle skirt.
        y_mid = y_top - (y_top - y_bot) * 0.36 - droop * 0.25
        top_ring.append(bm.verts.new((lean_x + ca * r_inner, y_top, lean_z + sa * r_inner)))
        mid_ring.append(bm.verts.new((lean_x + ca * r_mid, y_mid, lean_z + sa * r_mid)))
        rim_ring.append(bm.verts.new((lean_x + ca * r_here, y_bot - droop, lean_z + sa * r_here)))
        under_ring.append(bm.verts.new((lean_x + ca * max(0.06, r_inner * 0.9), y_bot + 0.12 * (y_top - y_bot), lean_z + sa * max(0.06, r_inner * 0.9))))

    lin_snow = srgb_to_linear(snow_col)
    lin_frost = srgb_to_linear(lerp_col(foliage_col, snow_col, 0.76))
    lin_foliage = srgb_to_linear(foliage_col)
    lin_dark = srgb_to_linear(foliage_dark)

    for i in range(n):
        j = (i + 1) % n
        ang = math.tau * (i + 0.5) / n + seed * 0.47
        # Upper snow-blanket shelf (top_ring -> mid_ring): crisp white snow pillows resting on outer boughs
        f_snow = bm.faces.new((top_ring[i], top_ring[j], mid_ring[j], mid_ring[i]))
        fc = (top_ring[i].co + top_ring[j].co + mid_ring[j].co + mid_ring[i].co) * 0.25
        orient_face(f_snow, Vector((fc.x - lean_x, 1.35, fc.z - lean_z)))
        snow_t = 0.95 if math.cos(ang) > -0.35 else 0.78
        if i % 5 == 4:
            snow_t *= 0.65
        c_hi = srgb_to_linear(lerp_col(foliage_col, snow_col, snow_t))
        c_mid = srgb_to_linear(lerp_col(foliage_col, snow_col, max(0.50, snow_t - 0.12)))
        for loop in f_snow.loops:
            is_upper = loop.vert in (top_ring[i], top_ring[j])
            loop[col_layer] = (*(c_hi if is_upper else c_mid), 1.0)

        # Outer drooping evergreen bough apron (mid_ring -> rim_ring): rich pine green + frosted primary tips
        f_tip = bm.faces.new((mid_ring[i], mid_ring[j], rim_ring[j], rim_ring[i]))
        fc2 = (mid_ring[i].co + mid_ring[j].co + rim_ring[j].co + rim_ring[i].co) * 0.25
        orient_face(f_tip, Vector((fc2.x - lean_x, 0.45, fc2.z - lean_z)))
        tip_snow = (i % 2 == 0) and (math.cos(ang) > -0.25)
        for loop in f_tip.loops:
            is_mid = loop.vert in (mid_ring[i], mid_ring[j])
            if is_mid:
                loop[col_layer] = (*(lin_snow if tip_snow else lin_frost), 1.0)
            else:
                loop[col_layer] = (*(lin_foliage if tip_snow else lin_dark), 1.0)

        # Shaded evergreen underside (rim_ring -> under_ring)
        f_bot = bm.faces.new((rim_ring[i], rim_ring[j], under_ring[j], under_ring[i]))
        orient_face(f_bot, Vector((0.0, -1.0, 0.0)))
        for loop in f_bot.loops:
            loop[col_layer] = (*lin_dark, 1.0)


def build_near_spruce(name, seed, variant):
    """Full, continuous, wind-shaped snow-laden boreal spruce (~480-560 tris)."""
    reset_scene()
    rng = random.Random(seed)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")

    bark = (0.35, 0.26, 0.21)
    foliage = (0.12, 0.28, 0.26) if variant != 2 else (0.14, 0.30, 0.27)
    foliage_dark = (0.07, 0.16, 0.17)
    snow = (0.94, 0.97, 1.0)

    height = [5.85, 5.45, 6.15][variant]
    slender = [1.02, 0.88, 1.08][variant]
    lean_x = [0.14, 0.08, 0.18][variant]
    lean_z = [-0.06, 0.10, 0.04][variant]

    trunk_pts = [
        (0.0, -0.28, 0.0),
        (lean_x * 0.18, 0.95, lean_z * 0.18),
        (lean_x * 0.52, height * 0.48, lean_z * 0.52),
        (lean_x * 0.85, height * 0.82, lean_z * 0.85),
        (lean_x, height * 0.96, lean_z),
    ]
    trunk_rads = [0.22, 0.15, 0.11, 0.06, 0.02]
    add_tube(bm, col_layer, trunk_pts, trunk_rads, sides=6, base_col=bark,
             bark_jitter=0.08, seed=seed, cap_start=False, cap_end=True)

    # 7 overlapping conical drooping bough tiers (10 lobes -> ~478 tris total, tight inner collar so zero see-through gaps)
    n_tiers = 7
    lobes = 10
    for ti in range(n_tiers):
        frac = ti / float(n_tiers - 1)
        y_bot = 0.86 + frac * (height - 1.82)
        tier_h = (1.32 - 0.30 * frac) * (height / 5.8)
        y_top = y_bot + tier_h
        r_out = slender * (1.82 * (1.0 - 0.72 * frac) + 0.22) * rng.uniform(0.95, 1.06)
        r_in = max(0.04, r_out * 0.09)
        lx = lean_x * (y_bot / height)
        lz = lean_z * (y_bot / height)
        add_spruce_tier(
            bm, col_layer, y_top, y_bot, r_out, r_in, lobes, lx, lz,
            wind_bias=0.20, seed=seed + ti * 3.7,
            foliage_col=foliage, foliage_dark=foliage_dark, snow_col=snow
        )

    # Snow-capped apical spire
    spire_base_y = height - 0.95
    spire_ring = [bm.verts.new((lean_x + math.cos(math.tau * i / 6) * 0.30 * slender,
                                spire_base_y,
                                lean_z + math.sin(math.tau * i / 6) * 0.30 * slender)) for i in range(6)]
    tip_v = bm.verts.new((lean_x + 0.04, height + 0.14, lean_z))
    lin_s = srgb_to_linear(snow)
    lin_f = srgb_to_linear(foliage)
    for i in range(6):
        j = (i + 1) % 6
        f = bm.faces.new((spire_ring[i], spire_ring[j], tip_v))
        fc = (spire_ring[i].co + spire_ring[j].co + tip_v.co) / 3.0
        orient_face(f, Vector((fc.x - lean_x, 0.5, fc.z - lean_z)))
        for loop in f.loops:
            loop[col_layer] = (*(lin_s if loop.vert == tip_v else lin_f), 1.0)

    export_bm(bm, name)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    build_fallen_log("fallen_log_A", 101, 0)
    build_fallen_log("fallen_log_B", 209, 1)
    build_near_spruce("spruce_near_A", 311, 0)
    build_near_spruce("spruce_near_B", 419, 1)
    build_near_spruce("spruce_near_C", 523, 2)


if __name__ == "__main__":
    main()
