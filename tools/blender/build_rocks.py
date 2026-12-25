"""Export the three snow-weathered, one-surface outcrops used by the game.

Run: blender --background --python tools/blender/build_rocks.py -- assets/models
Heights and footprints use the existing unit dimensions of the forest variants.
Blender Z is up. The game's material deposits snow from world-space normals, and
baked vertex colours add cold granite cleavage contrast and base grounding.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy

OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else Path.cwd()


def srgb_to_linear(c):
    # Blender bmesh loops.layers.color stores sRGB BYTE_COLOR and glTF exporter linearizes on export.
    return (max(0.0, min(1.0, c[0])), max(0.0, min(1.0, c[1])), max(0.0, min(1.0, c[2])))


def block(bm, col_layer, rng, centre, radius, crown, dip, angle):
    """A cracked joint nose and sloping shoulder joined below a broken crest."""
    cx, cy = centre
    rx, ry = radius
    outline = [(-0.93, -0.60), (-0.52, -1.00), (0.89, -0.70),
               (0.98, -0.05), (0.76, 0.72), (0.31, 1.00), (-0.63, 0.80),
               (-0.97, 0.27)]
    footprint = []
    for x, y in outline:
        x *= rx * rng.uniform(0.93, 1.06)
        y *= ry * rng.uniform(0.92, 1.08)
        footprint.append((x * math.cos(angle) - y * math.sin(angle),
                          x * math.sin(angle) + y * math.cos(angle)))
    rings = []
    # Flared skirt buried into the snow (-0.55..0) so sloped outcrops never float.
    for level, width in [(-1.0, 1.14), (0.12, 1.03), (0.64, 0.96), (0.88, 0.78)]:
        ring = []
        for j, (x, y) in enumerate(footprint):
            lift = -0.62 if level < 0 else crown * (level + 0.16 * x - 0.08 * y)
            if level > 0:
                lift += dip * y + 0.055 * math.sin(j * 1.7)
            overhang = 0.065 * level if level > 0 else 0.0
            ring.append(bm.verts.new((cx + x * width + overhang, cy + y * width, lift)))
        rings.append(ring)

    created = []
    for lower, upper in zip(rings, rings[1:]):
        for j in range(len(outline)):
            k = (j + 1) % len(outline)
            created.append(bm.faces.new((lower[j], lower[k], upper[k], upper[j])))
    created.append(bm.faces.new(list(reversed(rings[0]))))
    summit = bm.verts.new((cx - 0.20 * rx, cy + 0.14 * ry, crown * 1.09))
    for j, v in enumerate(rings[-1]):
        created.append(bm.faces.new((v, rings[-1][(j + 1) % len(rings[-1])], summit)))

    # Paint crisp geological facet variation (dark slate crevices -> weathered blue-grey planes)
    dark_slate = (0.21, 0.23, 0.29)
    mid_rock = (0.37, 0.38, 0.43)
    light_ridge = (0.54, 0.55, 0.59)
    for f in created:
        f.normal_update()
        # Blender Z is up here
        nz = f.normal.z
        avg_z = sum(v.co.z for v in f.verts) / len(f.verts)
        base_t = max(0.0, min(1.0, (avg_z + 0.25) / max(0.25, crown + 0.25)))
        facet_var = rng.uniform(-0.07, 0.07)
        if nz > 0.55:
            t = max(0.0, min(1.0, 0.55 + 0.45 * base_t + facet_var))
            c = tuple(mid_rock[i] + (light_ridge[i] - mid_rock[i]) * t for i in range(3))
        else:
            t = max(0.0, min(1.0, base_t * 0.85 + facet_var))
            c = tuple(dark_slate[i] + (mid_rock[i] - dark_slate[i]) * t for i in range(3))
        lin = srgb_to_linear(c)
        for loop in f.loops:
            loop[col_layer] = (lin[0], lin[1], lin[2], 1.0)


def build(name, seed, pieces):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    rng = random.Random(seed)
    for centre, radius, crown, dip, angle in pieces:
        block(bm, col_layer, rng, centre, radius, crown, dip, angle)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if mesh.color_attributes:
        mesh.color_attributes.active_color = mesh.color_attributes[0]
    for poly in mesh.polygons:
        poly.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    props = bpy.ops.export_scene.gltf.get_rna_type().properties
    colors = {"export_colors": True} if "export_colors" in props else {"export_vertex_color": "ACTIVE"}
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              use_selection=True, export_apply=True, export_normals=True,
                              export_materials="NONE", **colors)
    print("EXPORTED", name, "triangles", len(mesh.polygons))


# Stepped ledge, low splitting slab and upright fractured rib.
build("rock_outcrop_A", 11, [((-0.20, -0.10), (0.76, 0.90), 0.72, 0.11, -0.12),
                             ((0.46, 0.08), (0.44, 0.76), 0.44, 0.12, -0.29)])
build("rock_outcrop_B", 23, [((-0.23, 0.04), (0.64, 0.96), 0.56, -0.14, 0.21),
                             ((0.48, -0.10), (0.37, 0.75), 0.39, -0.12, 0.14)])
build("rock_outcrop_C", 37, [((-0.16, 0.08), (0.66, 0.78), 0.92, 0.12, -0.37),
                             ((0.43, -0.22), (0.41, 0.66), 0.52, 0.20, -0.20)])
