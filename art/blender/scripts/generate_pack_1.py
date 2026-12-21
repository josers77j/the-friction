"""
Generador paramétrico del Pack 1 en arcilla (sin color) para Taller de Neumáticos.
Compatible con Blender 5.3.1 (sin APIs removidas como use_auto_smooth).

Ejecución:
  Blender --background --python art/blender/scripts/generate_pack_1.py

Convención de ejes (export_yup=True hacia Godot 4):
  Godot (x, y, z) = Blender (x, z, -y)
  - En Blender: -Y es el frente (+Z en Godot), +Z es arriba (+Y en Godot), -X es izquierda/conductor (-X en Godot).
"""

import json
import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BLEND_DIR = os.path.join(ROOT_DIR, "art", "blender", "blend")
MODELS_DIR = os.path.join(ROOT_DIR, "assets", "models")
METRICS_PATH = os.path.join(ROOT_DIR, "art", "blender", "metrics.json")

# ---------------------------------------------------------------------------
# Constantes compartidas (metros reales)
# ---------------------------------------------------------------------------
TIRE_OUTER_RADIUS = 0.330
TIRE_BEAD_RADIUS = 0.205
TIRE_WIDTH = 0.220
RIM_RADIUS = 0.208
RIM_WIDTH = 0.196

LUG_COUNT = 5
PCD = 0.1143
LUG_CIRCLE_RADIUS = PCD * 0.5  # 0.05715 m
LUG_SEAT_X = -0.082            # plano exterior de asiento en la cara -X del rin
LUG_AF = 0.024                 # 24 mm entre caras (estilizado táctil)
LUG_CIRCUM_RADIUS = LUG_AF / math.sqrt(3.0)  # ~0.01386 m
LUG_LENGTH = 0.034

WHEELBASE = 2.560              # z_godot = ±1.280 -> y_bl = ∓1.280
TRACK_HALF = 0.830             # x = ±0.830
AXLE_HEIGHT = 0.330            # y_godot = 0.330 -> z_bl = 0.330
WHEEL_ARCH_RADIUS = 0.385      # holgura 55 mm sobre el neumático
GROUND_CLEARANCE = 0.220
JACK_POINT_GODOT = (-0.820, 0.215, 0.720)


def bl_to_godot(v):
    """Convierte (x, y, z) de Blender a (x, y, z) de Godot con export_yup=True."""
    return [round(float(v[0]), 5), round(float(v[2]), 5), round(float(-v[1]), 5)]


def godot_to_bl(v):
    """Convierte (x, y, z) de Godot a (x, y, z) de Blender."""
    return Vector((float(v[0]), float(-v[2]), float(v[1])))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_clay_materials():
    specs = {
        "clay_body": ((0.62, 0.62, 0.62, 1.0), 0.0, 0.68),
        "clay_glass": ((0.22, 0.22, 0.22, 1.0), 0.05, 0.24),
        "clay_trim": ((0.36, 0.36, 0.36, 1.0), 0.0, 0.78),
        "clay_dark": ((0.16, 0.16, 0.16, 1.0), 0.0, 0.86),
        "clay_metal": ((0.52, 0.52, 0.52, 1.0), 0.35, 0.42),
    }
    mats = {}
    for name, (rgba, metallic, roughness) in specs.items():
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = rgba
            bsdf.inputs["Metallic"].default_value = metallic
            bsdf.inputs["Roughness"].default_value = roughness
        mats[name] = mat
    return mats


def create_obj_from_bmesh(name, bm, mat, smooth=True, split_angle_deg=38.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)

    if smooth and split_angle_deg > 0.0:
        mod = obj.modifiers.new(name="EdgeSplit", type="EDGE_SPLIT")
        mod.use_edge_angle = True
        mod.split_angle = math.radians(split_angle_deg)

    return obj


def add_socket(name, bl_pos):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "PLAIN_AXES"
    empty.empty_display_size = 0.05
    empty.location = Vector(bl_pos)
    bpy.context.collection.objects.link(empty)
    return empty


def spin_profile_around_x(profile_xr, steps=36):
    """
    Revoluciona un perfil 2D cerrado [(x, r), ...] alrededor del eje X.
    En Blender, r se coloca en +Z y se gira alrededor de X.
    """
    bm = bmesh.new()
    verts = [bm.verts.new((x, 0.0, r)) for (x, r) in profile_xr]
    edges = []
    n = len(verts)
    for i in range(n):
        edges.append(bm.edges.new((verts[i], verts[(i + 1) % n])))

    geom = list(verts) + edges
    bmesh.ops.spin(
        bm,
        geom=geom,
        cent=(0.0, 0.0, 0.0),
        axis=(1.0, 0.0, 0.0),
        angle=2.0 * math.pi,
        steps=steps,
        use_merge=True,
    )
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def measure_scene_godot_bbox():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_g = [1e9, 1e9, 1e9]
    max_g = [-1e9, -1e9, -1e9]
    mesh_count = 0
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        mesh_count += 1
        eval_obj = obj.evaluated_get(depsgraph)
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            g = bl_to_godot(w)
            for i in range(3):
                min_g[i] = min(min_g[i], g[i])
                max_g[i] = max(max_g[i], g[i])
    if mesh_count == 0:
        return {"min": [0, 0, 0], "max": [0, 0, 0], "size": [0, 0, 0]}
    size = [round(max_g[i] - min_g[i], 5) for i in range(3)]
    return {
        "min": [round(v, 5) for v in min_g],
        "max": [round(v, 5) for v in max_g],
        "size": size,
    }


def save_and_export(blend_rel, glb_rel):
    blend_path = os.path.join(BLEND_DIR, blend_rel)
    glb_path = os.path.join(MODELS_DIR, glb_rel)
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    return measure_scene_godot_bbox()


# ---------------------------------------------------------------------------
# 1. Neumático urbano (205/60 R16 -> R=0.330, W=0.220)
# ---------------------------------------------------------------------------
def build_tire_urban():
    reset_scene()
    mats = make_clay_materials()

    # Perfil cerrado (x, r) con flancos bombeados, hombros biselados y 3 canales de rodadura
    profile = [
        (-0.098, TIRE_BEAD_RADIUS),
        (-0.106, 0.225),
        (-0.112, 0.268),
        (-0.108, 0.308),
        (-0.092, 0.326),
        (-0.072, TIRE_OUTER_RADIUS),
        # Canal 1
        (-0.048, TIRE_OUTER_RADIUS),
        (-0.045, 0.320),
        (-0.035, 0.320),
        (-0.032, TIRE_OUTER_RADIUS),
        # Canal central
        (-0.007, TIRE_OUTER_RADIUS),
        (-0.005, 0.319),
        (0.005, 0.319),
        (0.007, TIRE_OUTER_RADIUS),
        # Canal 3
        (0.032, TIRE_OUTER_RADIUS),
        (0.035, 0.320),
        (0.045, 0.320),
        (0.048, TIRE_OUTER_RADIUS),
        # Hombro y flanco derecho
        (0.072, TIRE_OUTER_RADIUS),
        (0.092, 0.326),
        (0.108, 0.308),
        (0.112, 0.268),
        (0.106, 0.225),
        (0.098, TIRE_BEAD_RADIUS),
        # Cavidad interior hueca
        (0.088, 0.214),
        (0.094, 0.268),
        (0.082, 0.308),
        (0.000, 0.312),
        (-0.082, 0.308),
        (-0.094, 0.268),
        (-0.088, 0.214),
    ]
    bm = spin_profile_around_x(profile, steps=36)
    create_obj_from_bmesh("TireUrban", bm, mats["clay_dark"], smooth=True, split_angle_deg=42.0)

    valve_bl = (-0.095, 0.0, 0.190)
    add_socket("Socket_Valve", valve_bl)

    bbox = save_and_export("tire_urban.blend", os.path.join("tires", "tire_urban.glb"))
    return {
        "glb": "assets/models/tires/tire_urban.glb",
        "blend": "art/blender/blend/tire_urban.blend",
        "outer_radius_m": TIRE_OUTER_RADIUS,
        "bead_radius_m": TIRE_BEAD_RADIUS,
        "width_m": TIRE_WIDTH,
        "bbox_godot": bbox,
        "sockets_godot": {
            "Socket_Valve": bl_to_godot(valve_bl),
        },
    }


# ---------------------------------------------------------------------------
# Helper: Barril de rin + sockets compartidos (5x114.3 mm)
# ---------------------------------------------------------------------------
def build_rim_barrel(mats):
    barrel_profile = [
        (-0.098, RIM_RADIUS),
        (-0.092, RIM_RADIUS),
        (-0.086, 0.196),
        (-0.055, 0.194),
        (-0.035, 0.175),
        (0.035, 0.175),
        (0.055, 0.194),
        (0.086, 0.196),
        (0.092, RIM_RADIUS),
        (0.098, RIM_RADIUS),
        (0.098, 0.190),
        (0.060, 0.184),
        (0.035, 0.166),
        (-0.035, 0.166),
        (-0.060, 0.184),
        (-0.098, 0.190),
    ]
    bm = spin_profile_around_x(barrel_profile, steps=32)
    return create_obj_from_bmesh("RimBarrel", bm, mats["clay_metal"], smooth=True, split_angle_deg=36.0)


def add_rim_sockets():
    sockets_g = {}
    for i in range(LUG_COUNT):
        ang = math.radians(i * (360.0 / LUG_COUNT))
        # En Blender: eje X es el eje de la rueda, (y, z) es el plano de la rueda.
        # En Godot: y_g = z_bl, z_g = -y_bl. Colocamos ángulo 0 en +Y_godot (+Z_bl).
        y_bl = -math.sin(ang) * LUG_CIRCLE_RADIUS
        z_bl = math.cos(ang) * LUG_CIRCLE_RADIUS
        pos_bl = (LUG_SEAT_X, y_bl, z_bl)
        add_socket(f"Socket_Lug_{i}", pos_bl)
        sockets_g[f"Socket_Lug_{i}"] = bl_to_godot(pos_bl)

    tpms_bl = (-0.025, 0.0, 0.175)
    add_socket("Socket_TPMS", tpms_bl)
    sockets_g["Socket_TPMS"] = bl_to_godot(tpms_bl)
    return sockets_g


# ---------------------------------------------------------------------------
# 2. Rin aleación 5 radios
# ---------------------------------------------------------------------------
def build_rim_5spoke():
    reset_scene()
    mats = make_clay_materials()
    build_rim_barrel(mats)

    # Maza central
    hub_profile = [
        (-0.082, 0.030),
        (-0.082, 0.074),
        (-0.056, 0.078),
        (-0.050, 0.070),
        (-0.050, 0.030),
    ]
    bm_hub = spin_profile_around_x(hub_profile, steps=24)
    create_obj_from_bmesh("RimHub", bm_hub, mats["clay_metal"], smooth=True, split_angle_deg=35.0)

    # Tapa central
    bm_cap = bmesh.new()
    bmesh.ops.create_cone(
        bm_cap,
        cap_ends=True,
        cap_tris=False,
        segments=20,
        radius1=0.031,
        radius2=0.029,
        depth=0.014,
        matrix=Matrix.Translation((-0.084, 0.0, 0.0)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
    )
    create_obj_from_bmesh("CenterCap", bm_cap, mats["clay_trim"], smooth=True, split_angle_deg=35.0)

    # 5 radios esculpidos con ligero ángulo hacia afuera (-X)
    for i in range(LUG_COUNT):
        ang = math.radians(i * (360.0 / LUG_COUNT) + 36.0)
        bm_s = bmesh.new()
        bmesh.ops.create_cube(bm_s, size=1.0)
        # Escala del radio: grosor en X (0.022), ancho en Y (0.042), largo radial en Z (0.128)
        for v in bm_s.verts:
            # Estrechar ligeramente hacia afuera
            t = v.co.z + 0.5  # 0 interior, 1 exterior
            v.co.x = v.co.x * 0.022 - 0.074 - t * 0.012
            v.co.y = v.co.y * (0.044 - t * 0.010)
            v.co.z = 0.068 + t * 0.126
        rot = Matrix.Rotation(ang, 4, "X")
        bmesh.ops.transform(bm_s, matrix=rot, verts=bm_s.verts)
        obj_s = create_obj_from_bmesh(f"Spoke_{i}", bm_s, mats["clay_metal"], smooth=False, split_angle_deg=0.0)
        bev = obj_s.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = 0.004
        bev.segments = 2

    sockets_g = add_rim_sockets()
    bbox = save_and_export("rim_5spoke.blend", os.path.join("rims", "rim_5spoke.glb"))
    return {
        "glb": "assets/models/rims/rim_5spoke.glb",
        "blend": "art/blender/blend/rim_5spoke.blend",
        "radius_m": RIM_RADIUS,
        "width_m": RIM_WIDTH,
        "pcd_m": PCD,
        "lug_count": LUG_COUNT,
        "lug_seat_x_m": LUG_SEAT_X,
        "bbox_godot": bbox,
        "sockets_godot": sockets_g,
    }


# ---------------------------------------------------------------------------
# 3. Rin acero estampado (intercambiable, mismas medidas de encaje y PCD)
# ---------------------------------------------------------------------------
def build_rim_steel():
    reset_scene()
    mats = make_clay_materials()
    build_rim_barrel(mats)

    # Plato estampado cóncavo
    disc_profile = [
        (-0.082, 0.032),
        (-0.082, 0.076),
        (-0.070, 0.095),
        (-0.068, 0.155),
        (-0.082, 0.172),
        (-0.082, 0.192),
        (-0.070, 0.192),
        (-0.060, 0.165),
        (-0.056, 0.095),
        (-0.068, 0.072),
        (-0.068, 0.032),
    ]
    bm_disc = spin_profile_around_x(disc_profile, steps=32)
    disc_obj = create_obj_from_bmesh("SteelDisc", bm_disc, mats["clay_trim"], smooth=True, split_angle_deg=35.0)

    # 12 orificios de ventilación reales con Boolean
    cutters = []
    for i in range(12):
        ang = math.radians(i * 30.0)
        bm_c = bmesh.new()
        bmesh.ops.create_cone(
            bm_c,
            cap_ends=True,
            cap_tris=False,
            segments=12,
            radius1=0.017,
            radius2=0.017,
            depth=0.08,
            matrix=Matrix.Translation((-0.070, -math.sin(ang) * 0.132, math.cos(ang) * 0.132))
            @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
        )
        c_obj = create_obj_from_bmesh(f"HoleCutter_{i}", bm_c, None, smooth=False, split_angle_deg=0.0)
        cutters.append(c_obj)

    bpy.context.view_layer.objects.active = disc_obj
    for c_obj in cutters:
        mod = disc_obj.modifiers.new(name=f"Cut_{c_obj.name}", type="BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = c_obj
        mod.solver = "EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(c_obj, do_unlink=True)

    sockets_g = add_rim_sockets()
    bbox = save_and_export("rim_steel.blend", os.path.join("rims", "rim_steel.glb"))
    return {
        "glb": "assets/models/rims/rim_steel.glb",
        "blend": "art/blender/blend/rim_steel.blend",
        "radius_m": RIM_RADIUS,
        "width_m": RIM_WIDTH,
        "pcd_m": PCD,
        "lug_count": LUG_COUNT,
        "lug_seat_x_m": LUG_SEAT_X,
        "bbox_godot": bbox,
        "sockets_godot": sockets_g,
    }


# ---------------------------------------------------------------------------
# 4. Birlo hexagonal estándar (pivote en base x=0, apunta hacia -X)
# ---------------------------------------------------------------------------
def build_lug_hex():
    reset_scene()
    mats = make_clay_materials()

    bm = bmesh.new()
    # Asiento cónico x: 0.0 -> -0.010
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=12,
        radius1=0.0095,
        radius2=0.0132,
        depth=0.010,
        matrix=Matrix.Translation((-0.005, 0.0, 0.0)) @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
    )
    # Cuerpo hexagonal 6 caras x: -0.010 -> -0.032
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=6,
        radius1=LUG_CIRCUM_RADIUS,
        radius2=LUG_CIRCUM_RADIUS,
        depth=0.022,
        matrix=Matrix.Translation((-0.021, 0.0, 0.0)) @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
    )
    # Corona biselada x: -0.032 -> -0.034
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=6,
        radius1=LUG_CIRCUM_RADIUS,
        radius2=LUG_CIRCUM_RADIUS * 0.80,
        depth=0.002,
        matrix=Matrix.Translation((-0.033, 0.0, 0.0)) @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
    )
    create_obj_from_bmesh("LugHex", bm, mats["clay_metal"], smooth=False, split_angle_deg=0.0)

    bbox = save_and_export("lug_hex.blend", os.path.join("hardware", "lug_hex.glb"))
    return {
        "glb": "assets/models/hardware/lug_hex.glb",
        "blend": "art/blender/blend/lug_hex.blend",
        "across_flats_m": LUG_AF,
        "length_m": LUG_LENGTH,
        "bbox_godot": bbox,
    }


# ---------------------------------------------------------------------------
# 5. Birlo de seguridad (cuerpo cilíndrico liso con patrón frontal)
# ---------------------------------------------------------------------------
def build_lug_lock():
    reset_scene()
    mats = make_clay_materials()

    bm = bmesh.new()
    # Asiento cónico
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=16,
        radius1=0.0095,
        radius2=0.0135,
        depth=0.010,
        matrix=Matrix.Translation((-0.005, 0.0, 0.0)) @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
    )
    # Cuerpo cilíndrico liso (no acepta llave hexagonal)
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=20,
        radius1=0.0135,
        radius2=0.0135,
        depth=0.024,
        matrix=Matrix.Translation((-0.022, 0.0, 0.0)) @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
    )
    lock_obj = create_obj_from_bmesh("LugLock", bm, mats["clay_metal"], smooth=True, split_angle_deg=35.0)

    # Patrón frontal tipo trébol (3 lóbulos hundidos en cara -X)
    cutters = []
    for i in range(3):
        ang = math.radians(i * 120.0)
        bm_c = bmesh.new()
        bmesh.ops.create_cone(
            bm_c,
            cap_ends=True,
            cap_tris=False,
            segments=12,
            radius1=0.0048,
            radius2=0.0048,
            depth=0.010,
            matrix=Matrix.Translation((-0.032, math.sin(ang) * 0.0055, math.cos(ang) * 0.0055))
            @ Matrix.Rotation(-math.pi * 0.5, 4, "Y"),
        )
        cutters.append(create_obj_from_bmesh(f"KeyLobe_{i}", bm_c, None, smooth=False, split_angle_deg=0.0))

    bpy.context.view_layer.objects.active = lock_obj
    for c_obj in cutters:
        mod = lock_obj.modifiers.new(name=f"Cut_{c_obj.name}", type="BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = c_obj
        mod.solver = "EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(c_obj, do_unlink=True)

    bbox = save_and_export("lug_lock.blend", os.path.join("hardware", "lug_lock.glb"))
    return {
        "glb": "assets/models/hardware/lug_lock.glb",
        "blend": "art/blender/blend/lug_lock.blend",
        "outer_diameter_m": 0.027,
        "length_m": LUG_LENGTH,
        "bbox_godot": bbox,
    }


# ---------------------------------------------------------------------------
# 6. Sedán estilizado con pasos de rueda huecos + frenos y bujes visibles
# ---------------------------------------------------------------------------
def _make_box(name, size, center_bl, mat, bevel_width=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x = v.co.x * size[0] + center_bl[0]
        v.co.y = v.co.y * size[1] + center_bl[1]
        v.co.z = v.co.z * size[2] + center_bl[2]
    obj = create_obj_from_bmesh(name, bm, mat, smooth=False, split_angle_deg=0.0)
    if bevel_width > 0.0:
        bev = obj.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = bevel_width
        bev.segments = 2
        bev.limit_method = "ANGLE"
    return obj


def build_sedan_body():
    reset_scene()
    mats = make_clay_materials()

    # 1) Carrocería inferior esculpida por perfil longitudinal (en Blender: -Y frente, +Y atrás, +Z arriba)
    lower_profile_yz = [
        (-2.13, 0.25),  # labio frontal inferior
        (-2.13, 0.64),  # frente parrilla
        (-2.00, 0.78),  # borde delantero cofre
        (-0.96, 0.85),  # base parabrisas
        (1.18, 0.86),   # base medallón trasero
        (2.06, 0.82),   # borde trasero cajuela
        (2.13, 0.68),   # trasera
        (2.13, 0.25),   # labio trasero inferior
        (1.65, GROUND_CLEARANCE),
        (-1.65, GROUND_CLEARANCE),
    ]
    bm_lower = bmesh.new()
    half_w = 0.88
    ring_l = [bm_lower.verts.new((-half_w, y, z)) for (y, z) in lower_profile_yz]
    ring_r = [bm_lower.verts.new((half_w, y, z)) for (y, z) in lower_profile_yz]
    bm_lower.faces.new(list(reversed(ring_l)))
    bm_lower.faces.new(ring_r)
    n = len(lower_profile_yz)
    for i in range(n):
        j = (i + 1) % n
        bm_lower.faces.new((ring_l[i], ring_l[j], ring_r[j], ring_r[i]))

    lower_obj = create_obj_from_bmesh("SedanLowerBody", bm_lower, mats["clay_body"], smooth=True, split_angle_deg=35.0)

    # 2) Cortar los 4 pasos de rueda reales con Boolean DIFFERENCE
    wheel_positions_bl = {
        "Socket_Wheel_FL": (-TRACK_HALF, -WHEELBASE * 0.5, AXLE_HEIGHT),
        "Socket_Wheel_FR": (TRACK_HALF, -WHEELBASE * 0.5, AXLE_HEIGHT),
        "Socket_Wheel_RL": (-TRACK_HALF, WHEELBASE * 0.5, AXLE_HEIGHT),
        "Socket_Wheel_RR": (TRACK_HALF, WHEELBASE * 0.5, AXLE_HEIGHT),
    }

    bpy.context.view_layer.objects.active = lower_obj
    for w_name, (wx, wy, wz) in wheel_positions_bl.items():
        side = -1.0 if wx < 0.0 else 1.0
        bm_cut = bmesh.new()
        bmesh.ops.create_cone(
            bm_cut,
            cap_ends=True,
            cap_tris=False,
            segments=28,
            radius1=WHEEL_ARCH_RADIUS,
            radius2=WHEEL_ARCH_RADIUS,
            depth=0.46,
            matrix=Matrix.Translation((side * 0.78, wy, wz)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
        )
        cut_obj = create_obj_from_bmesh(f"ArchCut_{w_name}", bm_cut, None, smooth=False, split_angle_deg=0.0)
        mod = lower_obj.modifiers.new(name=f"Bool_{w_name}", type="BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = cut_obj
        mod.solver = "EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cut_obj, do_unlink=True)

        # Fondo oscuro interior del paso de rueda (para que se vea profundidad)
        bm_well = bmesh.new()
        bmesh.ops.create_cone(
            bm_well,
            cap_ends=True,
            cap_tris=False,
            segments=24,
            radius1=WHEEL_ARCH_RADIUS - 0.015,
            radius2=WHEEL_ARCH_RADIUS - 0.015,
            depth=0.06,
            matrix=Matrix.Translation((side * 0.56, wy, wz)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
        )
        create_obj_from_bmesh(f"WheelWell_{w_name}", bm_well, mats["clay_dark"], smooth=True, split_angle_deg=40.0)

        # Disco de freno + caliper + maza + 5 espárragos visibles al quitar la rueda
        bm_disc = bmesh.new()
        bmesh.ops.create_cone(
            bm_disc,
            cap_ends=True,
            cap_tris=False,
            segments=24,
            radius1=0.155,
            radius2=0.155,
            depth=0.024,
            matrix=Matrix.Translation((side * 0.735, wy, wz)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
        )
        create_obj_from_bmesh(f"BrakeDisc_{w_name}", bm_disc, mats["clay_metal"], smooth=True, split_angle_deg=35.0)

        _make_box(
            f"BrakeCaliper_{w_name}",
            (0.065, 0.095, 0.13),
            (side * 0.735, wy + 0.115, wz + 0.03),
            mats["clay_trim"],
            bevel_width=0.008,
        )

        bm_hub = bmesh.new()
        bmesh.ops.create_cone(
            bm_hub,
            cap_ends=True,
            cap_tris=False,
            segments=20,
            radius1=0.072,
            radius2=0.068,
            depth=0.036,
            matrix=Matrix.Translation((side * 0.755, wy, wz)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
        )
        # 5 espárragos roscados exactamente en PCD = 0.1143
        for s_i in range(LUG_COUNT):
            ang = math.radians(s_i * (360.0 / LUG_COUNT))
            sy = wy - math.sin(ang) * LUG_CIRCLE_RADIUS
            sz = wz + math.cos(ang) * LUG_CIRCLE_RADIUS
            bmesh.ops.create_cone(
                bm_hub,
                cap_ends=True,
                cap_tris=False,
                segments=8,
                radius1=0.0065,
                radius2=0.0065,
                depth=0.032,
                matrix=Matrix.Translation((side * 0.785, sy, sz)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
            )
        create_obj_from_bmesh(f"HubAndStuds_{w_name}", bm_hub, mats["clay_metal"], smooth=True, split_angle_deg=35.0)

    # Bisel ligero sobre bordes de carrocería inferior
    bev_l = lower_obj.modifiers.new(name="Bevel", type="BEVEL")
    bev_l.width = 0.022
    bev_l.segments = 2
    bev_l.limit_method = "ANGLE"

    # 3) Cabina con tumblehome real (base más ancha que el techo)
    bm_cab = bmesh.new()
    base_pts = [
        (-0.82, -0.92, 0.84),
        (0.82, -0.92, 0.84),
        (0.82, 1.15, 0.85),
        (-0.82, 1.15, 0.85),
    ]
    top_pts = [
        (-0.67, -0.34, 1.44),
        (0.67, -0.34, 1.44),
        (0.67, 0.68, 1.44),
        (-0.67, 0.68, 1.44),
    ]
    vb = [bm_cab.verts.new(p) for p in base_pts]
    vt = [bm_cab.verts.new(p) for p in top_pts]
    bm_cab.faces.new(list(reversed(vb)))
    bm_cab.faces.new(vt)
    for i in range(4):
        j = (i + 1) % 4
        bm_cab.faces.new((vb[i], vb[j], vt[j], vt[i]))
    cab_obj = create_obj_from_bmesh("SedanCabin", bm_cab, mats["clay_body"], smooth=True, split_angle_deg=35.0)
    bev_c = cab_obj.modifiers.new(name="Bevel", type="BEVEL")
    bev_c.width = 0.030
    bev_c.segments = 2
    bev_c.limit_method = "ANGLE"

    # 4) Ventanas en tono gris oscuro mate (parabrisas, medallón y laterales)
    bm_win = bmesh.new()
    win_base = [
        (-0.78, -0.88, 0.87),
        (0.78, -0.88, 0.87),
        (0.78, 1.11, 0.88),
        (-0.78, 1.11, 0.88),
    ]
    win_top = [
        (-0.65, -0.36, 1.39),
        (0.65, -0.36, 1.39),
        (0.65, 0.66, 1.39),
        (-0.65, 0.66, 1.39),
    ]
    vwb = [bm_win.verts.new(p) for p in win_base]
    vwt = [bm_win.verts.new(p) for p in win_top]
    for i in range(4):
        j = (i + 1) % 4
        bm_win.faces.new((vwb[i], vwb[j], vwt[j], vwt[i]))
    create_obj_from_bmesh("SedanWindows", bm_win, mats["clay_glass"], smooth=False, split_angle_deg=0.0)

    # 5) Parachoques, parrilla, faros, calaveras, espejos, manijas y pestaña de gato
    _make_box("FrontBumper", (1.80, 0.20, 0.24), (0.0, -2.11, 0.36), mats["clay_trim"], bevel_width=0.025)
    _make_box("RearBumper", (1.80, 0.20, 0.24), (0.0, 2.11, 0.36), mats["clay_trim"], bevel_width=0.025)
    _make_box("FrontGrille", (0.86, 0.05, 0.16), (0.0, -2.13, 0.58), mats["clay_dark"], bevel_width=0.008)

    for side in (-1.0, 1.0):
        _make_box(f"Headlight_{'L' if side < 0 else 'R'}", (0.34, 0.06, 0.15), (side * 0.64, -2.12, 0.60), mats["clay_metal"], bevel_width=0.01)
        _make_box(f"Taillight_{'L' if side < 0 else 'R'}", (0.38, 0.06, 0.16), (side * 0.64, 2.12, 0.64), mats["clay_trim"], bevel_width=0.01)
        _make_box(f"Mirror_{'L' if side < 0 else 'R'}", (0.16, 0.10, 0.09), (side * 0.92, -0.68, 0.96), mats["clay_trim"], bevel_width=0.015)
        _make_box(f"HandleFront_{'L' if side < 0 else 'R'}", (0.03, 0.13, 0.035), (side * 0.89, -0.22, 0.78), mats["clay_dark"], bevel_width=0.004)
        _make_box(f"HandleRear_{'L' if side < 0 else 'R'}", (0.03, 0.13, 0.035), (side * 0.89, 0.56, 0.78), mats["clay_dark"], bevel_width=0.004)

    # Pestaña física visible del punto de apoyo del gato (pinch weld FL)
    jack_bl = godot_to_bl(JACK_POINT_GODOT)
    _make_box("JackPinchWeldFL", (0.06, 0.22, 0.04), (jack_bl.x, jack_bl.y, jack_bl.z), mats["clay_dark"], bevel_width=0.004)

    # Sockets
    sockets_g = {}
    for w_name, pos_bl in wheel_positions_bl.items():
        add_socket(w_name, pos_bl)
        sockets_g[w_name] = bl_to_godot(pos_bl)
    add_socket("Socket_Jack_FL", jack_bl)
    sockets_g["Socket_Jack_FL"] = bl_to_godot(jack_bl)

    bbox = save_and_export("sedan_body.blend", os.path.join("vehicles", "sedan_body.glb"))
    return {
        "glb": "assets/models/vehicles/sedan_body.glb",
        "blend": "art/blender/blend/sedan_body.blend",
        "wheelbase_m": WHEELBASE,
        "track_width_m": TRACK_HALF * 2.0,
        "axle_height_m": AXLE_HEIGHT,
        "wheel_arch_radius_m": WHEEL_ARCH_RADIUS,
        "ground_clearance_m": GROUND_CLEARANCE,
        "bbox_godot": bbox,
        "sockets_godot": sockets_g,
    }


def main():
    metrics = {
        "blender_version": ".".join(str(x) for x in bpy.app.version),
        "coordinate_system": "Godot 4 (+X right, +Y up, +Z front, meters)",
        "shared_standards": {
            "tire_outer_radius_m": TIRE_OUTER_RADIUS,
            "tire_bead_radius_m": TIRE_BEAD_RADIUS,
            "tire_width_m": TIRE_WIDTH,
            "rim_radius_m": RIM_RADIUS,
            "rim_width_m": RIM_WIDTH,
            "lug_count": LUG_COUNT,
            "pcd_m": PCD,
            "lug_circle_radius_m": LUG_CIRCLE_RADIUS,
            "lug_seat_x_m": LUG_SEAT_X,
            "lug_across_flats_m": LUG_AF,
            "lug_length_m": LUG_LENGTH,
        },
        "assets": {
            "tire_urban": build_tire_urban(),
            "rim_5spoke": build_rim_5spoke(),
            "rim_steel": build_rim_steel(),
            "lug_hex": build_lug_hex(),
            "lug_lock": build_lug_lock(),
            "sedan_body": build_sedan_body(),
        },
    }

    os.makedirs(os.path.dirname(METRICS_PATH), exist_ok=True)
    with open(METRICS_PATH, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)
    print(f"PACK 1 GENERATED OK -> {METRICS_PATH}")


if __name__ == "__main__":
    main()
