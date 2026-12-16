"""Project the complete casting onto a single rigid, UV-mapped shell in Cycles."""

import math
import time

import bakeutil
import bpy
import numpy as np

from finish import LIGHT


def prepare(low):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in low:
        ob.select_set(True)
    ob = low[0]
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob.name = ob.data.name = "HK-09 Baseline"
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(59), island_margin=0.0003, area_weight=0.12, margin_method="ADD"
    )
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    uv = me.uv_layers.active.data
    weights = {
        g.index: (
            2.9
            if g.name == "Scanner"
            else 1.35
            if g.name.startswith(("Spring", "Blade"))
            else 1.25
            if g.name.startswith(("Claw", "Thorax"))
            else 1.0
        )
        for g in ob.vertex_groups
    }
    # Allocate more of the atlas to the plates carrying identification.
    marked = {"unit", "insignia", "hazard", "division", "shin", "gauntlet", "thigh"}
    for f in me.polygons:
        scale = weights[me.vertices[f.vertices[0]].groups[0].group]
        if me.materials[f.material_index].name in marked:
            scale *= 1.65
        if scale != 1:
            for i in f.loop_indices:
                uv[i].uv *= scale
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, shape_method="AABB", margin_method="FRACTION", margin=0.0013)
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    me.update()
    print(
        len(me.polygons),
        "triangles",
        len(me.vertices),
        "vertices",
        len(ob.vertex_groups),
        "parts",
        flush=True,
    )
    return ob


def merge_castings(high):
    # Bake all the source parts as a single evaluated mesh. Shadow rays then
    # hit neighbouring parts. Preserve each part's rest-space paint projection.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in high:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = high[0]
    bpy.ops.object.convert(target="MESH")
    for obj in high:
        me = obj.data
        coords = np.empty(len(me.vertices) * 3, dtype="f")
        me.vertices.foreach_get("co", coords)
        me.attributes.new("Rest", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", coords)
    bpy.ops.object.join()
    src = bpy.context.active_object
    for mat in src.data.materials:
        nt = mat.node_tree
        for node in list(nt.nodes):
            if node.type != "TEX_COORD":
                continue
            att = nt.nodes.new("ShaderNodeAttribute")
            att.attribute_name = "Rest"
            for link in list(node.outputs["Object"].links):
                nt.links.new(att.outputs["Vector"], link.to_socket)
    print("Source", src.name, len(src.data.polygons), "faces", flush=True)
    return [src]


def bake(sc, high, low, out, size, joints):
    t = time.monotonic()

    def log(s):
        print(round(time.monotonic() - t, 1), s, flush=True)

    high = merge_castings(high)
    ob = prepare(low)
    log("UVs packed")
    mats = {m for obj in high for m in obj.data.materials}
    dst = bpy.data.materials.new("Projection")
    ob.data.materials.clear()
    ob.data.materials.append(dst)
    for obj in high:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = ob
    # One-step emission transfers. AO rays trace the assembled high-detail body.
    textures = {}
    for name in ("basecolor", "orm", "emission", "normal"):
        image = bakeutil._new_image("hk09_base_" + name, size, name in ("normal", "orm"))
        bakeutil._set_target([dst], image)
        for mat in mats:
            nt = mat.node_tree
            bs = nt.nodes["Principled BSDF"]
            if name == "normal":
                continue
            emit = nt.nodes.new("ShaderNodeEmission")
            emit.name = "bake_emit"
            if name == "basecolor":
                src = bs.inputs["Base Color"]
                if src.is_linked:
                    nt.links.new(src.links[0].from_socket, emit.inputs[0])
                else:
                    emit.inputs[0].default_value = src.default_value
            if name == "emission":
                strength = bs.inputs["Emission Strength"].default_value
                v = bs.inputs["Emission Color"].default_value
                emit.inputs[0].default_value = (*[c * strength / max(LIGHT.values()) for c in v[:3]], 1)
            if name == "orm":
                combine = nt.nodes.new("ShaderNodeCombineColor")
                ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
                ao.samples = 16
                ao.inputs["Distance"].default_value = 0.08
                nt.links.new(ao.outputs["AO"], combine.inputs[0])
                for i, key in [(1, "Roughness"), (2, "Metallic")]:
                    src = bs.inputs[key]
                    if src.is_linked:
                        nt.links.new(src.links[0].from_socket, combine.inputs[i])
                    else:
                        combine.inputs[i].default_value = src.default_value
                nt.links.new(combine.outputs[0], emit.inputs[0])
            nt.links.new(emit.outputs[0], nt.nodes["Material Output"].inputs[0])
        sc.cycles.samples = 1
        bpy.ops.object.bake(
            type="NORMAL" if name == "normal" else "EMIT",
            use_selected_to_active=True,
            cage_extrusion=0.0024,
            max_ray_distance=0.014,
            margin=max(3, int(0.0014 * size)),
            margin_type="EXTEND",
            use_clear=True,
        )
        for mat in mats:
            bakeutil._restore([mat])
        image.filepath_raw = str(out / (image.name + ".png"))
        image.file_format = "PNG"
        image.save()
        textures[name] = image
        log(name)

    import motion
    rig = motion.install([ob], joints)

    def export(suffix):
        bakeutil.apply_baked_material(
            ob, textures, "HK-09 Baseline • graphite", emission_strength=max(LIGHT.values())
        )
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        rig.select_set(True)
        bpy.ops.export_scene.gltf(
            export_animation_mode="ACTIONS",
            export_frame_range=False,
            filepath=str(out / ("hunter_killer_baseline" + suffix + ".glb")),
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_tangents=True,
            export_image_format="AUTO",
        )
        log("exported " + str(size if not suffix else 2048))

    export("")
    # Reuse the source atlas and exact vertex layout for the smaller version.
    if size == 4096:
        for name, source in textures.items():
            space = source.colorspace_settings.name
            source.scale(2048, 2048)
            path = str(out / (source.name + "_2K.png"))
            source.filepath_raw = path
            source.save()
            image = bpy.data.images.load(path, check_existing=False)
            image.colorspace_settings.name = space
            textures[name] = image
        export("_2K")
