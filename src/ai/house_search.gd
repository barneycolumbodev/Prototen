class_name HouseSearch
extends RefCounted
## What a squad does when the operative goes to ground in a building (owner,
## 2026-12-24: "lose your enemies and go inside and then kick the door open as
## they're gathered outside the door looking for you"; docs/design.md §7.4).
##
## Squad asks it every step (`tick`). While he's inside with nobody seeing or
## hearing him, the lookouts have nothing to report: the squad knows which
## building he went into and no more. The packs that hunt pick its doors,
## stand either side of them and shout, then kick them in and go through the
## rooms. He can shoot them through the wall, come out boot first into the
## middle of them, or be out of another window by then: they search the house
## he was in, not the place he is. Whoever sees him, the hunt is on again.
##
## Outdoors, keeping quiet and out of sight only makes the lookouts slower.

## They've lost him in a building.
signal gone_to_ground(house: House)

enum Phase { OFF, STACK, SEARCH, COLD }

const CONFIG: HouseSearchConfig = preload("res://data/enemies/house_search.tres")


class House:
	var name: String
	var rooms: Array[AABB] = []
	## Its rooms and whatever they close in (the courtyard).
	var bounds: AABB
	## Doors with the outside on one side.
	var ways_in: Array[BreachDoor] = []


class Order:
	var door: BreachDoor
	## Where he stands at the door; then the room he's to look in.
	var post: Vector3
	var room: int = 0
	var point_man: bool = false


var cfg: HouseSearchConfig = CONFIG
var houses: Array[House] = []
var phase: Phase = Phase.OFF
var target: House
var orders: Dictionary[Enemy, Order] = {}
var searches: int = 0
var breaches: int = 0
var _time: float = 0.0
var _hold: float = -1.0
var _shout: float = 0.0
var _assign: float = 0.0
var _loud_at: float = -99.0
var _clock: float = 0.0
var _stops: Array[Vector3] = []


func _init(markers: Array, doors: BreachDoors) -> void:
	var by_name: Dictionary[String, House] = {}
	for m: Dictionary in markers:
		if ChinatownMap.fstr(m, "kind") != "room":
			continue
		var key: String = ChinatownMap.fstr(m, "building")
		if not by_name.has(key):
			var made: House = House.new()
			made.name = key
			by_name[key] = made
			houses.append(made)
		var s: Array = m["size"]
		var sx: float = s[0]
		var sy: float = s[1]
		var sz: float = s[2]
		var size: Vector3 = Vector3(sx, sz, sy)
		var box: AABB = AABB(ChinatownMap.fpos(m) - size * 0.5, size)
		var h: House = by_name[key]
		h.bounds = box if h.rooms.is_empty() else h.bounds.merge(box)
		h.rooms.append(box)
	if doors == null:
		return
	for h: House in houses:
		for d: BreachDoor in doors.of(h.name):
			var up: Vector3 = d.position + Vector3.UP
			if h.bounds.has_point(up + d.through * 1.1) != h.bounds.has_point(up - d.through * 1.1):
				h.ways_in.append(d)
	EventBus.shot_fired.connect(_on_shot)


func _on_shot(shooter: Node, origin: Vector3, _dir: Vector3) -> void:
	var p: Player = shooter as Player
	if p == null:
		return
	# A suppressed gun from inside a house is just a man falling down.
	var blast: bool = origin.distance_to(p.global_position) > 2.5
	if blast or p.weapon() == null or p.weapon().data == null or p.weapon().data.flash_scale >= 0.5:
		_loud_at = _clock


## The building `p` is in, or null outdoors.
func house_at(p: Vector3) -> House:
	for h: House in houses:
		if h.bounds.has_point(p + Vector3.UP * 0.9):
			return h
	return null


func active() -> bool:
	return phase == Phase.STACK or phase == Phase.SEARCH


## Steps the search. True while the lookouts have nothing to say about him.
func tick(squad: Squad, p: Player, delta: float) -> bool:
	_clock += delta
	_time += delta
	var unseen: float = squad.clock - squad.seen_at
	var loud: bool = p.noise_level() > cfg.quiet_noise or _clock - _loud_at < 0.8
	if active() and (unseen < 0.25 or squad.has_active_decoy() or p.piloting):
		stop(squad)
		return false
	match phase:
		Phase.OFF:
			if unseen < cfg.lose_after or loud or squad.has_active_decoy() or p.piloting:
				return false
			var h: House = house_at(p.global_position)
			if h == null or h.ways_in.is_empty():
				return _clock > cfg.quiet_refresh and squad.clock - maxf(squad.seen_at, squad.tip_at) < cfg.quiet_refresh
			_begin(squad, h)
			return true
		Phase.STACK:
			_stack(squad, p, loud and house_at(p.global_position) == target, delta)
			return true
		Phase.SEARCH:
			if _time > cfg.search_time or orders.is_empty():
				phase = Phase.COLD
				_time = 0.0
				orders.clear()
			else:
				_sweep(squad)
			return true
		Phase.COLD:
			if _time > cfg.cold_time:
				phase = Phase.OFF
			return false
	return false


func stop(squad: Squad) -> void:
	phase = Phase.COLD if active() else phase
	# Seen again before it got going: the next house can start at once.
	_time = maxf(0.0, cfg.cold_time - 1.5)
	for e: Enemy in orders:
		if is_instance_valid(e) and e.alive and squad.intel.is_finite():
			e.last_known = squad.intel
	orders.clear()
	target = null


# ------------------------------------------------------------------ the doors

func _begin(squad: Squad, h: House) -> void:
	phase = Phase.STACK
	target = h
	searches += 1
	_time = 0.0
	_hold = -1.0
	_shout = 1.0
	_assign = 0.0
	orders.clear()
	squad.intel = h.bounds.get_center()
	_give_orders(squad)
	gone_to_ground.emit(h)


## Who can be sent: on his feet, hunting, and not looking at him.
func _able(squad: Squad, e: Enemy) -> bool:
	return is_instance_valid(e) and e.alive and not e.passive and not e.out_of_fight() and e.boss == null and e.jet == null \
			and e.mg == null and not e.held and not e.clinched and not e.nailed and not e.sees_player and squad.is_hunting(e.pack) \
			and e.state in [Enemy.State.IDLE, Enemy.State.ALERT, Enemy.State.COMBAT]


## Each pack takes the nearest door nobody has, as many as fit beside it.
func _give_orders(squad: Squad) -> void:
	var door_of: Dictionary[int, BreachDoor] = {}
	var taken: Dictionary[BreachDoor, int] = {}
	for e: Enemy in orders.keys():
		if not _able(squad, e):
			orders.erase(e)
			continue
		var o: Order = orders[e]
		door_of[e.pack] = o.door
		var had: int = taken.get(o.door, 0)
		taken[o.door] = had + 1
	for e: Enemy in squad.members:
		if orders.has(e) or not _able(squad, e):
			continue
		var d: BreachDoor = door_of.get(e.pack)
		if d == null:
			d = _pick_door(e, taken)
			door_of[e.pack] = d
		if d == null:
			continue
		var n: int = taken.get(d, 0)
		if n >= cfg.men_per_door:
			continue
		var post: Vector3 = post_at(d, n, e)
		if not post.is_finite():
			continue
		var o: Order = Order.new()
		o.door = d
		o.post = post
		o.point_man = n == 0
		orders[e] = o
		taken[d] = n + 1
		_send(e, post)


func _pick_door(e: Enemy, taken: Dictionary[BreachDoor, int]) -> BreachDoor:
	var best: BreachDoor = null
	var best_d: float = INF
	for d: BreachDoor in target.ways_in:
		var r: float = d.position.distance_to(e.global_position) + (14.0 if taken.has(d) else 0.0)
		if r < best_d:
			best_d = r
			best = d
	return best


## The way out of the house at `d`.
func outward(d: BreachDoor) -> Vector3:
	return d.through if not target.bounds.has_point(d.position + Vector3.UP + d.through * 1.1) else -d.through


## The `n`th man's place at door `d`: either side of it, close to the wall,
## then behind them, then a second one beside the first. INF: nowhere to stand.
func post_at(d: BreachDoor, n: int, e: Enemy) -> Vector3:
	var out: Vector3 = outward(d)
	var half: float = d.width * 0.5
	var spots: Array[Vector3] = [
		d.position + d.along * (half + cfg.beside) + out * cfg.off_wall,
		d.position - d.along * (half + cfg.beside) + out * cfg.off_wall,
		d.position + d.along * 0.7 + out * cfg.back,
		d.position - d.along * (half + cfg.beside + 1.0) + out * (cfg.off_wall + 0.25),
	]
	var want: Vector3 = spots[mini(n, spots.size() - 1)]
	var map: RID = e.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return want
	var at: Vector3 = NavigationServer3D.map_get_closest_point(map, want)
	if Vector2(at.x - want.x, at.z - want.z).length() > 1.1:
		return Vector3.INF
	return at


func _send(e: Enemy, at: Vector3) -> void:
	e._release_token()
	e.set_squad_role(Squad.Role.NONE)
	e.last_known = at
	if e.state != Enemy.State.ALERT:
		e._enter(Enemy.State.ALERT)


func _stack(squad: Squad, p: Player, loud: bool, delta: float) -> void:
	_assign -= delta
	if _assign <= 0.0:
		_assign = 0.8
		_give_orders(squad)
		for e: Enemy in orders:
			# A footstep through the wall doesn't break the line.
			if e.state == Enemy.State.ALERT:
				e.last_known = orders[e].post
	if orders.is_empty():
		if _time > cfg.gather_time:
			phase = Phase.COLD
			_time = 0.0
		return
	var there: int = 0
	for e: Enemy in orders:
		if is_instance_valid(e) and _flat(e.global_position - orders[e].post) < 1.9:
			there += 1
	if _hold < 0.0 and there > 0 and (there >= mini(orders.size(), 3) or _time > cfg.gather_time):
		_hold = randf_range(cfg.hold_min, cfg.hold_max)
	_shout -= delta
	if _shout <= 0.0 and there > 0:
		_shout = cfg.shout_every * randf_range(0.8, 1.3)
		_call(squad, p)
	if loud and there > 0:
		_hold = minf(_hold, cfg.hurry) if _hold >= 0.0 else cfg.hurry
	if _hold >= 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_breach(squad)


## The one nearest him does the shouting, so he knows which door it is.
func _call(squad: Squad, p: Player) -> void:
	var mouth: Enemy = null
	for e: Enemy in orders:
		if is_instance_valid(e) and e.alive and (mouth == null or e.global_position.distance_to(p.global_position) < mouth.global_position.distance_to(p.global_position)):
			mouth = e
	if mouth:
		# "Come out, you coward!", "How long can you hide?", "Check every corner!"
		var lines: Array[int] = [2, 3, 4, 5]
		squad.callout(mouth, &"hunt", true, lines[randi() % lines.size()])


# ------------------------------------------------------------------ inside

func _breach(squad: Squad) -> void:
	phase = Phase.SEARCH
	_time = 0.0
	breaches += 1
	_stops = stops_in(target)
	var kicked: Array[BreachDoor] = []
	var k: int = 0
	for e: Enemy in orders:
		if not is_instance_valid(e):
			continue
		var o: Order = orders[e]
		if o.door not in kicked and _flat(e.global_position - o.door.position) < 3.6:
			kicked.append(o.door)
			if o.door.is_shut():
				o.door.kick(e.global_position, cfg.boot, e)
		# In from the door, each to the nearest room the last man didn't take.
		o.room = _nearest_stop(o.door.position, k)
		k += 1
		if not _stops.is_empty():
			e.last_known = _stops[o.room]
	for e: Enemy in orders:
		if is_instance_valid(e) and e.alive:
			squad.callout(e, &"advance", true)
			break


## Places to look in: down the length of every room, a stride off the walls.
static func stops_in(h: House) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r: AABB in h.rooms:
		var long_x: bool = r.size.x >= r.size.z
		var length: float = r.size.x if long_x else r.size.z
		var n: int = maxi(1, roundi(length / 6.5))
		for i: int in n:
			var t: float = (i + 0.5) / n * length
			var c: Vector3 = r.get_center()
			out.append(Vector3(r.position.x + t if long_x else c.x, r.position.y + 0.1, c.z if long_x else r.position.z + t))
	return out


## The `skip`th nearest stop to `at`.
func _nearest_stop(at: Vector3, skip: int) -> int:
	var order: Array[int] = []
	for i: int in _stops.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return _stops[a].distance_squared_to(at) < _stops[b].distance_squared_to(at))
	return order[skip % order.size()] if not order.is_empty() else 0


func _sweep(squad: Squad) -> void:
	for e: Enemy in orders.keys():
		if not _able(squad, e):
			orders.erase(e)


## Where Squad.search_point sends him, or INF if he has no orders.
func point_for(e: Enemy) -> Vector3:
	if not active() or not orders.has(e):
		return Vector3.INF
	var o: Order = orders[e]
	if phase == Phase.STACK:
		return o.post
	if _stops.is_empty():
		return Vector3.INF
	# He's asked because he got there: on to the next one nobody else is going to.
	var used: Dictionary[int, bool] = {}
	for other: Enemy in orders:
		if other != e:
			used[orders[other].room] = true
	var best: int = o.room
	var best_d: float = INF
	for i: int in _stops.size():
		if i == o.room or used.has(i):
			continue
		var d: float = _stops[i].distance_to(e.global_position) + randf() * 5.0
		if d < best_d:
			best_d = d
			best = i
	o.room = best
	var map: RID = e.get_world_3d().navigation_map
	return NavigationServer3D.map_get_closest_point(map, _stops[best]) if NavigationServer3D.map_get_iteration_id(map) > 0 else _stops[best]


## What he keeps his eyes on while he waits at a door (INF: nothing).
func watch_for(e: Enemy) -> Vector3:
	if phase != Phase.STACK or not orders.has(e):
		return Vector3.INF
	return orders[e].door.centre()


## Nothing about him is known but the house: packs that hold off hold off from it.
func anchor() -> Vector3:
	return target.bounds.get_center() if active() and target else Vector3.INF


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
