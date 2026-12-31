class_name RunProfile
extends RefCounted
## Persistent Survival meta-profile saved to user://profile.cfg (Plan 2026 W2.6).
## Tracks per-map & per-Track personal bests plus horizontal cosmetic Suit Paint
## Finish unlocks (never raw stat power creep).

const DEFAULT_PATH: String = "user://profile.cfg"


class MapRecord:
	extends RefCounted
	var best_wave: int = 0
	var best_kills: int = 0
	var fastest_wave20_sec: float = -1.0
	var best_headshots: int = 0
	var best_hand_kills: int = 0
	var longest_sec: float = 0.0


class TrackRecord:
	extends RefCounted
	var best_wave: int = 0
	var best_kills: int = 0
	var runs: int = 0


class RecordOutcome:
	extends RefCounted
	var new_record: bool = false
	var newly_unlocked: Array[String] = []
	## The best on this map before this run (null: the first run here).
	var before: MapRecord = null


## Horizontal cosmetic Suit Paint Finishes unlocked via organic run milestones.
const FINISHES: Array[Dictionary] = [
	{"id": "brushed_titanium", "name": "Brushed Titanium", "hint": "Reach Wave 5 on any map"},
	{"id": "blood_matte", "name": "Blood-Stained Matte", "hint": "Score 15 cumulative Clinch/Snatch kills"},
	{"id": "carbon_gold", "name": "Carbon Weave Gold", "hint": "Execute a Triad Boss"},
	{"id": "red_teak_camo", "name": "Red Teak Camo", "hint": "Reach Wave 10 on any map"},
]

var path: String = DEFAULT_PATH
var total_runs: int = 0
var total_kills: int = 0
var bosses_executed: int = 0
var total_clinch_snatch: int = 0
var map_records: Dictionary[String, MapRecord] = {}
var track_records: Dictionary[String, TrackRecord] = {}
## Unlocked finish IDs.
var unlocked_finishes: Array[String] = []


func _init(p_path: String = DEFAULT_PATH) -> void:
	path = p_path
	load_profile()


func load_profile() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return
	total_runs = cfg.get_value("totals", "total_runs", 0)
	total_kills = cfg.get_value("totals", "total_kills", 0)
	bosses_executed = cfg.get_value("totals", "bosses_executed", 0)
	total_clinch_snatch = cfg.get_value("totals", "total_clinch_snatch", 0)
	var fins: Variant = cfg.get_value("unlocks", "finishes", [])
	unlocked_finishes.clear()
	if fins is Array:
		for f: Variant in fins:
			var s: String = str(f)
			if s != "" and s not in unlocked_finishes:
				unlocked_finishes.append(s)
	map_records.clear()
	track_records.clear()
	for sec: String in cfg.get_sections():
		if sec.begins_with("map:"):
			var mid: String = sec.trim_prefix("map:")
			var mr: MapRecord = MapRecord.new()
			mr.best_wave = cfg.get_value(sec, "best_wave", 0)
			mr.best_kills = cfg.get_value(sec, "best_kills", 0)
			mr.fastest_wave20_sec = cfg.get_value(sec, "fastest_wave20_sec", -1.0)
			mr.best_headshots = cfg.get_value(sec, "best_headshots", 0)
			mr.best_hand_kills = cfg.get_value(sec, "best_hand_kills", 0)
			mr.longest_sec = cfg.get_value(sec, "longest_sec", 0.0)
			map_records[mid] = mr
		elif sec.begins_with("track:"):
			var tid: String = sec.trim_prefix("track:")
			var tr: TrackRecord = TrackRecord.new()
			tr.best_wave = cfg.get_value(sec, "best_wave", 0)
			tr.best_kills = cfg.get_value(sec, "best_kills", 0)
			tr.runs = cfg.get_value(sec, "runs", 0)
			track_records[tid] = tr


func save_profile() -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("totals", "total_runs", total_runs)
	cfg.set_value("totals", "total_kills", total_kills)
	cfg.set_value("totals", "bosses_executed", bosses_executed)
	cfg.set_value("totals", "total_clinch_snatch", total_clinch_snatch)
	cfg.set_value("unlocks", "finishes", unlocked_finishes)
	for mid: String in map_records:
		var mr: MapRecord = map_records[mid]
		var sec: String = "map:%s" % mid
		cfg.set_value(sec, "best_wave", mr.best_wave)
		cfg.set_value(sec, "best_kills", mr.best_kills)
		cfg.set_value(sec, "fastest_wave20_sec", mr.fastest_wave20_sec)
		cfg.set_value(sec, "best_headshots", mr.best_headshots)
		cfg.set_value(sec, "best_hand_kills", mr.best_hand_kills)
		cfg.set_value(sec, "longest_sec", mr.longest_sec)
	for tid: String in track_records:
		var tr: TrackRecord = track_records[tid]
		var sec2: String = "track:%s" % tid
		cfg.set_value(sec2, "best_wave", tr.best_wave)
		cfg.set_value(sec2, "best_kills", tr.best_kills)
		cfg.set_value(sec2, "runs", tr.runs)
	return cfg.save(path)


static func normalize_map_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	if s.is_empty() or s.contains("chinatown"):
		return "chinatown"
	if s.contains("hotel") or s.contains("golden dragon"):
		return "hotel"
	if s.contains("jungle") or s.contains("red teak"):
		return "jungle"
	if s.contains("island") or s.contains("deep water"):
		return "island"
	if s.contains("freighter") or s.contains("deadweight"):
		return "freighter"
	if s.contains("laundry") or s.contains("spin cycle"):
		return "laundry"
	return s


## Records a finished Survival run, updates personal bests & unlocks, and saves.
func record_run(map_id: String, track_name: String, wave: int, kills: int,
		bosses: int = 0, clinch_snatch: int = 0, wave20_sec: float = -1.0,
		headshots: int = 0, seconds: float = 0.0) -> RecordOutcome:
	var mid: String = normalize_map_id(map_id)
	var tid: String = track_name.strip_edges() if not track_name.strip_edges().is_empty() else "Phantom"
	total_runs += 1
	total_kills += maxi(kills, 0)
	bosses_executed += maxi(bosses, 0)
	total_clinch_snatch += maxi(clinch_snatch, 0)

	var mr: MapRecord = map_records.get(mid)
	var before: MapRecord = null
	if mr == null:
		mr = MapRecord.new()
		map_records[mid] = mr
	else:
		before = MapRecord.new()
		before.best_wave = mr.best_wave
		before.best_kills = mr.best_kills
		before.best_headshots = mr.best_headshots
		before.best_hand_kills = mr.best_hand_kills
		before.longest_sec = mr.longest_sec
	mr.best_headshots = maxi(mr.best_headshots, headshots)
	mr.best_hand_kills = maxi(mr.best_hand_kills, clinch_snatch)
	mr.longest_sec = maxf(mr.longest_sec, seconds)
	var new_record: bool = wave > mr.best_wave or (wave == mr.best_wave and kills > mr.best_kills and kills > 0)
	mr.best_wave = maxi(mr.best_wave, wave)
	mr.best_kills = maxi(mr.best_kills, kills)
	if wave20_sec > 0.0 and (mr.fastest_wave20_sec < 0.0 or wave20_sec < mr.fastest_wave20_sec):
		mr.fastest_wave20_sec = wave20_sec

	var tr: TrackRecord = track_records.get(tid)
	if tr == null:
		tr = TrackRecord.new()
		track_records[tid] = tr
	if wave > tr.best_wave:
		new_record = true
	tr.best_wave = maxi(tr.best_wave, wave)
	tr.best_kills = maxi(tr.best_kills, kills)
	tr.runs += 1

	var out: RecordOutcome = RecordOutcome.new()
	out.new_record = new_record
	out.before = before
	if wave >= 5:
		_unlock("brushed_titanium", out.newly_unlocked)
	if total_clinch_snatch >= 15:
		_unlock("blood_matte", out.newly_unlocked)
	if bosses_executed >= 1:
		_unlock("carbon_gold", out.newly_unlocked)
	if wave >= 10:
		_unlock("red_teak_camo", out.newly_unlocked)

	save_profile()
	return out


func _unlock(id: String, out: Array[String]) -> void:
	if id not in unlocked_finishes:
		unlocked_finishes.append(id)
		out.append(id)


func map_best_wave(map_id: String) -> int:
	var mr: MapRecord = map_records.get(normalize_map_id(map_id))
	return mr.best_wave if mr else 0


func map_best_kills(map_id: String) -> int:
	var mr: MapRecord = map_records.get(normalize_map_id(map_id))
	return mr.best_kills if mr else 0


func track_best_wave(track_name: String) -> int:
	var tr: TrackRecord = track_records.get(track_name.strip_edges())
	return tr.best_wave if tr else 0


func summary_for(map_id: String, track_name: String) -> String:
	var mw: int = map_best_wave(map_id)
	var mk: int = map_best_kills(map_id)
	var tw: int = track_best_wave(track_name)
	var parts: PackedStringArray = PackedStringArray()
	if mw > 0:
		parts.append("MAP BEST: WAVE %d (%d KILLS)" % [mw, mk])
	if tw > 0:
		parts.append("%s BEST: WAVE %d" % [track_name.to_upper(), tw])
	if not unlocked_finishes.is_empty():
		parts.append("FINISHES: %d / %d" % [unlocked_finishes.size(), FINISHES.size()])
	return "  ·  ".join(parts)
