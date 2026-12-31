class_name Augments
extends Node
## The player's active parts (docs/design.md §3.4): one ActivePart node per
## active in the loadout, up to three. They all fire from LB; the D-pad picks
## which one LB uses (owner, 2026-11-07): left = slot 1, down = slot 2,
## right = slot 3. A press of LB toggles the selected part. Parts keep running
## when you select another one, so RX-9 can stay on while you deploy the arm
## cannon; select it again and press LB to stop it.
## Also owns the actives' HUD (charge bars above the health bar) and stops
## everything when the player dies.

const USE: StringName = &"active_use"
const SELECT: Array[StringName] = [&"active_select_1", &"active_select_2", &"active_select_3"]
const SLOT_ARROWS: Array[String] = ["<", "v", ">"]

signal selected_changed(slot: int)

var player: Player
## The XS-4, if it's one of the installed actives. It can hold up the support
## hand and punch the view from outside its own node.
var switchback: Switchback
var parts: Dictionary[int, ActivePart] = {}
## The slot LB fires (0 = no actives installed).
var selected: int = 0
## The LB press that returned from a Hunter was handled in the physics tick.
var skip_use := false
## Last selected trigger-using hand. Selecting RX-9, a dash, etc. leaves it alone.
var _prefer_left: bool = false
var _recon_layer: CanvasLayer
var hud: AugmentHud
## The body-status screen (View button).
var status: BodyStatus


## "LEFT", "DOWN" or "RIGHT", or the button that picks this slot now ("" for none).
static func pick_name(slot: int) -> String:
	return Glyphs.of(SELECT[slot - 1]).trim_prefix("D-pad ").to_upper() if slot in [1, 2, 3] else ""


## "LB, D-pad down": what picks and what fires this slot now.
static func slot_key(slot: int) -> String:
	return "%s, %s" % [Glyphs.of(USE), Glyphs.of(SELECT[slot - 1])]


func _ready() -> void:
	player = get_parent() as Player
	_build_parts()
	player.died.connect(_on_died)
	status = BodyStatus.new()
	status.player = player
	add_child(status)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--capture-body" in args or (CaptureDirector.is_capturing() and "--capture-only=operative" in args):
		_capture_setup.call_deferred()
	if not CaptureDirector.is_capturing():
		hud = AugmentHud.new()
		hud.augments = self
		add_child(hud)


## Cloud captures of the loadout screen: --capture-body opens it;
## --capture-parts=a,b installs parts first; --capture-preset=N applies a
## preset; --capture-browse=id puts the cursor on that part (its card and
## preview); --capture-jump: RB (go to the fix); --capture-yaw=deg turns the model; --capture-bare: helmet off;
## --capture-zoom: the close-up; --capture-active=id: the Actives row on
## that part; --capture-colors=channel:rrggbb[:finish],...: paint and show
## the Colours page ("part+<id>" for a part's hardware);
## --capture-color-row=N: the sliders open on row N.
## --capture-only=operative uses the preset and parts in game. Optional
## --capture-livery=Ghost (or another family) paints the equipped pieces.
func _capture_setup() -> void:
	var lib: PartLibrary = LoadoutStore.LIBRARY
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-preset="):
			player.apply_loadout(LoadoutStore.presets()[a.get_slice("=", 1).to_int()].copy())
		elif a.begins_with("--capture-parts="):
			var lo: BodyLoadout = player.loadout.copy()
			for id: String in a.get_slice("=", 1).split(","):
				var p: PartData = lib.find(StringName(id))
				if p:
					lo.install(p)
			player.apply_loadout(lo)
	if "--capture-only=operative" in OS.get_cmdline_user_args():
		for a: String in OS.get_cmdline_user_args():
			if a == "--capture-bare":
				player.operative.appearance.helmet_on = false
			elif a.begins_with("--capture-livery="):
				for livery: BodyColors in BodyStatus.LIVERIES:
					if livery.resource_name.nocasecmp_to(a.get_slice("=", 1)) == 0:
						var channels: Array[StringName] = BodyColors.SUIT_CHANNELS.duplicate()
						for part: PartData in player.loadout.parts:
							channels.append(BodyColors.part_key(part.id))
							channels.append(BodyColors.glow_key(part.id))
						player.set_colors(player.colors.with_livery(livery, channels, BodyColors.Scope.OUTFIT))
		return
	status.open()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-browse="):
			var p: PartData = lib.find(StringName(a.get_slice("=", 1)))
			if p:
				status.select_part(p.id)
		elif a.begins_with("--capture-yaw="):
			status.set_yaw(deg_to_rad(a.get_slice("=", 1).to_float()))
		elif a.begins_with("--capture-active="):
			# The cursor on this active.
			status.select_part(StringName(a.get_slice("=", 1)))
		elif a.begins_with("--capture-colors="):
			# channel:rrggbb[:finish],... painted on, then the Colours page.
			for spec: String in a.get_slice("=", 1).split(","):
				var bits: PackedStringArray = spec.split(":")
				var ch: StringName = StringName(bits[0].replace("+", ":"))
				status.working_colors.set_color(ch, Color.html(bits[1]))
				if bits.size() > 2:
					status.working_colors.set_finish(ch, bits[2].to_int())
			status.colors_changed = true
			status.set_page(BodyStatus.Page.COLOURS)
		elif a.begins_with("--capture-color-row="):
			status.color_row = a.get_slice("=", 1).to_int()
			status.editing = true
			status.set_page(BodyStatus.Page.COLOURS)
			status.editing = true
			status._refresh()
		elif a == "--capture-bare":
			status.toggle_helmet()
		elif a == "--capture-zoom":
			status.set_zoom(true)
		elif a == "--capture-jump":
			status.jump_to_fix()


## Suit-wide effects (EMP, death, a refill between waves).
func all_actives() -> Array[ActivePart]:
	var out: Array[ActivePart] = []
	out.append_array(parts.values())
	return out


## The loadout changed (loadout screen): rebuild the active parts. A part
## that stays keeps its charge.
func rebuild() -> void:
	var kept: Dictionary[StringName, float] = {}
	var pressure: int = 0
	var prior: ActivePart = selected_part()
	var previous_id: StringName = prior.data.id if prior else &""
	for p: ActivePart in parts.values():
		p.interrupt()
		kept[p.data.id] = p.charge
		if p is Piledriver:
			pressure = (p as Piledriver).pressure
		remove_child(p)
		p.queue_free()
	parts.clear()
	switchback = null
	selected = 0
	_build_parts()
	for p: ActivePart in parts.values():
		if p is Piledriver:
			(p as Piledriver).pressure = pressure
		if p.data.id == previous_id:
			selected = p.slot
		if kept.has(p.data.id):
			p.charge = minf(kept[p.data.id], p.charge_capacity())
	selected_changed.emit(selected)


func _build_parts() -> void:
	# D-pad slots follow the order the actives were installed in.
	var at: int = 0
	for a: ActivePartData in player.loadout.actives():
		at += 1
		if at > BodyLoadout.MAX_ACTIVES:
			break
		if a.behaviour == null:
			push_warning("Augments: %s has no behaviour script" % a.id)
			continue
		var script: GDScript = a.behaviour as GDScript
		var obj: Object = script.new() if script else null
		var node: ActivePart = obj as ActivePart
		if node == null:
			push_warning("Augments: %s's behaviour isn't an ActivePart" % a.id)
			continue
		node.name = String(a.id)
		node.setup(a, player.body, player)
		add_child(node)
		node.slot = at
		parts[at] = node
		if node is Switchback:
			switchback = node as Switchback
	for slot: int in [1, 2, 3]:
		if parts.has(slot):
			selected = slot
			break
	_refresh_recon()


func _refresh_recon() -> void:
	if _recon_layer:
		_recon_layer.queue_free()
		_recon_layer = null
	var optics: bool = player.body.stat(&"salvage_yield") > 1.0
	if not optics:
		return
	_recon_layer = CanvasLayer.new()
	_recon_layer.layer = 4
	add_child(_recon_layer)
	var overlay: ReconOverlay = ReconOverlay.new()
	overlay.player = player
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_recon_layer.add_child(overlay)


func part(slot: int) -> ActivePart:
	return parts.get(slot)


func selected_part() -> ActivePart:
	return parts.get(selected)


## The part with this id, or null.
func find(id: StringName) -> ActivePart:
	for p: ActivePart in parts.values():
		if p.data.id == id:
			return p
	return null


## Resolve LT and RT independently for the left arm and MW-7.
func owns_trigger(part_node: ActivePart, action: StringName) -> bool:
	var right: Whip = player.hands[&"right"] as Whip if player.hands.has(&"right") else null
	var left: ActivePart = player.hands[&"left"] as ActivePart if player.hands.has(&"left") else null
	if right == null or not right.is_running() or left == null or not left.is_running():
		return true
	if not (left is MeshArm or left is Setae) or (part_node != left and part_node != right):
		return true
	if action == &"aim" and left is MeshArm:
		return part_node == right
	return (part_node == left) == _prefer_left


func _prefer(part_node: ActivePart) -> void:
	if part_node is MeshArm or part_node is Setae:
		_prefer_left = true
	elif part_node is Whip:
		_prefer_left = false


## Makes `slot` the one LB fires. Returns false if nothing is installed there.
func select(slot: int) -> bool:
	if not parts.has(slot):
		return false
	_prefer(parts[slot])
	if slot != selected:
		selected = slot
		Sfx.play_ui(&"wheel_tick", -8.0, 0.02)
		selected_changed.emit(slot)
	if hud:
		hud.flash_selection()
	return true


## LB: toggle the selected part. With a man in the Clinch, it asks the
## Clinch first (the HV-3 vents into him; docs/design.md §5.7c).
func use_selected() -> void:
	var p: ActivePart = selected_part()
	# In the Ravager's hand LB is the way out, whatever the D-pad was on (§8.8l).
	if player.seized_by and requisition():
		p = requisition()
	if p == null:
		return
	if player.clinch and player.clinch.on_lb(p):
		return
	_prefer(p)
	p.toggle()


## The RK-8, if it's one of the installed actives.
func requisition() -> RequisitionKey:
	for part: ActivePart in parts.values():
		if part is RequisitionKey:
			return part as RequisitionKey
	return null


func emp(seconds: float, drain_j: float) -> void:
	if player.dead or player.invulnerable:
		return
	player.body.emp_left = maxf(player.body.emp_left, seconds)
	player.body.power_j = maxf(0.0, player.body.power_j - drain_j)
	for part_node: ActivePart in all_actives():
		part_node.interrupt()


func link_jammed(at: Vector3) -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"mini_jammers"):
		var e := n as Enemy
		if e and e.alive and e.global_position.distance_squared_to(at) < e.config.jammer_range ** 2:
			return true
	return false


func _process(_delta: float) -> void:
	player.body.emp_left = maxf(0.0, player.body.emp_left - TimeControl.real_delta(_delta))
	if not player.input_enabled or player.look_blocked or player.dead or get_tree().paused:
		return
	for i: int in SELECT.size():
		if Input.is_action_just_pressed(SELECT[i]):
			select(i + 1)
	if not skip_use and Input.is_action_just_pressed(USE):
		use_selected()
	skip_use = false


func _on_died() -> void:
	for p: ActivePart in all_actives():
		p.interrupt()
