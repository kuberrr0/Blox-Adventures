"""Helpers for building Lanternfall's game meshes in Blender (run headless with the `bpy` module).

Conventions
- 1 Blender unit = 1 Roblox stud. Models face +Y in Blender, which becomes -Z (Roblox "forward") after
  glTF export and Roblox import.  Roblox coords = (x_b, z_b, -y_b).
- Every exported object is one MeshPart. Its name is `<Part>__<Material>__<RRGGBB>`: the loader in
  src/shared/Visuals.luau applies that Roblox material and colour (Roblox materials give realistic
  surface detail without uploading textures).
- Part names that start with a rig segment (e.g. `LegFL`, `Head`, `WingL`) move with that segment.
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix, noise

MAX_TRIS = 18000
_mats = {}


def reset():
    _mats.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hexcol(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def material(rbx_mat, hexc):
    key = (rbx_mat, hexc)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(f"{rbx_mat}_{hexc}")
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    r, g, b = hexcol(hexc)
    # preview colours in sRGB-ish space
    bsdf.inputs["Base Color"].default_value = (r ** 2.2, g ** 2.2, b ** 2.2, 1)
    rough = {"Metal": 0.35, "Glass": 0.05, "Neon": 0.3, "Ice": 0.1, "Glacier": 0.2}.get(rbx_mat, 0.8)
    bsdf.inputs["Roughness"].default_value = rough
    if rbx_mat in ("Metal", "DiamondPlate", "CorrodedMetal"):
        bsdf.inputs["Metallic"].default_value = 0.9
    if rbx_mat == "Neon":
        bsdf.inputs["Emission Color"].default_value = (r, g, b, 1)
        bsdf.inputs["Emission Strength"].default_value = 4
    _mats[key] = m
    return m


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def bake(ob):
    """Apply all modifiers (no operators needed)."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


def finish(ob, part, rbx_mat, hexc, smooth=True, decimate_to=None):
    """Name, colour, shade, triangle-cap an object."""
    bake(ob)
    ob.name = f"{part}__{rbx_mat}__{hexc.upper().lstrip('#')}"
    ob.data.name = ob.name
    ob.data.materials.clear()
    ob.data.materials.append(material(rbx_mat, hexc.upper().lstrip('#')))
    for p in ob.data.polygons:
        p.use_smooth = smooth
    cap = decimate_to or MAX_TRIS
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > cap:
        d = ob.modifiers.new("dec", "DECIMATE")
        d.ratio = cap / tris
        bake(ob)
    return ob


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def skin(name, pts, edges, radii, subdiv=2, root=0, smooth_skin=1):
    """Organic tube mesh from a vertex graph with per-vertex radii (Skin + Subdivision)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(p) for p in pts], edges, [])
    ob = link(bpy.data.objects.new(name, me))
    mod = ob.modifiers.new("skin", "SKIN")
    mod.branch_smoothing = 0.5
    mod.use_smooth_shade = True
    sv = me.skin_vertices[0].data
    for i, r in enumerate(radii):
        if isinstance(r, (int, float)):
            r = (r, r)
        sv[i].radius = r
    sv[root].use_root = True
    if subdiv:
        s = ob.modifiers.new("sub", "SUBSURF")
        s.levels = subdiv
        s.render_levels = subdiv
    return ob


def chain(name, pts, radii, subdiv=2):
    return skin(name, pts, [(i, i + 1) for i in range(len(pts) - 1)], radii, subdiv)


def displace(ob, strength=0.05, scale=1.0, seed=0, octaves=3):
    """Organic noise along normals (bake first)."""
    bake(ob)
    me = ob.data
    me.calc_loop_triangles()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in bm.verts:
        n = noise.fractal(v.co / scale + off, 0.5, 2.0, octaves)
        v.co += v.normal * n * strength
    bm.to_mesh(me)
    bm.free()
    return ob


def box(name, size, loc=(0, 0, 0), bevel=0.0, subdiv=0, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(bpy.data.objects.new(name, me))
    if bevel:
        b = ob.modifiers.new("bev", "BEVEL")
        b.width = bevel
        b.segments = 3
        b.limit_method = "NONE"
    if subdiv:
        s = ob.modifiers.new("sub", "SUBSURF")
        s.levels = subdiv
        s.render_levels = subdiv
    ob.rotation_euler = rot
    ob.location = loc
    bake(ob)
    apply_transform(ob)
    return ob


def cyl(name, r, depth, loc=(0, 0, 0), rot=(0, 0, 0), verts=24, r2=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(bpy.data.objects.new(name, me))
    if bevel:
        b = ob.modifiers.new("bev", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    ob.rotation_euler = rot
    ob.location = loc
    bake(ob)
    apply_transform(ob)
    return ob


def sphere(name, r, loc=(0, 0, 0), scale=(1, 1, 1), subdiv=3):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(bpy.data.objects.new(name, me))
    ob.scale = scale
    ob.location = loc
    apply_transform(ob)
    return ob


def apply_transform(ob):
    mw = Matrix.LocRotScale(ob.location, ob.rotation_euler, ob.scale)
    ob.data.transform(mw)
    ob.location = (0, 0, 0)
    ob.rotation_euler = (0, 0, 0)
    ob.scale = (1, 1, 1)
    return ob


def join(objs, name):
    """Merge meshes (same material) into one object."""
    objs = [o for o in objs if o]
    for o in objs:
        bake(o)
        apply_transform(o)
    bm = bmesh.new()
    for o in objs:
        bm.from_mesh(o.data)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)
    return link(bpy.data.objects.new(name, me))


def mirror_x(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    ret = bmesh.ops.duplicate(bm, geom=geom)
    verts = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]
    for v in verts:
        v.co.x = -v.co.x
    faces = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMFace)]
    bmesh.ops.reverse_faces(bm, faces=faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def bounds(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def to_rbx(v):
    """Blender vector -> Roblox (x, y, z) tuple."""
    return (round(v.x, 4), round(v.z, 4), round(-v.y, 4))


def size_rbx(v):
    return (round(abs(v.x), 4), round(abs(v.z), 4), round(abs(v.y), 4))


def export_glb(path, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB",
                              export_apply=True, export_yup=True, export_materials="EXPORT")


def render_preview(path, objs, angle=35, elev=18, res=420, samples=12):
    """Small Cycles render of the given objects (for checking shapes headless)."""
    import os
    lo, hi = bounds(objs)
    c = (lo + hi) / 2
    ext = (hi - lo).length
    scn = bpy.context.scene
    for o in list(scn.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o, do_unlink=True)
    for o in scn.objects:
        o.hide_render = o not in objs
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    link(cam)
    cam.data.lens = 50
    a, e = math.radians(angle), math.radians(elev)
    d = ext * 1.7
    cam.location = c + Vector((math.sin(a) * math.cos(e) * d, math.cos(a) * math.cos(e) * d, math.sin(e) * d))
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    scn.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(40), math.radians(10), math.radians(30))
    link(sun)
    if scn.world is None:
        scn.world = bpy.data.worlds.new("w")
    scn.world.use_nodes = True
    scn.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
    scn.world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    scn.render.engine = "CYCLES"
    scn.cycles.samples = samples
    scn.cycles.device = "CPU"
    scn.render.resolution_x = res
    scn.render.resolution_y = res
    scn.render.filepath = path
    scn.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)
    for o in scn.objects:
        o.hide_render = False
