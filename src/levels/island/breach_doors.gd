class_name BreachDoors
extends Node3D
## Every door on the island, and who's at them. Watches the operative each
## step (does he ease one open, does he go through it boot first) and the men,
## dogs and machines a few times a second (they open what's in their way).
## `at_hand` is the shut door in front of him: R3 kicks it (PlayerMelee) and
## the HUD says so.

const CONFIG: BreachConfig = preload("res://data/levels/breach.tres")
const MEN_EVERY: float = 0.1

## The door R3 would kick right now, and how many are waiting behind it.
static var at_hand: BreachDoor
static var behind_it: int = 0

var map: ChinatownMap
var cfg: BreachConfig = CONFIG
var doors: Array[BreachDoor] = []
## A kick on its way: the boot is up, it lands when this runs out.
var _kicking: BreachDoor
var _kick_left: float = 0.0
var _men: float = 0.0
## How long each dog has been scratching at a door.
var _scratch: Dictionary[int, float] = {}


func _ready() -> void:
	at_hand = null
	for m: Dictionary in map.layout["markers"]:
		if ChinatownMap.fstr(m, "kind") == "door":
			var d: BreachDoor = BreachDoor.make(m, cfg)
			d.name = "Door%d" % doors.size()
			add_child(d)
			doors.append(d)
	add_to_group(&"breach_doors")
	EventBus.blast_heard.connect(_on_blast)


func _exit_tree() -> void:
	at_hand = null
	behind_it = 0


## Doors of `building` (all of them if empty).
func of(building: String) -> Array[BreachDoor]:
	var out: Array[BreachDoor] = []
	for d: BreachDoor in doors:
		if building == "" or d.building == building:
			out.append(d)
	return out


func nearest(p: Vector3, within: float) -> BreachDoor:
	var best: BreachDoor = null
	var best_d: float = within
	for d: BreachDoor in doors:
		var r: float = d.position.distance_to(p)
		if r < best_d:
			best_d = r
			best = d
	return best


func _physics_process(delta: float) -> void:
	var p: Player = map.player
	if p and not p.dead and not p.piloting:
		_watch_player(p, delta)
	else:
		at_hand = null
		_kicking = null
	_men -= delta
	if _men <= 0.0:
		_men = MEN_EVERY
		_watch_men()


# ------------------------------------------------------------------ the operative

func _watch_player(p: Player, delta: float) -> void:
	if _kicking:
		_kick_left -= delta * TimeControl.player_boost()
		if _kick_left <= 0.0:
			var d: BreachDoor = _kicking
			_kicking = null
			_land_kick(d, p)
	at_hand = null
	behind_it = 0
	var look: Vector3 = -p.global_basis.z
	for d: BreachDoor in doors:
		if d.position.distance_squared_to(p.global_position) > 16.0 or d.state == BreachDoor.State.GONE:
			continue
		var l: Vector3 = d.local(p.global_position)
		if absf(l.y) > 1.4 or absf(l.x) > d.width * 0.5 + 0.55:
			if d.state == BreachDoor.State.OPEN and absf(l.y) < 1.4 and absf(l.z) < 1.5:
				d.ease_open(p.global_position, cfg.ease_time)
			continue
		var gap: float = absf(l.z)
		var ahead: Vector3 = d.through * -signf(l.z if l.z != 0.0 else 1.0)
		if d.state == BreachDoor.State.OPEN and gap < 1.6:
			d.ease_open(p.global_position, cfg.ease_time)  # stays open while he's in it
			continue
		if not d.is_shut():
			continue
		var facing: float = look.dot(ahead)
		var speed: float = p.velocity.dot(ahead)
		var straight: bool = absf(l.x) < d.width * 0.5 + 0.1
		if gap < cfg.kick_reach and facing > 0.55:
			at_hand = d
			behind_it = _waiting(d, p)
		if not straight:
			continue
		if p.is_sliding() or p.is_dropkicking():
			if speed > 3.0 and gap < 0.65 + speed * 0.05:
				_land_kick(d, p)
			continue
		if speed > cfg.kick_speed and p.is_sprinting() and facing > 0.5:
			if _kicking == null and gap < 0.7 + speed * cfg.kick_time:
				start_kick(p, d)
			continue
		if gap < cfg.ease_reach and (speed > 0.35 or (gap < 0.75 and facing > 0.4 and _pushing(p, ahead))) and _kicking != d:
			d.ease_open(p.global_position, cfg.ease_time_crouched if p.is_crouching() else cfg.ease_time)


## Leaning on the stick toward the door (his speed is nothing while it's shut).
func _pushing(p: Player, ahead: Vector3) -> bool:
	if not p.input_enabled:
		return false
	var s: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.2)
	var wish: Vector3 = p.global_basis * Vector3(s.x, 0.0, s.y)
	return wish.dot(ahead) > 0.3


## The boot comes up and lands on `d` after `kick_time` (R3, or running into it).
func start_kick(p: Player, d: BreachDoor) -> void:
	if _kicking or d == null:
		return
	_kicking = d
	_kick_left = cfg.kick_time
	p.stop_sprint()
	if p.dropkick_view:
		p.dropkick_view.start_front_kick(cfg.kick_time)
	Sfx.play_ui(&"mw7_swish", -9.0, 0.1)


func _land_kick(d: BreachDoor, p: Player) -> void:
	if d.state in [BreachDoor.State.GONE, BreachDoor.State.SLAMMING]:
		return
	var hits: int = d.kick(p.global_position, power(p), p)
	p.kick_view(cfg.view_kick)
	Rumble.pulse(cfg.rumble, Rumble.Rank.HIT)
	if hits > 0:
		# The beat where you see what you walked in on.
		TimeControl.hitstop(cfg.slow_time, cfg.slow_scale)
	else:
		TimeControl.hitstop(0.05, 0.12)


## A man thrown (or kicked) at `v` m/s into a shut door takes it with him.
func burst_by_body(at: Vector3, v: Vector3, by: Node) -> bool:
	for d: BreachDoor in doors:
		if not d.is_shut() or d.position.distance_squared_to(at) > 9.0:
			continue
		var l: Vector3 = d.local(at)
		var ahead: Vector3 = d.through * -signf(l.z if l.z != 0.0 else 1.0)
		var into: float = v.dot(ahead)
		if into > 3.5 and absf(l.x) < d.width * 0.5 + 0.15 and l.y > -0.3 and l.y < d.height and absf(l.z) < 0.55 + into * 0.035:
			d.kick(at, clampf(into / 7.0, 0.7, 1.6), by)
			return true
	return false


## 1 is a stock operative. Weight and myomers go into the door.
static func power(p: Player) -> float:
	if p.body == null:
		return 1.0
	return clampf(0.35 + 0.65 * p.body.usable_strength() * p.body.mass_kg / 100.0, 0.8, 1.9)


## Men standing where the door is about to be, or against the wall beside it.
func _waiting(d: BreachDoor, p: Player) -> int:
	var n: int = 0
	var far: float = -d.side_of(p.global_position)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e == null or not e.alive:
			continue
		var l: Vector3 = d.local(e.global_position)
		if l.z * far > 0.0 and l.z * far < cfg.throw_depth and absf(l.x) < d.width * 0.5 + cfg.side_reach and absf(l.y) < 1.6:
			n += 1
	return n


# ------------------------------------------------------------------ the others

func _watch_men() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e:
			_man_at(e)
			continue
		var dog: AttackDog = node as AttackDog
		if dog and dog.alive:
			_dog_at(dog)
	for node: Node in get_tree().get_nodes_in_group(&"hunters"):
		var h: HunterKiller = node as HunterKiller
		if h == null or not h.alive:
			continue
		var d: BreachDoor = _in_way(h.global_position, h.velocity, cfg.men_reach + 0.3, 0.25)
		if d and d.state != BreachDoor.State.OPEN:
			var go: Vector3 = d.through * -d.side_of(h.global_position)
			d.blow(go, 1.3, h)


func _man_at(e: Enemy) -> void:
	if not e.alive or e.passive or e.clinched or e.held:
		return
	if e.launched:
		# Thrown into it: the door loses.
		var t: BreachDoor = _in_way(e.global_position, e.velocity, 1.0, 5.0)
		if t and t.is_shut():
			t.blow(e.velocity, 0.7, null)
		return
	var d: BreachDoor = _in_way(e.global_position, e.velocity, cfg.men_reach, 0.3)
	if d == null and e._move_target != Vector3.INF and not e.nav.is_navigation_finished():
		# Up against it, going nowhere: his next step is on the other side.
		var to: Vector3 = e.nav.get_next_path_position() - e.global_position
		d = _in_way(e.global_position, to.normalized(), 0.9, 0.35)
	if d == null:
		return
	if d.is_shut() and e.state == Enemy.State.COMBAT and d.state == BreachDoor.State.SHUT and _fresh(e):
		d.kick(e.global_position, 0.7, e)
		return
	d.ease_open(e.global_position, cfg.men_time)


## On his heels: he goes through the door the hard way.
func _fresh(e: Enemy) -> bool:
	return e.squad != null and e.squad.clock - e.squad.seen_at < 6.0


## Dogs can't work a handle. They throw themselves at it.
func _dog_at(dog: AttackDog) -> void:
	var id: int = dog.get_instance_id()
	var d: BreachDoor = nearest(dog.global_position, 1.7)
	if d == null or not d.is_shut():
		_scratch.erase(id)
		return
	var t: float = _scratch.get(id, 0.0) + MEN_EVERY
	_scratch[id] = t
	if t > 1.1:
		_scratch.erase(id)
		d.kick(dog.global_position, 0.5, dog)


## The shut or half-shut door within `reach` that something at `p` moving
## along `v` (faster than `speed` toward it) is about to go through.
func _in_way(p: Vector3, v: Vector3, reach: float, speed: float) -> BreachDoor:
	for d: BreachDoor in doors:
		if d.state == BreachDoor.State.GONE or d.position.distance_squared_to(p) > 9.0:
			continue
		var l: Vector3 = d.local(p)
		if absf(l.z) > reach or absf(l.y) > 1.4 or absf(l.x) > d.width * 0.5 + 0.35:
			continue
		if d.state == BreachDoor.State.OPEN or v.dot(d.through) * -signf(l.z) > speed:
			return d
	return null


func _on_blast(source: Node, at: Vector3, loudness: float) -> void:
	# Explosions carry eight times their radius (Explosion.detonate).
	var r: float = loudness / 8.0
	if r < 2.0:
		return
	for d: BreachDoor in doors:
		var c: Vector3 = d.centre()
		if d.state != BreachDoor.State.GONE and c.distance_to(at) < r * 0.85:
			d.blow((c - at) if absf((c - at).dot(d.through)) > 0.05 else d.through, 1.2, source)
