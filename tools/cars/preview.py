"""Render the scene that was just built, for checking the shapes."""

import math

import bpy
from mathutils import Vector

VIEWS = {
    "front34": ((3.6, 5.4, 1.75), (0, 0.15, 0.62), 50),
    "rear34": ((3.8, -5.6, 1.9), (0, -0.15, 0.62), 46),
    "side": ((9.5, 0, 0.9), (0, 0, 0.68), 62),
    "front": ((0, 9.5, 0.9), (0, 0, 0.68), 110),
}


def render(name, folder, views=VIEWS, size=(960, 540), samples=24):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.62, 0.74, 0.88, 1)
    bg.inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.data.angle = 0.05
    sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(150))
    sc.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=80)
    ground = bpy.context.object
    mat = bpy.data.materials.new("ground")
    mat.use_nodes = True
    next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.32, 0.30, 0.27, 1)
    ground.data.materials.append(mat)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for key, (pos, target, lens) in views.items():
        cam.location = pos
        cam.data.lens = lens
        cam.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = str(folder / f"{name}_{key}.png")
        bpy.ops.render.render(write_still=True)
