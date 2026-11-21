"""Export the three snow-weathered, one-surface outcrops used by the game.

Run: blender --background --python tools/blender/build_rocks.py -- assets/models
Heights and footprints use the existing unit dimensions of the forest variants.
Blender Z is up. The game's material deposits snow from world-space normals.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy

OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else Path.cwd()


def block(bm, rng, centre, radius, crown, dip, angle):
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
    for level, width in [(-1.0, 0.92), (0.15, 1.0), (0.66, 0.97), (0.87, 0.80)]:
        ring = []
        for j, (x, y) in enumerate(footprint):
            # One low side and one projecting lip. Intermediate points break
            # the silhouette without the perfectly horizontal seams of a stack.
            lift = -0.95 if level < 0 else crown * (level + 0.16 * x - 0.08 * y)
            if level > 0:
                lift += dip * y + 0.045 * math.sin(j * 1.7)
            overhang = 0.06 * level if level > 0 else 0.0
            ring.append(bm.verts.new((cx + x * width + overhang, cy + y * width, lift)))
        rings.append(ring)
    for lower, upper in zip(rings, rings[1:]):
        for j in range(len(outline)):
            k = (j + 1) % len(outline)
            bm.faces.new((lower[j], lower[k], upper[k], upper[j]))
    bm.faces.new(rings[0])
    # A broken crest picks up several snow-lit planes. A single flat ngon
    # reads as a detached polygon of white when seen from the player's camera.
    summit = bm.verts.new((cx - 0.20 * rx, cy + 0.14 * ry, crown * 1.07))
    for j, v in enumerate(rings[-1]):
        bm.faces.new((v, rings[-1][(j + 1) % len(rings[-1])], summit))


def build(name, seed, pieces):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    rng = random.Random(seed)
    for centre, radius, crown, dip, angle in pieces:
        block(bm, rng, centre, radius, crown, dip, angle)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              use_selection=True, export_apply=True)
    print("EXPORTED", name, "triangles", len(mesh.polygons))


# Stepped ledge, low splitting slab and upright fractured rib.
build("rock_outcrop_A", 11, [((-0.20, -0.10), (0.73, 0.87), 0.68, 0.11, -0.12),
                             ((0.46, 0.08), (0.41, 0.73), 0.40, 0.12, -0.29)])
build("rock_outcrop_B", 23, [((-0.23, 0.04), (0.60, 0.94), 0.53, -0.14, 0.21),
                             ((0.48, -0.10), (0.34, 0.73), 0.36, -0.12, 0.14)])
build("rock_outcrop_C", 37, [((-0.16, 0.08), (0.63, 0.75), 0.88, 0.12, -0.37),
                             ((0.43, -0.22), (0.38, 0.64), 0.49, 0.20, -0.20)])
