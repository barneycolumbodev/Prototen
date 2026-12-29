class_name FirstTimeTips
extends Node
## First-time prompts in Survival (docs/design.md §8.11): each tip shows once
## ever, the first time its moment comes up in a run, on the PromptCard in
## the top right, for a few seconds. Nothing pauses. Tips queue, one at a
## time. SurvivalRun owns this node and calls `trigger` at the moments it
## knows about (a drop, a new gun); the node watches the rest itself (the
## director's spawns, the last man, low health).
##
## Pause → Preferences → "Show first-time tips again" brings them all back.

## id → [title, text]. Button names as on the pad by default (Glyphs.say).
const TIPS: Dictionary[StringName, Array] = {
	&"run_start": ["SURVIVAL", "A boss arrives every fifth wave. Clear wave 20 to extract or keep fighting in Endless. Death ends your run."],
	&"mark_one": ["MK I", "RX-9 is built in on D-pad left. Your starter is on {active_select_2}. Upgrade either at the bench or save your Creds."],
	&"last_man": ["LAST HOSTILE", "The last man of a wave is marked on your HUD. Go and get him."],
	&"drop": ["FIELD TERMINAL", "Your first pick is free. Buy another with Creds or press {menu Y} to pin a part for later."],
	&"new_gun": ["NEW GUN", "Tap Y for your last gun. Hold Y for the wheel: the {look} picks a type, {active_select_1} and {active_select_3} scroll."],
	&"new_active": ["NEW ACTIVE", "{active_select_2} and {active_select_3} select your two actives, {active_select_1} the RX-9. Press LB to use the selected part."],
	&"hatchet": ["HATCHET MAN", "He comes in fast from cover. When the arm goes up, slide out of the chop or hit him first with R3."],
	&"dog": ["ATTACK DOGS", "They run straight at you and leap. R3 knocks a dog out of the air."],
	&"flamer": ["FLAMER", "Shoot the can in his hand. It goes up and takes the men near him with it."],
	&"boss": ["BOSS", "Wear him down. When he drops to one knee, walk up to him and press RB."],
	&"whip": ["MONOFILAMENT WHIP", "Tap RT to lash through the centre. Hold RT for repeated sweeps."],
	&"whip_steer": ["FREE STEERING", "Hold LT and move the right stick. Sweep quickly to build momentum."],
	&"whip_angle": ["DIRECTIONAL LASH", "Hold LT. Point the stick to a starting side, then tap RT to lash across the centre."],
	&"whip_curve": ["FOLLOW THROUGH", "Move the stick with LT held as the lash crosses the centre. Try curving the return."],
	&"flamethrower": ["FLAMETHROWER", "Hold RT to pour fire. D-pad up shuts the igniter: soak men and floors first, then hold LT with RT to light it all. Your own fire burns you too."],
	&"ironstave": ["IRONSTAVE", "Hold RT to draw, release to shoot. LT pins read 45, 75 and 105 m from the top. X calls arrows back. D-pad up changes the head."],
	&"low_health": ["HURT", "Get out of sight. Health comes back once you stop taking hits."],
}

var config: TutorialConfig = preload("res://data/ui/tutorial.tres")
var player: Player
var card: PromptCard
## Tips waiting their turn.
var queue: Array[StringName] = []
## The tip on the card now (&"" = none).
var showing: StringName = &""
var _left: float = 0.0
var _gap: float = 0.0
var _director: SurvivalDirector
var _whip: Whip


func _ready() -> void:
	card = PromptCard.new()
	card.name = "TipCard"
	add_child(card)
	EventBus.wave_changed.connect(_on_wave)


## Watches this director's spawns (melee men, flamers, dogs, the boss).
func watch(director: SurvivalDirector) -> void:
	_director = director
	director.spawned.connect(_on_spawned)
	director.dog_spawned.connect(func(_d: AttackDog) -> void: trigger(&"dog"))
	director.boss_arrived.connect(func(_b: Enemy) -> void: trigger(&"boss"))


## A run began: its first two tips come a moment later.
func run_started() -> void:
	_gap = config.run_start_delay
	trigger(&"run_start")
	trigger(&"mark_one")


## Shows tip `id` if it has never been shown (queued behind the one up now).
func trigger(id: StringName) -> void:
	if not TIPS.has(id) or TutorialStore.seen(id) or id == showing or id in queue:
		return
	queue.append(id)


func _on_spawned(e: Enemy) -> void:
	if e.config == null:
		return
	if e.config.flamer:
		trigger(&"flamer")
	elif e.config.melee and e.config.boss == null:
		trigger(&"hatchet")


func _on_wave(wave: int, left: int) -> void:
	if wave > 0 and left == 1:
		trigger(&"last_man")


func _watch_whip() -> void:
	var right: Node = player.hands.get(&"right")
	var whip: Whip = right as Whip
	if not whip or whip.state != ActivePart.State.ACTIVE:
		return
	if _whip != whip:
		_whip = whip
		whip.contacted.connect(_on_wire_contact)
		whip.lash_started.connect(_on_lash)
	trigger(&"whip")


func _on_lash(_direction: Vector2, directional: bool) -> void:
	if directional:
		trigger(&"whip_curve")


func _on_wire_contact(_target: Node, _at: Vector3, manual: bool, _precision: bool) -> void:
	trigger(&"whip_angle" if manual else &"whip_steer")


func _process(delta: float) -> void:
	if player and player.hands.has(&"right"):
		_watch_whip()
	if player and not player.dead and player.health_fraction() < config.low_health:
		trigger(&"low_health")
	if player and player.weapon().data.fuel != null:
		trigger(&"flamethrower")
	if player and player.weapon().data.bow != null:
		trigger(&"ironstave")
	if showing != &"":
		_left -= delta
		if _left <= 0.0:
			showing = &""
			card.dismiss()
			_gap = config.tip_gap
		return
	if _gap > 0.0:
		_gap -= delta
		return
	if not queue.is_empty():
		var id: StringName = queue.pop_front()
		_show(id)


func _show(id: StringName) -> void:
	var t: Array = TIPS[id]
	showing = id
	_left = config.tip_seconds
	TutorialStore.mark(id)
	card.heading = "FIRST TIME"
	card.title = t[0]
	card.body = t[1]
	card.checks = []
	card.hint = ""
	card.progress = -1.0
	card.present()
	card.flash()
	Sfx.play_ui(&"wheel_tick", -6.0, 0.0)
