class_name BolterDemo
extends Node
## Cloud screenshots of the bolter (`-- --demo=bolter:<shot>`, tools/screenshot.sh
## with `--capture-only=Camera3D`; docs/design.md §4.15). Freezes the game for the shot:
##   hip      at the hip, looking down the range
##   flight   a bolt in flight toward a man 14 m off: the motor's flare and the smoke it lays
##   burst    aimed down the iron sights, a bolt gone off in a man's trunk, a few frames on
##   wall     a bolt into the concrete pillar: the burst on its face
##   aim      down the iron sights (the rear notch and the front fin)
##   reload   the magazine out
## The capture waits (group capture_busy) until it has frozen.

var room: TestRoom
var shot: String = "hip"
var _frames: int = 0
var _done: bool = false
var _hit_at: int = -1
var _bursts: int = 0


func _ready() -> void:
	add_to_group(&"capture_busy")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: Player = room.player
	p.invulnerable = true
	p.global_position = Vector3(0.5, 0.0, 6.0)
	p.set_view(0.0, deg_to_rad(-3.0))


func _look_at(point: Vector3) -> void:
	var p: Player = room.player
	var d: Vector3 = (point - p.camera().global_position).normalized()
	p.set_view(atan2(-d.x, -d.z), asin(d.y))


func _physics_process(_delta: float) -> void:
	if _done:
		return
	_frames += 1
	var w: PlayerWeapon = room.player.weapon()
	if _frames == 10:
		w.select_now(w.index_of("Bolter"))
	if _frames < 60:
		return
	var br: BoltRounds = BoltRounds.get_for(room)
	match shot:
		"hip":
			if _frames > 70:
				_freeze()
		"flight":
			var e: Enemy = room.shooting_range.targets[2]
			if e == null:
				return
			if _frames < 66:
				_look_at(e.body.chest_position())
				return
			w.script_input(_frames == 66, false)
			for b: BoltRounds.Bolt in br.bolts:
				if b.live and b.travelled > 9.0 and _hit_at < 0:
					_hit_at = Engine.get_process_frames()
			# Two drawn frames on, so the smoke it lays is in the mesh.
			if _hit_at >= 0 and Engine.get_process_frames() >= _hit_at + 2:
				_freeze()
		"burst":
			# Aimed down the sights at a man's trunk, 7 m.
			var t: Enemy = room.shooting_range.targets[0]
			if t == null:
				return
			if _frames < 110:
				_look_at(t.body.chest_position() + Vector3.UP * 0.05)
				w.script_input(false, true)
				_bursts = br.body_bursts
				return
			w.script_input(_frames == 110, true)
			if br.body_bursts > _bursts:
				if _hit_at < 0:
					_hit_at = _frames
				if _frames >= _hit_at + 5:
					_freeze()
		"wall":
			if _frames < 66:
				_look_at(Vector3(0.0, 1.5, -8.4))
				_bursts = br.bursts
				return
			w.script_input(_frames == 66, false)
			if br.bursts > _bursts:
				if _hit_at < 0:
					_hit_at = _frames
				if _frames >= _hit_at + 3:
					_freeze()
		"aim":
			w.script_input(false, true)
			if _frames > 120:
				_freeze()
		"reload":
			if _frames == 60:
				w.script_input(true, false)
			if _frames == 66:
				w.script_input(false, false, true)
			if _frames > 66 and w.mechanism.reload_progress() > w.data.mag_out_point + 0.1:
				_freeze()


func _freeze() -> void:
	var br: BoltRounds = BoltRounds.get_for(room)
	for b: BoltRounds.Bolt in br.bolts:
		if b.live:
			print("bolter demo: bolt at %s travelled %.1f m, %.0f m/s, visible %s, trail %d points" % [b.pos, b.travelled,
					b.vel.length(), b.node.visible, b.trail.points.size() if b.trail else -1])
	print("bolter demo: launched %d, bursts %d (in bodies %d), trails %d" % [br.launched, br.bursts, br.body_bursts,
			br.trail_count()])
	_done = true
	get_tree().paused = true
	remove_from_group(&"capture_busy")
