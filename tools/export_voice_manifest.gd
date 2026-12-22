extends SceneTree
## Offline only. Run with godot --headless -s res://tools/export_voice_manifest.gd

const OUT: String = "res://raw_assets/audio/voice_manifest.json"


func _init() -> void:
	process_frame.connect(_export, CONNECT_ONE_SHOT)


func _export() -> void:
	var pools: Dictionary = {"default": VoiceLines.VOICES}
	for role: String in ["blue_lantern", "bruiser", "enforcer", "shield_man", "marksman", "emp_specialist", "hatchet_man", "flamer", "grenadier",
			"mg42_gunner", "mg42_loader", "red_pole", "hornet", "kite", "incense_master", "straw_sandal", "white_paper_fan", "vanguard"]:
		var config: EnemyConfig = load("res://data/enemies/%s.tres" % role) as EnemyConfig
		pools[role] = config.voice_pool
	var radio: Dictionary = {}
	for key: StringName in RadioLines.LINES:
		var lines: Array = RadioLines.LINES[key]
		for i: int in lines.size():
			var id: StringName = RadioLines.clip_id(key, i)
			radio[id] = lines[i]
	var manifest: Dictionary = {
		"enemy": {
			"pools": pools,
			"path": "assets/audio/voice/{voice}/{situation}_{index}.ogg",
			"legacy": VoiceLines.LEGACY,
			"lines": VoiceLines.LINES,
		},
		"handler": {
			"path": "assets/audio/radio/{id}.ogg",
			"lines": radio,
		},
	}
	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	if not file:
		push_error("Cannot write " + OUT)
		quit(1)
		return
	file.store_line(JSON.stringify(manifest, "  "))
	file.close()
	print("Exported %d enemy situations and %d Handler lines" % [VoiceLines.LINES.size(), radio.size()])
	quit()
