extends SceneTree
## Films the short previews of the actives on the field terminal's cards
## (docs/design.md §8.4): each active used on men in the test range, eight
## small frames in one sheet, assets/ui/actives/<part id>.webp.
## Run (docs/polish-plan.md F6), then import the project:
##   xvfb-run -a godot --fixed-fps 60 --rendering-method mobile --rendering-driver vulkan \
##     --resolution 640x360 --audio-driver Dummy -s res://tools/active_previews.gd -- --out=<folder> [--only=<part id>,...]

## What each one needs on the body to come online.
const NEEDS: Dictionary[StringName, Array] = {
	&"sd3_shrike_drone": [&"nl3_cortical_uplink"], &"ad2_arc_projector": [&"pc3_power_cell"], &"tc4_thermoptic_shroud": [&"hp4_hyperoxic_lungs"],
	&"vj4_vector_thrusters": [&"kd4_gyro_knees"], &"ps2_acoustic_lure": [&"mr1_mesh_relay"], &"cw7_crosswire": [&"sa2_synaptic_accelerator"],
	&"bl8_breakwater": [&"fr2_modular_rails"], &"pd6_piledriver": [&"fr2_modular_rails"], &"xs4_switchback": [&"sa2_synaptic_accelerator"],
	&"rx9_reflex_overclock": [&"sa2_synaptic_accelerator"], &"rk8_requisition_key": [&"nl3_cortical_uplink", &"sa2_synaptic_accelerator"],
	&"gx4_gauss_arm": [&"tl3_titanium_skeleton"], &"mw7_monofilament_whip": [&"sa2_synaptic_accelerator"], &"nt5_mesh_arm": [&"hm5_hydraulic_myomer", &"cb1_carbon_sheathing"],
	&"kr5_ram_thrusters": [&"tl3_titanium_skeleton"], &"bw6_fan_shield": [&"tl3_titanium_skeleton"], &"sx8_urticating_setae": [&"sa2_synaptic_accelerator"],
	&"lc6_lorentz_catcher": [&"hs5_heat_sinks"], &"hv3_harvester_hive": [&"sa2_synaptic_accelerator"],
}
const ALL: Array[StringName] = [
	&"rx9_reflex_overclock", &"gx4_gauss_arm", &"mw7_monofilament_whip", &"nt5_mesh_arm", &"sd3_shrike_drone", &"kr5_ram_thrusters",
	&"tc4_thermoptic_shroud", &"bw6_fan_shield", &"ad2_arc_projector", &"sx8_urticating_setae", &"lc6_lorentz_catcher", &"hv3_harvester_hive",
	&"xs4_switchback", &"vj4_vector_thrusters", &"ps2_acoustic_lure", &"cw7_crosswire", &"bl8_breakwater", &"pd6_piledriver", &"rk8_requisition_key",
]

var out: String = "res://assets/ui/actives"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("shot: boot")
	var only: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var film: GDScript = load("res://tools/active_previews_film.gd") as GDScript
	for id: StringName in ALL:
		if not only.is_empty() and String(id) not in only:
			continue
		var made: Object = film.new()
		var reel: Node = made as Node
		reel.set(&"id", id)
		reel.set(&"needs", NEEDS.get(id, []))
		root.add_child(reel)
		var picture: Image = await reel.call(&"run")
		reel.queue_free()
		await process_frame
		if picture:
			picture.save_webp("%s/%s.webp" % [out, id], true, 0.86)
			print("shot: ", id)
		else:
			print("shot: FAILED ", id)
	quit()
