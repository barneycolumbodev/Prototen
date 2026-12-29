"""Blender side of the held blade finishes. All three are built in grip space
(+Y out toward the blade, -Z toward its edge), then posed in the prosthetic.
Each keeps its own blood surface and one atlas for the whole tool.
"""
import argparse
import os
import sys
import tempfile

import bpy
import bakeutil


def options(*weapons):
    """Remove builder-specific arguments before the shared hand kit parses its own."""
    parser = argparse.ArgumentParser(add_help=False)
    if weapons:
        parser.add_argument("--weapon", choices=weapons, default=weapons[0])
    parser.add_argument("--maps", default="", help="retain the position and material bakes for repainting")
    start = sys.argv.index("--") + 1 if "--" in sys.argv else len(sys.argv)
    args, rest = parser.parse_known_args(sys.argv[start:])
    sys.argv[start:] = rest
    return args


def finish(weapon, prefix, script, out, maps):
    """Unwrap the blade, spine, grip and fittings in 3D, before turning the wrist."""
    if not out:  # --preview alone checks the fit without baking
        return
    mesh = weapon.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    pivot = weapon.location.copy()
    weapon.location = (0, 0, 0)
    # An applied boolean (the guard eye or hanging hole) can leave an unused empty slot.
    for i in reversed(range(len(mesh.materials))):
        if mesh.materials[i] is None:
            mesh.materials.pop(index=i)
    source = list(mesh.materials)
    # The KB-1 guard and pins share hardware with the live arm. Leave its materials
    # alone, including the texture projection BodyColors gives them in the game.
    shared = {m.name: m for m in source if m.name in ("gunmetal", "steel")}
    for i, mat in enumerate(source):
        if mat.name in shared:
            mesh.materials[i] = mat.copy()
    # These are already bevelled game meshes. Their baked maps describe the real
    # contact patches at the eye, the guard, grip rings and the hammered-in pins.
    high = weapon.copy()
    high.data = mesh.copy()
    weapon.users_collection[0].objects.link(high)
    blade = next(m.name for m in source if m.name.startswith("blade_"))
    bakeutil.unwrap(weapon, boost={blade: 1.5, "grip_tape": .7}, angle_deg=45)
    # At the origin the unposed arm cuts through the grip. Keep it out of the
    # ambient occlusion bake so it cannot leave a permanent hand-shaped stain.
    nearby = [obj for obj in bpy.context.scene.objects
              if obj.type == "MESH" and obj not in (high, weapon) and not obj.hide_render]
    for obj in nearby:
        obj.hide_render = True
    try:
        with tempfile.TemporaryDirectory() as scratch:
            tex_dir = os.path.dirname(os.path.abspath(out))
            tex = bakeutil.bake_finished(high, weapon, list(mesh.materials), 1024, tex_dir, prefix, script,
                                         maps or scratch, cage=.0003, ray=.0012, emission=False)
    finally:
        for obj in nearby:
            obj.hide_render = False
        bpy.data.objects.remove(high)
        weapon.location = pivot

    # Collapse blade_* into one blood surface. Every other slot keeps its old
    # material name and stays out of that pass, including the handle and grip.
    slots = [blade if m.name.startswith("blade_") else m.name for m in source]
    unique = list(dict.fromkeys(slots))
    indices = [unique.index(slots[poly.material_index]) for poly in mesh.polygons]
    for m in source:
        if m.name not in shared:
            m.name += "_source"
    first = bakeutil.apply_baked_material(weapon, tex, unique[0])
    for name in unique[1:]:
        if name in shared:
            mesh.materials.append(shared[name])
        else:
            mat = first.copy()
            mat.name = name
            mesh.materials.append(mat)
    mesh.polygons.foreach_set("material_index", indices)
