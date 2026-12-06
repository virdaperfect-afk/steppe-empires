"""Generate production-ready stylized Central Asian RTS building assets.

The CI image installs Blender and NumPy from Ubuntu packages before invoking this script.
Run with: blender --background --python tools/blender/generate_buildings.py
Exports one GLB per building into Steppe_Empires_V4/assets/3d/buildings/.
"""
import bpy
import math
import os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "Steppe_Empires_V4", "assets", "3d", "buildings")
os.makedirs(OUT, exist_ok=True)

def mat(name, color, roughness=0.82, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1.0)
    bs.inputs["Roughness"].default_value = roughness
    bs.inputs["Metallic"].default_value = metallic
    return m

BRICK = mat("Sun-baked Bukhara brick", (0.48, 0.235, 0.12))
BRICK_LIGHT = mat("Cut sandstone", (0.72, 0.52, 0.31))
MORTAR = mat("Deep mortar", (0.22, 0.15, 0.10))
WOOD = mat("Dark carved walnut", (0.20, 0.105, 0.055))
WOOD_LIGHT = mat("Weathered timber", (0.43, 0.27, 0.13))
TURQUOISE = mat("Glazed turquoise tile", (0.035, 0.39, 0.39), 0.32)
TURQUOISE_LIGHT = mat("Turquoise tile highlights", (0.20, 0.66, 0.60), 0.3)
GOLD = mat("Aged brass", (0.62, 0.39, 0.12), 0.38, 0.65)
FELT = mat("Ivory felt", (0.78, 0.68, 0.50))
RED_FELT = mat("Oxblood felt", (0.42, 0.095, 0.055))
DARK = mat("Shadow openings", (0.055, 0.035, 0.025))
STONE = mat("Pale limestone", (0.58, 0.52, 0.40))

def finish(obj, material, bevel=0.035):
    obj.data.materials.append(material)
    if bevel:
        mod = obj.modifiers.new("Soft worn stone edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj

def cube(name, loc, scale, material, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, material, bevel)

def cylinder(name, loc, radius, depth, material, vertices=24, bevel=0.025):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    return finish(obj, material, bevel)

def uv_sphere(name, loc, scale, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, material, 0.0)

def beam(name, a, b, radius, material, vertices=8):
    mid = (Vector(a) + Vector(b)) * 0.5
    direction = Vector(b) - Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=direction.length, location=mid)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = direction.to_track_quat("Z", "Y")
    return finish(obj, material, 0.008)

def arch_facade(prefix, x, y, z, width, height, material):
    # Deep inset doorway, jambs, lintel and a curved segmented arch.
    cube(prefix+"_shadow", (x,y,z+height*0.42), (width*0.48,0.12,height*0.78), DARK, 0.01)
    cube(prefix+"_jambL", (x-width*0.29,y-0.08,z+height*0.39), (width*0.12,0.22,height*0.82), material)
    cube(prefix+"_jambR", (x+width*0.29,y-0.08,z+height*0.39), (width*0.12,0.22,height*0.82), material)
    bpy.ops.mesh.primitive_torus_add(major_radius=width*0.23, minor_radius=0.055, major_segments=24, minor_segments=8, location=(x,y-0.09,z+height*0.79))
    tor = bpy.context.object
    tor.name = prefix+"_carved_arch"
    tor.scale.y = 0.35
    finish(tor, GOLD, 0.0)

def ornament_band(prefix, x, y, z, width, material=GOLD):
    cube(prefix+"_upper_moulding", (x,y,z), (width,0.16,0.10), material, 0.012)
    cube(prefix+"_lower_moulding", (x,y,z-0.18), (width,0.16,0.07), BRICK_LIGHT, 0.01)
    for i in range(9):
        xx=x-width*0.44+i*width*0.11
        beam(prefix+"_geometric_inlay_%02d"%i,(xx,y-0.095,z-0.16),(xx+width*0.055,y-0.095,z-0.03),0.018,material,6)

def reset(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.name = name

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    path=os.path.join(OUT,name+".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_materials="EXPORT")
    print("EXPORTED",path)

def build_palace():
    reset("Bukhara Palace")
    cube("massive_stone_plinth",(0,0,0.35),(8.8,6.0,0.7),STONE,0.12)
    cube("main_brick_volume",(0,0,2.1),(8.0,5.2,3.2),BRICK,0.08)
    cube("front_sandstone_course",(0,-2.66,1.15),(8.1,0.16,0.22),BRICK_LIGHT)
    cube("upper_sandstone_course",(0,-2.66,3.45),(8.1,0.16,0.18),BRICK_LIGHT)
    for x in [-3.1,-1.55,0,1.55,3.1]:
        arch_facade("Iwan_"+str(x),x,-2.72,0.65,1.15,2.65,BRICK_LIGHT)
        cube("pier_cap_"+str(x),(x,-2.82,3.28),(0.55,0.28,0.22),GOLD)
    ornament_band("front_tile_frieze",0,-2.78,3.72,7.8)
    # Three ribbed turquoise domes with drums, rings and finials.
    for x,y,r in [(0,0,1.25),(-2.8,0.2,0.72),(2.8,0.2,0.72)]:
        cylinder("dome_drum",(x,y,3.95),r*0.82,0.65,BRICK_LIGHT)
        uv_sphere("ribbed_dome",(x,y,4.55),(r,r,0.92*r),TURQUOISE)
        for k in range(12):
            ang=2*math.pi*k/12
            beam("dome_rib",(x,y,4.1),(x+math.cos(ang)*r*0.82,y+math.sin(ang)*r*0.82,4.65),0.025,TURQUOISE_LIGHT,6)
        cylinder("dome_crown",(x,y,5.42 if r>1 else 5.0),0.12,0.22,GOLD,12)
        beam("finial",(x,y,5.48 if r>1 else 5.06),(x,y,5.9 if r>1 else 5.42),0.025,GOLD)
    for x in [-4.0,4.0]:
        cube("corner_tower",(x,0,2.15),(0.85,5.4,3.8),BRICK_LIGHT,0.08)
        cube("tower_battlement",(x,0,4.15),(1.05,5.55,0.35),STONE,0.04)
        for yy in [-2.2,-1.1,0,1.1,2.2]:
            cube("crenel",(x,yy,4.45),(0.28,0.32,0.35),BRICK_LIGHT)
    export("bukhara_palace")

def build_barracks():
    reset("Steppe Barracks")
    cube("stone_foundation",(0,0,0.25),(6.0,4.6,0.5),STONE)
    cube("mudbrick_walls",(0,0,1.65),(5.5,4.1,2.5),BRICK)
    # Gabled roof built from two sloped planes.
    for side in [-1,1]:
        verts=[(-3.0,side*2.25,2.75),(3.0,side*2.25,2.75),(3.0,0,4.25),(-3.0,0,4.25)]
        mesh=bpy.data.meshes.new("roof_plane_mesh"); mesh.from_pydata(verts,[],[(0,1,2,3)])
        ob=bpy.data.objects.new("timber_roof_slope",mesh); bpy.context.collection.objects.link(ob); finish(ob,WOOD_LIGHT,0.0)
    beam("ridge_beam",(-3,0,4.28),(3,0,4.28),0.12,WOOD)
    for x in [-2.2,-1.1,0,1.1,2.2]:
        beam("roof_rafter",(x,-2.15,2.82),(x,0,4.22),0.055,WOOD)
        beam("roof_rafter",(x,2.15,2.82),(x,0,4.22),0.055,WOOD)
    arch_facade("main_gate",0,-2.12,0.45,1.8,2.25,BRICK_LIGHT)
    cube("reinforced_gate",(0,-2.24,1.4),(1.05,0.13,1.85),WOOD,0.04)
    for x in [-2.1,2.1]:
        cube("arrow_slit",(x,-2.12,1.9),(0.22,0.08,0.75),DARK,0.01)
    ornament_band("barracks_frieze",0,-2.12,2.9,5.2)
    export("steppe_barracks")

def build_stable():
    reset("Steppe Stable")
    cube("raised_stone_base",(0,0,0.3),(6.6,4.8,0.6),STONE)
    cube("timber_stable_body",(0,0,1.65),(6.0,4.2,2.2),WOOD_LIGHT)
    for x in [-2.2,-0.75,0.75,2.2]:
        cube("stall_partition",(x,-0.4,1.4),(0.12,3.2,1.8),WOOD)
        cube("stall_door",(x,-2.15,1.1),(1.25,0.14,1.35),WOOD)
        for z in [0.7,1.1,1.5]:
            cube("door_crossbar",(x,-2.24,z),(1.18,0.08,0.07),GOLD,0.01)
    for side in [-1,1]:
        beam("roof_spar",( -3,side*2.2,2.7),(0,0,4.0),0.07,WOOD)
        beam("roof_spar",(3,side*2.2,2.7),(0,0,4.0),0.07,WOOD)
    cube("roof_cap",(0,0,3.95),(6.4,0.28,0.22),WOOD)
    export("steppe_stable")

def build_market():
    reset("Silk Road Bazaar")
    cube("courtyard_platform",(0,0,0.16),(7.5,5.5,0.32),STONE)
    for x in [-3.0,0,3.0]:
        for y in [-1.8,1.8]:
            cylinder("carved_market_post",(x,y,1.55),0.11,2.8,WOOD,12)
            cylinder("post_cap",(x,y,2.98),0.18,0.14,GOLD,12)
    # Three fabric awnings, alternating jewel tones.
    for x, material in [(-1.5,RED_FELT),(1.5,TURQUOISE)]:
        verts=[(x-1.6,-2.25,2.9),(x+1.6,-2.25,2.9),(x+1.6,2.25,2.9),(x-1.6,2.25,2.9)]
        mesh=bpy.data.meshes.new("awning_mesh"); mesh.from_pydata(verts,[],[(0,1,2,3)])
        ob=bpy.data.objects.new("woven_awning",mesh); bpy.context.collection.objects.link(ob); finish(ob,material,0.0)
        for dx in [-1.2,-0.4,0.4,1.2]:
            cube("awning_valance",(x+dx,-2.28,2.7),(0.38,0.10,0.38),material,0.06)
    for x in [-2.4,0,2.4]:
        cube("merchant_counter",(x,-0.7,0.75),(1.5,0.75,0.9),WOOD)
        for i in range(4):
            cylinder("trade_goods",(x-0.48+i*0.32,-0.75,1.28),0.12,0.26,[GOLD,BRICK_LIGHT,TURQUOISE][i%3],12)
    export("silk_road_market")

def build_watchtower():
    reset("Fortress Watchtower")
    cube("square_footing",(0,0,0.4),(3.0,3.0,0.8),STONE,0.1)
    cube("tower_shaft",(0,0,2.4),(2.25,2.25,3.8),BRICK,0.08)
    for z in [1.2,2.5,3.8]:
        cube("stone_string_course",(0,-1.17,z),(2.35,0.12,0.13),BRICK_LIGHT)
    cube("parapet",(0,0,4.45),(2.8,2.8,0.55),STONE)
    for x in [-1.0,-0.5,0,0.5,1.0]:
        for y in [-1.0,1.0]:
            cube("crenellation",(x,y,4.82),(0.25,0.25,0.35),BRICK_LIGHT)
    for y in [-1.0,1.0]:
        for x in [-1.0,1.0]:
            cube("arrow_loop",(x,y,3.5),(0.16,0.10,0.65),DARK,0.01)
    cylinder("turquoise_roof_base",(0,0,5.0),1.25,0.25,TURQUOISE)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=1.2, radius2=0.0, depth=1.25, location=(0,0,5.72))
    finish(bpy.context.object,TURQUOISE,0.02)
    export("fortress_watchtower")

def build_yurt():
    reset("Nomad Aul Yurt")
    cylinder("wooden_floor",(0,0,0.16),2.15,0.32,WOOD,48)
    # Hollow felt wall with an actual front doorway gap (toward -Y).
    wall_vertices=[]
    wall_faces=[]
    wall_segments=64
    for i in range(wall_segments+1):
        angle=-math.pi/2+math.radians(28)+i*(2*math.pi-math.radians(56))/wall_segments
        ca,sa=math.cos(angle),math.sin(angle)
        wall_vertices.extend([
            (1.90*ca,1.90*sa,0.34),(2.02*ca,2.02*sa,0.34),
            (1.90*ca,1.90*sa,2.18),(2.02*ca,2.02*sa,2.18)
        ])
    for i in range(wall_segments):
        a=i*4
        b=(i+1)*4
        wall_faces.extend([
            (a,b,b+2,a+2),
            (a+1,a+3,b+3,b+1),
            (a+2,b+2,b+3,a+3),
            (a,b,a+1,b+1)
        ])
    wall_mesh=bpy.data.meshes.new("hollow_felt_wall_mesh")
    wall_mesh.from_pydata(wall_vertices,[],wall_faces)
    wall_mesh.materials.append(FELT)
    wall_obj=bpy.data.objects.new("hollow_felt_wall_with_doorway",wall_mesh)
    bpy.context.collection.objects.link(wall_obj)
    # Lattice ribs around the cylindrical wall.
    for i in range(32):
        a=2*math.pi*i/32
        beam("lattice_diagonal_A",(2.01*math.cos(a),2.01*math.sin(a),0.38),(2.01*math.cos(a+0.12),2.01*math.sin(a+0.12),2.1),0.025,WOOD,6)
        beam("lattice_diagonal_B",(2.01*math.cos(a+0.12),2.01*math.sin(a+0.12),0.38),(2.01*math.cos(a),2.01*math.sin(a),2.1),0.025,WOOD,6)
    # Conical felt roof with radial rafters and central smoke crown.
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=2.15, radius2=0.35, depth=1.35, location=(0,0,2.88))
    finish(bpy.context.object,RED_FELT,0.025)
    for i in range(24):
        a=2*math.pi*i/24
        beam("roof_rib",(0.35*math.cos(a),0.35*math.sin(a),3.58),(2.05*math.cos(a),2.05*math.sin(a),2.25),0.035,GOLD,6)
    cylinder("smoke_ring",(0,0,3.62),0.42,0.12,WOOD,32)
    cylinder("felt_door_frame",(0,-2.03,1.1),0.52,0.10,GOLD,24)
    cube("yurt_door",(0,-2.10,1.05),(0.82,0.12,1.55),WOOD,0.04)
    for z in [0.52,0.88,1.24,1.58]:
        cube("door_carved_band",(0,-2.18,z),(0.7,0.025,0.035),GOLD,0.005)
    export("nomad_yurt")

def main():
    build_palace()
    build_barracks()
    build_stable()
    build_market()
    build_watchtower()
    build_yurt()
    print("Completed six stylized low-poly/high-detail building exports.")

if __name__ == "__main__":
    main()
