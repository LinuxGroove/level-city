"""What the Blender scripts share: loading a kit model, cutting a mesh into
pieces, and writing a GLB. Run them with the `bpy` wheel, no Blender needed."""
import os
import random

import bpy  # before bmesh, which comes with it
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def empty():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load(path, scale=1.0):
    """One mesh object holding the whole model, in metres."""
    if path.endswith(".obj"):
        bpy.ops.wm.obj_import(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.update()
    bm = bmesh.new()
    mats = []
    for o in list(bpy.data.objects):
        if o.type == "MESH" and not o.name.startswith("Icosphere") and "colonly" not in o.name:
            me = o.data
            index = []
            for m in me.materials:
                name = m.name.split(".")[0]
                if name not in mats:
                    mats.append(name)
                index.append(mats.index(name))
            part = bmesh.new()
            part.from_mesh(me)
            part.transform(Matrix.Scale(scale, 4) @ o.matrix_world)
            for f in part.faces:
                f.material_index = index[f.material_index] if index else 0
            tmp = bpy.data.meshes.new("tmp")
            part.to_mesh(tmp)
            part.free()
            bm.from_mesh(tmp)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    return bm, mats


def thinned(bm, share):
    """`bm` with about `share` of its faces, for models drawn finer than a street needs."""
    me = bpy.data.meshes.new("thin")
    bm.to_mesh(me)
    o = bpy.data.objects.new("thin", me)
    bpy.context.scene.collection.objects.link(o)
    o.modifiers.new("d", "DECIMATE").ratio = share
    out = bmesh.new()
    out.from_object(o, bpy.context.evaluated_depsgraph_get())
    bpy.data.objects.remove(o)
    return out


def box(lo, hi):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector([lo[i] + (v.co[i] + 0.5) * (hi[i] - lo[i]) for i in range(3)])
    return bm


def bounds(bm):
    c = [v.co for v in bm.verts]
    return Vector([min(p[i] for p in c) for i in range(3)]), Vector([max(p[i] for p in c) for i in range(3)])


def fracture(bm, count, seed, inside, stretch=(1, 1, 1)):
    """Voronoi pieces of `bm`, cut faces filled and given material `inside`.
    `stretch` above 1 makes pieces longer that way, as wood splits."""
    rnd = random.Random(seed)
    lo, hi = bounds(bm)
    seeds = [Vector([rnd.uniform(lo[i], hi[i]) for i in range(3)]) for _ in range(count)]
    k = Vector([1.0 / s for s in stretch])
    pieces = []
    for i, s in enumerate(seeds):
        b = bm.copy()
        for j, q in enumerate(seeds):
            if i == j or not b.verts:
                continue
            # Distances are measured in the squashed space.
            n = Vector([(q[a] - s[a]) * k[a] * k[a] for a in range(3)])
            r = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-5,
                                       plane_co=(s + q) / 2, plane_no=n, clear_outer=True)
            cut = [g for g in r["geom_cut"] if isinstance(g, bmesh.types.BMEdge) and g.is_valid and g.is_boundary]
            if len(cut) > 2:
                made = bmesh.ops.triangle_fill(b, edges=cut, use_beauty=True, use_dissolve=False)
                for f in made["geom"]:
                    if isinstance(f, bmesh.types.BMFace):
                        f.material_index = inside
        if len(b.faces) >= 4:
            pieces.append(b)
        else:
            b.free()
    return pieces


def add(bm, name, mats, centre=True):
    """An object from `bm`, its origin at its middle."""
    c = Vector()
    if centre:
        lo, hi = bounds(bm)
        c = (lo + hi) / 2
        for v in bm.verts:
            v.co -= c
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for m in mats:
        me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    o = bpy.data.objects.new(name, me)
    o.location = c
    bpy.context.scene.collection.objects.link(o)
    return o


def save(path):
    path = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_animations=False)
