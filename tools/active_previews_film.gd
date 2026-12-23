extends Node
## One active, one take (tools/active_previews.gd).

const FRAME := Vector2i(320, 180)
const COLUMNS: int = 4
const FRAMES: int = 8

var id: StringName
var needs: Array = []
var room: TestRoom
var p: Player
var squad: Squad
var part: ActivePart
var men: Array[Enemy] = []
var sheet: Image = Image.create_empty(FRAME.x * COLUMNS, FRAME.y * 2, false, Image.FORMAT_RGB8)
var taken: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false  # Drawn only for a frame of the film.


func run() -> Image:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	p = room.player
	p.invulnerable = true
	await wait(8)
	room.shooting_range.clear_targets()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(p)
	var body := BodyLoadout.new()
	var library: PartLibrary = load("res://data/body/part_library.tres") as PartLibrary
	body.install(library.find(&"cs1_carapace"))
	for need: StringName in needs:
		body.install(library.find(need))
	body.install(library.find(id))
	p.apply_loadout(body)
	p.global_position = Vector3(0, 0, 7)
	p.set_view(0, -0.03)
	p.reset_camera_smoothing()
	part = p.augments.find(id)
	p.augments.select(part.slot)
	await wait(30)
	if part.is_offline():
		print("shot: offline ", part.offline_reason())
	var take: Callable = Callable(self, String(id).get_slice("_", 0))
	await take.call()
	for action: StringName in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_window(1.0)
	TimeControl.set_slowmo(1.0)
	Gore.clear()
	Ballistics.clear()
	Grenades.clear()
	room.queue_free()
	await get_tree().process_frame
	return sheet if taken == FRAMES else null


func wait(ticks: int) -> void:
	for i: int in ticks:
		await get_tree().physics_frame


func until(ready_now: Callable, most: int = 180) -> void:
	for i: int in most:
		if ready_now.call():
			return
		await get_tree().physics_frame


func active() -> void:
	await until(func() -> bool: return part.state == ActivePart.State.ACTIVE)


func shoot(count: int, gap: int = 5) -> void:
	for i: int in count:
		if taken >= FRAMES:
			return
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		RenderingServer.render_loop_enabled = true
		for warm: int in 2:
			await RenderingServer.frame_post_draw
		var frame: Image = get_viewport().get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		# The middle of the view: a card is small, and the men have to read.
		frame = frame.get_region(Rect2i(107, 84, 426, 240))
		frame.resize(FRAME.x, FRAME.y, Image.INTERPOLATE_LANCZOS)
		@warning_ignore("integer_division")
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, FRAME), Vector2i(taken % COLUMNS, taken / COLUMNS) * FRAME)
		taken += 1
		RenderingServer.render_loop_enabled = false
		await wait(gap)


func man(at: Vector3, health: float = 0.0, role: String = "gunman") -> Enemy:
	var m := Enemy.new()
	m.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	m.passive = true
	m.look_seed = men.size() + 3
	squad.add(m)
	room.add_child(m)
	m.global_position = at
	var to: Vector3 = p.global_position - at
	m.face(atan2(to.x, to.z))
	if health > 0.0:
		m.health = health
	men.append(m)
	return m


func aim(m: Enemy, off: Vector3 = Vector3.ZERO) -> void:
	GunplayDemo.aim_at(p, m.body.chest_position() + off)


func hail(m: Enemy) -> void:
	var eye: Vector3 = p.camera().global_position
	var from: Vector3 = m.body.chest_position() + Vector3(0, 0.25, 0) + (eye - m.global_position).normalized() * 0.6
	var at: Vector3 = eye + Vector3(randf_range(0.5, 1.1) * signf(m.global_position.x), randf_range(-0.7, 0.3), 0)
	Ballistics.fire(m.config.weapon, from, (at - from).normalized(), m, from)


# ------------------------------------------------------------------ the takes

func rx9() -> void:
	var a := man(Vector3(-0.9, 0, 2.5))
	var b := man(Vector3(1.3, 0, 1.5))
	await wait(20)
	await shoot(1)
	p.augments.use_selected()
	await active()
	for i: int in 7:
		hail(a)
		hail(b)
		await shoot(1, 3)


func gx4() -> void:
	var a := man(Vector3(0.3, 0, 1.6))
	man(Vector3(0.45, 0, -0.6))
	await wait(20)
	aim(a, Vector3(0, 0.1, 0))
	p.augments.use_selected()
	await shoot(3, 7)
	await active()
	aim(a, Vector3(0, 0.1, 0))
	await wait(6)
	await shoot(1, 1)
	(part as GaussArm).script_fire()
	await wait(1)
	await shoot(4, 4)


func mw7() -> void:
	var a := man(Vector3(0.1, 0, 3.6))
	man(Vector3(1.2, 0, 3.2))
	await wait(20)
	aim(a, Vector3(0.3, 0, 0))
	p.augments.use_selected()
	await shoot(1)
	await active()
	await shoot(1, 1)
	(part as Whip).script_lash()
	await wait(3)
	await shoot(6, 3)


func nt5() -> void:
	var a := man(Vector3(0.1, 0, 2.4))
	var b := man(Vector3(1.0, 0, -1.6))
	await wait(20)
	aim(a)
	p.augments.use_selected()
	await active()
	await shoot(1, 1)
	var arm := part as MeshArm
	arm.script_fire()
	await wait(4)
	await shoot(1)
	await until(func() -> bool: return arm.mode == MeshArm.Mode.HOLDING)
	await wait(8)
	await shoot(1, 6)
	aim(b, Vector3(0, 0.3, 0))
	await shoot(1, 1)
	arm.script_fire()
	await until(func() -> bool: return arm.throws > 0)
	await shoot(4, 5)


func sd3() -> void:
	var a := man(Vector3(0.6, 0, -3))
	man(Vector3(1.6, 0, -3.6))
	await wait(20)
	p.augments.use_selected()
	await shoot(2, 8)
	await active()
	await wait(20)
	var drone := part as ShrikeDrone
	var goal: Vector3 = a.body.chest_position() + Vector3(0, 0.5, 1.3)
	for i: int in 4:
		var at: Vector3 = Vector3(-1.0, 3.2, 5.0).lerp(goal, i / 3.0)
		drone.craft.global_position = at
		var to: Vector3 = a.body.chest_position() - at
		drone.set_view(atan2(-to.x, -to.z), asin(to.normalized().y))
		await wait(2)
		await shoot(1, 1)
	drone.script_detonate()
	await wait(1)
	await shoot(2, 5)


func kr5() -> void:
	var a := man(Vector3(0, 0, 1.2))
	man(Vector3(0.9, 0, 0.4))
	await wait(20)
	aim(a)
	await shoot(1, 1)
	p.augments.use_selected()
	await shoot(7, 4)


func tc4() -> void:
	man(Vector3(-0.6, 0, 3.4))
	man(Vector3(1.4, 0, 2.2))
	await wait(20)
	await shoot(2, 6)
	p.augments.use_selected()
	await shoot(6, 7)


func bw6() -> void:
	var a := man(Vector3(0.4, 0, 4.4))
	await wait(20)
	aim(a, Vector3(0.36, 0, 0))
	p.augments.use_selected()
	await shoot(3, 6)
	await active()
	await shoot(1, 1)
	Input.action_press(&"aim")
	await wait(3)
	Input.action_release(&"aim")
	await shoot(4, 4)


func ad2() -> void:
	var a := man(Vector3(0.1, 0, 3.4), 300)
	man(Vector3(1.4, 0, 2.6), 300)
	man(Vector3(-1.2, 0, 2.2), 300)
	await wait(20)
	aim(a)
	p.augments.use_selected()
	await shoot(2, 6)
	var arc := part as ArcProjector
	await until(func() -> bool: return arc.discharges > 0)
	await shoot(6, 3)


func sx8() -> void:
	var a := man(Vector3(-0.5, 0, 3.0))
	var b := man(Vector3(0.8, 0, 2.4))
	await wait(20)
	aim(a, Vector3(0.6, 0, 0))
	p.augments.use_selected()
	await shoot(1, 1)
	var hairs := part as Setae
	await until(func() -> bool: return hairs.hairs_grown() >= hairs.needles.size() + 40, 600)
	await shoot(1, 1)
	hairs.script_mark(a, &"head")
	hairs.script_mark(b, &"chest")
	hairs.script_mark(b, &"head")
	await shoot(1, 2)
	hairs.script_throw()
	await shoot(3, 4)
	await shoot(2, 14)


func lc6() -> void:
	var a := man(Vector3(-0.8, 0, 1.6), 400)
	var b := man(Vector3(0.9, 0, 1.0), 400)
	await wait(20)
	aim(a, Vector3(0.8, 0, 0))
	var catcher := part as LorentzCatcher
	catcher.script_hold(true)
	p.augments.use_selected()
	await active()
	for i: int in 24:
		hail(a if i % 2 == 0 else b)
		await wait(2)
		if i % 6 == 5:
			await shoot(1, 1)
	a.health = 40
	b.health = 40
	aim(a, Vector3(0.25, 0, 0))
	catcher.script_hold(false)
	await wait(2)
	await shoot(4, 6)


func hv3() -> void:
	var a := man(Vector3(0.1, 0, 3.4))
	await wait(20)
	aim(a)
	p.invulnerable = false
	p.health = 60.0
	p.invulnerable = true
	p.augments.use_selected()
	await shoot(8, 9)


func xs4() -> void:
	var a := man(Vector3(0.3, 0, -1))
	man(Vector3(-1.8, 0, -3))
	await wait(20)
	aim(a)
	await shoot(1, 1)
	Input.action_press(&"active_use")
	await wait(10)
	await shoot(3, 7)
	Input.action_release(&"active_use")
	await wait(2)
	await shoot(4, 5)


func vj4() -> void:
	var a := man(Vector3(0.2, 0, 1.4))
	await wait(20)
	aim(a)
	var spot: Vector3 = p.camera().global_position
	await shoot(1, 1)
	# The rounds go where you just were.
	for side: StringName in [&"move_right", &"move_left"] as Array[StringName]:
		await until(func() -> bool: return part.can_start())
		Input.action_press(side)
		await wait(2)
		p.augments.use_selected()
		for i: int in 3 if side == &"move_right" else 4:
			await wait(3)
			var from: Vector3 = a.body.chest_position() + Vector3(0, 0.25, 0.5)
			Ballistics.fire(a.config.weapon, from, (spot - from).normalized(), a, from)
			await wait(1)
			await shoot(1, 1)
		Input.action_release(side)
		spot = p.camera().global_position


func ps2() -> void:
	var a := man(Vector3(-1.5, 0, 2.6))
	var b := man(Vector3(1.4, 0, 1.8))
	await wait(20)
	p.set_view(0, -0.42)
	await shoot(1, 1)
	p.augments.use_selected()
	await wait(4)
	await shoot(1, 1)
	var lure := part as AcousticLure
	await until(func() -> bool: return lure.landed)
	p.set_view(0, -0.16)
	for i: int in 6:
		for m: Enemy in [a, b]:
			var to: Vector3 = lure.puck.global_position - m.global_position
			m.face(atan2(to.x, to.z))
		await shoot(1, 8)


func cw7() -> void:
	var a := man(Vector3(-1.4, 0, 2.4), 400)
	var b := man(Vector3(1.4, 0, 2.4), 400)
	await wait(20)
	aim(a)
	await shoot(1, 1)
	var wire := part as Crosswire
	wire.toggle()
	await until(func() -> bool: return wire.deployed == 1)
	await shoot(1, 3)
	aim(b)
	wire.toggle()
	await wait(3)
	p.set_view(0, -0.03)
	await shoot(3, 6)
	wire.toggle()
	await shoot(3, 3)


func bl8() -> void:
	man(Vector3(-0.6, 0, 1.2))
	man(Vector3(0.8, 0, 0.8))
	await wait(20)
	await shoot(1, 1)
	p.augments.use_selected()
	await shoot(3, 6)
	await active()
	p.augments.use_selected()
	await shoot(4, 5)


func pd6() -> void:
	var a := man(Vector3(0.1, 0, 5.2), 900)
	man(Vector3(1.0, 0, 3.6))
	await wait(20)
	aim(a)
	p.augments.use_selected()
	await shoot(2, 7)
	await active()
	Input.action_press(&"fire")
	await wait(2)
	Input.action_release(&"fire")
	await shoot(3, 4)
	var driver := part as Piledriver
	await until(func() -> bool: return driver._swing <= 0)
	driver.pressure = 3
	Input.action_press(&"aim")
	await wait(2)
	Input.action_release(&"aim")
	await shoot(3, 4)


func rk8() -> void:
	var bot := HunterKiller.spawn(room, squad, Vector3(0.4, 0, 1.2))
	bot.set_physics_process(false)
	man(Vector3(-0.7, 0, 9.5))  # Behind you: for the robot's own eyes.
	await wait(20)
	GunplayDemo.aim_at(p, bot.global_position + Vector3.UP * 1.4)
	await shoot(1, 1)
	Input.action_press(&"active_use")
	await wait(3)
	Input.action_release(&"active_use")
	await shoot(4, 12)
	# Not the white flash in between: this plays in a loop.
	await until(func() -> bool: return bot.piloted, 240)
	bot.set_physics_process(true)
	await wait(12)
	await shoot(3, 10)
