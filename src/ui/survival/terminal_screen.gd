class_name TerminalScreen
extends CanvasLayer
## Survival 2.0 Between-Wave Field Terminal (Plan 2026 W2.4, W2.5).
## Four-tab dark-glass seaglass/gold upgrade & attrition hub replacing the
## legacy 1-or-2 card DropScreen:
## - Gold BOSS CORE choice banner (Install with Built-In Frame Adapter vs Salvage)
## - Tab 1: REQUISITION (3 targeted cards: Track/Pin/Prereq, Synergy, Wildcard;
##          1st pick FREE, optional 2nd pick for Creds, Reroll, Scrap, Pin)
## - Tab 2: UPGRADE BENCH (Active Mark upgrades, Passive Overclock, Frame
##          Capacity Expansion +2/+8, Track Pivot Order)
## - Tab 3: SURGICAL BAY (Body telemetry, Uninstall & Salvage with active-break
##          warning, free Active D-pad Slot reorder)
## - Tab 4: FIELD SUPPLIES (Full Ammo Resupply, Full Med-Patch, Emergency Armor
##          Plates +50 overshield, Drop Weapon +40c)
## Full controller (LB/RB, D-pad, A/X/Y/Start) + mouse click/hover support.

signal opened
signal deployed
signal extracted
signal state_changed
signal gun_acquired(gun: WeaponData)
signal gun_dropped(gun: WeaponData)
signal active_acquired(offer: RunState.Offer)
signal ammo_resupplied
signal med_patch_used
signal armor_plates_bought

const TAB_NAMES: Array[String] = [
	"1  REQUISITION",
	"2  UPGRADE BENCH",
	"3  SURGICAL BAY",
	"4  FIELD SUPPLIES",
]

var state: RunState
var player: Player
var offers: Array[RunState.Offer] = []
var boss_offer: RunState.Offer = null
var boss_title: String = ""
var boss_resolved: bool = true
var free_pick_used: bool = false
var drop_scrapped: bool = false
var armor_plates_bought_this_wave: bool = false
var active_tab: int = 0
var focus_idx: int = 0

var deciding: bool = false
var _gate: CenterContainer
var _choices: Array[Button] = []
var _root: Control
var _header_panel: PanelContainer
var _title_lbl: Label
var _stats_lbl: Label
var _breakdown_lbl: Label
var _tab_buttons: Array[Button] = []
var _boss_panel: PanelContainer
var _boss_box: VBoxContainer
var _scroll: ScrollContainer
var _content_box: VBoxContainer
var _status_lbl: Label
var _deploy_btn: Button
var _rack_hints: HBoxContainer
var _tab_hints: HBoxContainer
var _open_time: int = 0
var _status_msg: String = ""
var _status_color: Color = RunUi.C_ACCENT
var _confirm_uninstall_id: StringName = &""
var _nav_actions: Array[Callable] = []
var _nav_nodes: Array[Control] = []
## The next rack built is dealt card by card (once per visit).
var _dealing: bool = false
## B was pressed once with the free card untouched.
var _warned_free: bool = false


func _init() -> void:
	layer = 106
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(RunUi.wash(0.90))

	var margin := RunUi.SafeArea.new(36, 20, 18)
	_root.add_child(margin)

	var main_col: VBoxContainer = VBoxContainer.new()
	main_col.add_theme_constant_override("separation", 10)
	margin.add_child(main_col)

	# --- Top Header Bar ---
	_header_panel = PanelContainer.new()
	main_col.add_child(_header_panel)
	var h_col: VBoxContainer = VBoxContainer.new()
	h_col.add_theme_constant_override("separation", 4)
	_header_panel.add_child(h_col)
	var h_top: HBoxContainer = HBoxContainer.new()
	h_col.add_child(h_top)
	_title_lbl = RunUi.label("FIELD TERMINAL", 30, RunUi.C_TEXT)
	_title_lbl.add_theme_font_override("font", RunUi.title_font())
	h_top.add_child(_title_lbl)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_top.add_child(spacer)
	_stats_lbl = RunUi.heading("", 19, RunUi.C_TEXT)
	h_top.add_child(_stats_lbl)
	_breakdown_lbl = RunUi.label("", 16, RunUi.C_GOLD, true)
	h_col.add_child(_breakdown_lbl)

	main_col.add_child(RadioHud.new(true))

	# --- Tab Bar ---
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	main_col.add_child(tab_row)
	tab_row.add_child(RunUi.keycap("LB"))
	for i: int in TAB_NAMES.size():
		var tb: Button = Button.new()
		tb.text = TAB_NAMES[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 34)
		tb.add_theme_font_size_override("font_size", 18)
		var tab_i: int = i
		tb.pressed.connect(func() -> void: switch_tab(tab_i))
		tab_row.add_child(tb)
		_tab_buttons.append(tb)
	tab_row.add_child(RunUi.keycap("RB"))

	# --- Boss Hardware Core Choice Banner (only visible when boss killed) ---
	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	main_col.add_child(_boss_panel)
	_boss_box = VBoxContainer.new()
	_boss_box.add_theme_constant_override("separation", 6)
	_boss_panel.add_child(_boss_box)

	# --- Main Scrollable Content Area ---
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_col.add_child(_scroll)
	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 10)
	_scroll.add_child(_content_box)

	# --- Bottom Footer Bar ---
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	main_col.add_child(foot)
	var foot_left: VBoxContainer = VBoxContainer.new()
	foot_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_left.add_theme_constant_override("separation", 6)
	foot.add_child(foot_left)
	_status_lbl = RunUi.heading("", 17, RunUi.C_ACCENT)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_left.add_child(_status_lbl)
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 17)
	foot_left.add_child(hints)
	RunUi.command(hints, "D-PAD", "Navigate")
	RunUi.command(hints, "A", "Select")
	_rack_hints = HBoxContainer.new()
	_rack_hints.add_theme_constant_override("separation", 17)
	hints.add_child(_rack_hints)
	RunUi.command(_rack_hints, "X", "Reroll")
	RunUi.command(_rack_hints, "Y", "Pin")
	RunUi.command(_rack_hints, "B", "Deploy")
	_tab_hints = HBoxContainer.new()
	hints.add_child(_tab_hints)
	RunUi.command(_tab_hints, "B", "Requisition")
	_deploy_btn = Button.new()
	_deploy_btn.custom_minimum_size = Vector2(260, 44)
	_deploy_btn.add_theme_font_size_override("font_size", 19)
	_deploy_btn.pressed.connect(deploy_next_wave)
	foot.add_child(_deploy_btn)
	_build_gate()


func _build_gate() -> void:
	_gate = CenterContainer.new()
	_gate.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_gate)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", RunUi.box(true, RunUi.C_GOLD))
	_gate.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	col.add_child(RunUi.label("FIELD TERMINAL    /    20 WAVES CLEARED", 16, RunUi.C_ACCENT))
	var title := RunUi.label("VANGUARD DOWN", 38, RunUi.C_GOLD)
	title.add_theme_font_override("font", RunUi.title_font())
	col.add_child(title)
	col.add_child(RunUi.label("Extract to bank your victory, or take his core and face wave 21.", 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	for caption: String in ["EXTRACT   /   VICTORY", "STAY   /   GO ENDLESS"]:
		var b := Button.new()
		b.text = caption
		b.custom_minimum_size = Vector2(305, 68)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(choose_end.bind(_choices.size() == 1))
		row.add_child(b)
		_choices.append(b)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 20)
	col.add_child(keys)
	RunUi.command(keys, "‹  ›", "Choose")
	RunUi.command(keys, "A", "Select")


func _highlight_gate() -> void:
	for i: int in _choices.size():
		RunUi.action(_choices[i], i == focus_idx)


func choose_end(stay: bool) -> void:
	if not visible or not deciding:
		return
	deciding = false
	Sfx.play_menu(&"menu_accept")
	_gate.hide()
	if not stay:
		visible = false
		state.victory = true
		extracted.emit()
		return
	state.endless = true
	_root.show()
	opened.emit()
	focus_idx = 0
	_open_time = TimeControl.now_ms()
	rebuild()


## Opens the Between-Wave Field Terminal and pauses gameplay.
func open_terminal(p_state: RunState, p_player: Player, p_offers: Array[RunState.Offer],
		p_boss_offer: RunState.Offer = null, p_boss_title: String = "") -> void:
	state = p_state
	player = p_player
	offers = p_offers
	boss_offer = p_boss_offer
	boss_title = p_boss_title
	boss_resolved = boss_offer == null and boss_title == ""
	free_pick_used = false
	drop_scrapped = false
	armor_plates_bought_this_wave = false
	active_tab = 0
	focus_idx = 0
	_confirm_uninstall_id = &""
	_status_msg = "FIRST CARD FREE   /   SPEND CREDS ON GEAR OR SUPPLIES"
	_status_color = RunUi.C_ACCENT
	_open_time = TimeControl.now_ms()
	visible = true
	get_tree().paused = true
	_dealing = true
	_warned_free = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	deciding = state.wave == 20 and not state.endless
	_root.visible = not deciding
	_gate.visible = deciding
	RunUi.reveal(_gate if deciding else _root)
	if deciding:
		_highlight_gate()
	else:
		opened.emit()
		rebuild()


func switch_tab(idx: int) -> void:
	active_tab = posmod(idx, TAB_NAMES.size())
	_scroll.scroll_vertical = 0
	RunUi.reveal(_content_box, 0.16)
	focus_idx = 0
	_confirm_uninstall_id = &""
	RunUi.click()
	rebuild()


func _set_status(msg: String, col: Color = RunUi.C_ACCENT) -> void:
	_status_msg = msg
	_status_color = col


func _track_color() -> Color:
	return state.doctrine.badge_color if (state and state.doctrine) else RunUi.C_ACCENT


# ------------------------------------------------------------------ programmatic actions (shared by UI + tests)

func pick_offer(idx: int) -> bool:
	if state == null or idx < 0 or idx >= offers.size():
		return false
	var o: RunState.Offer = offers[idx]
	if o.taken:
		_set_status("ALREADY CLAIMED", RunUi.C_DIM)
		rebuild()
		return false
	state.refresh_offer(o)
	if o.over_capacity_by > 0:
		_set_status("NEEDS %d MORE CAPACITY: EXPAND THE FRAME (TAB 2) OR REMOVE A PART (TAB 3)" % o.over_capacity_by, RunUi.C_WARN)
		rebuild()
		return false
	if o.item.kind() == RunItem.Kind.WEAPON and state.guns.size() >= state.config.max_guns:
		_set_status("WEAPON SLOTS FULL (%d/%d) — DROP A GUN ON TAB 4" % [state.guns.size(), state.config.max_guns], RunUi.C_WARN)
		rebuild()
		return false
	var pay: bool = free_pick_used or drop_scrapped
	if pay and not state.economy.can_afford(o.buy_price):
		_set_status("NEED %d CREDS FOR 2ND CARD (HAVE %d)" % [o.buy_price, state.economy.creds], RunUi.C_WARN)
		rebuild()
		return false
	if not state.can_take_offer(o):
		_set_status("KIT CHANGED — FREE A SLOT IN THE SURGICAL BAY OR PICK ANOTHER CARD", RunUi.C_WARN)
		rebuild()
		return false
	state.take_offer(o, pay)
	if not pay:
		free_pick_used = true
	Sfx.play_menu(&"menu_accept")
	_set_status("ACQUIRED %s%s" % [o.title().to_upper(), ("  ·  −%d CREDS" % o.buy_price) if pay else " (FREE)"], RunUi.C_ACCENT)
	state.refresh_offers(offers)
	if boss_offer:
		state.refresh_offer(boss_offer)
	if o.item.kind() == RunItem.Kind.WEAPON:
		gun_acquired.emit(o.item.item as WeaponData)
	elif o.item.kind() == RunItem.Kind.ACTIVE:
		active_acquired.emit(o)
	state_changed.emit()
	rebuild()
	return true


func pin_offer(idx: int) -> bool:
	if state == null or idx < 0 or idx >= offers.size():
		return false
	var o: RunState.Offer = offers[idx]
	if o.item == null or o.taken:
		return false
	var id: StringName = o.item.id()
	if state.pinned_id == id:
		state.unpin()
		_set_status("WISHLIST PIN CLEARED", RunUi.C_DIM)
	elif state.pin(id):
		_set_status("PINNED %s — SLOT 1 WILL CHAIN PREREQUISITES NEXT WAVE" % o.item.display_name().to_upper(), RunUi.C_GOLD)
	else:
		_set_status("CANNOT PIN %s" % o.item.display_name().to_upper(), RunUi.C_WARN)
	RunUi.click()
	rebuild()
	return true


func reroll() -> bool:
	if state == null:
		return false
	var cost: int = state.reroll_cost()
	if not state.can_reroll():
		_set_status("NEED %d CREDS TO REROLL (HAVE %d)" % [cost, state.economy.creds], RunUi.C_WARN)
		rebuild()
		return false
	var fresh: Array[RunState.Offer] = state.reroll_terminal_offers()
	if fresh.is_empty():
		return false
	offers = fresh
	focus_idx = 0
	Sfx.play_ui(&"wheel_open", -6.0)
	_set_status("REROLLED FOR %d CREDS   /   NEXT ONE COSTS %d" % [cost, state.reroll_cost()], RunUi.C_ACCENT)
	rebuild()
	return true


func scrap_offers() -> bool:
	if state == null or free_pick_used or drop_scrapped:
		return false
	var gain: int = state.scrap_offers()
	drop_scrapped = true
	Sfx.play_menu(&"menu_accept")
	_set_status("SCRAPPED FREE DROP  +%d CREDS" % gain, RunUi.C_GOLD)
	rebuild()
	return true


func take_boss_core() -> bool:
	if state == null or boss_resolved or boss_offer == null:
		return false
	state.refresh_offer(boss_offer)
	if boss_offer.over_capacity_by > 0:
		_set_status("THE CORE NEEDS %d MORE CAPACITY: EXPAND THE FRAME (TAB 2) OR SALVAGE IT" % boss_offer.over_capacity_by, RunUi.C_WARN)
		rebuild()
		return false
	if not state.can_take_offer(boss_offer):
		_set_status("KIT CHANGED — SALVAGE THIS CORE FOR A FREE MARK AND CREDS", RunUi.C_WARN)
		rebuild()
		return false
	state.take_offer(boss_offer, false)
	boss_resolved = true
	Sfx.play_menu(&"menu_accept")
	_set_status("INSTALLED BOSS CORE: %s" % boss_offer.title().to_upper(), RunUi.C_GOLD)
	state.refresh_offers(offers)
	active_acquired.emit(boss_offer)
	state_changed.emit()
	rebuild()
	return true


func salvage_boss_core() -> bool:
	if state == null or boss_resolved:
		return false
	var gain: int = state.salvage_boss_core()
	boss_resolved = true
	Sfx.play_menu(&"menu_accept")
	_set_status("SALVAGED BOSS CORE: +1 FREE MARK TOKEN  +%d CREDS" % gain, RunUi.C_GOLD)
	rebuild()
	return true


func buy_mark_upgrade(id: StringName) -> bool:
	if state == null:
		return false
	var reason: String = state.mark_upgrade_lock_reason(id)
	if reason != "":
		_set_status(reason, RunUi.C_WARN)
		rebuild()
		return false
	if not state.can_upgrade_mark(id):
		var cost: int = state.mark_upgrade_price(id)
		_set_status("NEED %d CREDS FOR MARK UPGRADE" % cost, RunUi.C_WARN)
		rebuild()
		return false
	var used_tok: bool = state.free_mark_tokens > 0
	if not state.upgrade_active_mark(id, true):
		return false
	var m: int = state.mark_of(id)
	var it: RunItem = state.config.item_by_id(id)
	var nm: String = it.display_name().to_upper() if it else String(id).to_upper()
	Sfx.play_menu(&"menu_accept")
	_set_status("UPGRADED %s TO %s%s" % [nm, RunItem.MARK_NAMES[m], " (FREE TOKEN)" if used_tok else ""], RunUi.C_GOLD)
	if m >= RunItem.MAX_MARK:
		EventBus.music_cue.emit(&"mk3")
	state.refresh_offers(offers)
	state_changed.emit()
	rebuild()
	return true


func buy_overclock(id: StringName) -> bool:
	if state == null:
		return false
	if not state.can_overclock(id):
		_set_status("CANNOT OVERCLOCK: NEEDS %d CREDS, ONCE PER PART" % SurvivalEconomy.COST_OVERCLOCK, RunUi.C_WARN)
		rebuild()
		return false
	if not state.overclock_part(id):
		return false
	Sfx.play_menu(&"menu_accept")
	_set_status("OVERCLOCKED %s  ·  −%d CREDS" % [String(id).to_upper(), SurvivalEconomy.COST_OVERCLOCK], RunUi.C_GOLD)
	state.refresh_offers(offers)
	state_changed.emit()
	rebuild()
	return true


func buy_capacity() -> bool:
	if state == null:
		return false
	var cost: int = state.next_capacity_cost()
	if cost <= 0:
		_set_status("FRAME CAPACITY AT MAXIMUM", RunUi.C_DIM)
		rebuild()
		return false
	if not state.expand_capacity():
		_set_status("NEED %d CREDS FOR +2 CAPACITY" % cost, RunUi.C_WARN)
		rebuild()
		return false
	Sfx.play_menu(&"menu_accept")
	_set_status("FRAME EXPANDED: +2 CAPACITY (%d TOTAL)" % state.body().capacity_total(), RunUi.C_GOLD)
	state.refresh_offers(offers)
	if boss_offer:
		state.refresh_offer(boss_offer)
	state_changed.emit()
	rebuild()
	return true


func buy_track_pivot(doc: Doctrine) -> bool:
	if state == null or doc == null:
		return false
	if state.wave < 4:
		_set_status("TRACK PIVOT UNLOCKS AT WAVE 4", RunUi.C_WARN)
		rebuild()
		return false
	if not state.pivot_track(doc):
		_set_status("NEED %d CREDS TO PIVOT TRACK" % SurvivalEconomy.COST_TRACK_PIVOT, RunUi.C_WARN)
		rebuild()
		return false
	Sfx.play_menu(&"menu_accept")
	_set_status("REQUISITION TRACK PIVOTED → %s" % doc.display_name.to_upper(), doc.badge_color)
	rebuild()
	return true


func surgical_uninstall(id: StringName, force_confirm: bool = false) -> bool:
	if state == null:
		return false
	var broken: PackedStringArray = state.uninstall_breaks_actives(id)
	if not broken.is_empty() and not force_confirm and _confirm_uninstall_id != id:
		_confirm_uninstall_id = id
		_set_status("WARNING: REMOVING THIS KNOCKS %s OFFLINE. PRESS AGAIN TO CONFIRM" % ", ".join(broken), RunUi.C_WARN)
		rebuild()
		return false
	_confirm_uninstall_id = &""
	var refund: int = state.uninstall_part(id)
	if refund < 0:
		_set_status("CANNOT UNINSTALL FIXED SUIT HARDWARE", RunUi.C_WARN)
		rebuild()
		return false
	Sfx.play_menu(&"menu_back")
	_set_status("UNINSTALLED PART  +%d CREDS" % refund, RunUi.C_GOLD)
	state.refresh_offers(offers)
	if boss_offer:
		state.refresh_offer(boss_offer)
	state_changed.emit()
	rebuild()
	return true


## Taking something off asks first: the first A only lights Confirm.
func _uninstall_pressed(part: PartData) -> void:
	if _confirm_uninstall_id == part.id or not state.uninstall_breaks_actives(part.id).is_empty():
		surgical_uninstall(part.id)
	else:
		_ask(part.id, part.display_name)


func _drop_pressed(idx: int) -> void:
	var id := StringName("gun:%d" % idx)
	if _confirm_uninstall_id == id or state.guns.size() <= 1:
		_confirm_uninstall_id = &""
		drop_weapon_at(idx)
	else:
		_ask(id, state.guns[idx].display_name)


func _ask(id: StringName, what: String) -> void:
	_confirm_uninstall_id = id
	RunUi.click()
	_set_status(Glyphs.hint("{A} AGAIN REMOVES %s" % what.to_upper()), RunUi.C_WARN)
	rebuild()


func surgical_reorder(id: StringName) -> int:
	if state == null:
		return 0
	var slot: int = state.reorder_active_slot(id)
	RunUi.click()
	_set_status("MOVED ACTIVE TO %s (FREE)" % Augments.pick_name(slot), RunUi.C_ACCENT)
	state_changed.emit()
	rebuild()
	return slot


func buy_ammo() -> bool:
	if state == null:
		return false
	if player != null and player.weapon() != null and player.weapon().total_ammo_fraction() >= 0.999:
		_set_status("AMMO ALREADY FULL", RunUi.C_DIM)
		rebuild()
		return false
	if not state.economy.spend(SurvivalEconomy.COST_AMMO_RESUPPLY):
		_set_status("NEED %d CREDS FOR AMMO RESUPPLY" % SurvivalEconomy.COST_AMMO_RESUPPLY, RunUi.C_WARN)
		rebuild()
		return false
	Sfx.play_menu(&"menu_accept")
	_set_status("FULL AMMO RESUPPLY DELIVERED  ·  −%d CREDS" % SurvivalEconomy.COST_AMMO_RESUPPLY, RunUi.C_ACCENT)
	ammo_resupplied.emit()
	rebuild()
	return true


func buy_med_patch() -> bool:
	if state == null or player == null:
		return false
	if player.health >= player.max_health() - 0.5:
		_set_status("OPERATIVE HEALTH ALREADY FULL", RunUi.C_DIM)
		rebuild()
		return false
	if not state.economy.spend(SurvivalEconomy.COST_MED_PATCH):
		_set_status("NEED %d CREDS FOR MED-PATCH" % SurvivalEconomy.COST_MED_PATCH, RunUi.C_WARN)
		rebuild()
		return false
	player.health = player.max_health()
	Sfx.play_menu(&"menu_accept")
	_set_status("MED-PATCH APPLIED: HEALTH 100%%  ·  −%d CREDS" % SurvivalEconomy.COST_MED_PATCH, RunUi.C_ACCENT)
	med_patch_used.emit()
	rebuild()
	return true


func buy_armor_plates() -> bool:
	if state == null or armor_plates_bought_this_wave:
		return false
	if not state.economy.spend(SurvivalEconomy.COST_ARMOR_PLATES):
		_set_status("NEED %d CREDS FOR EMERGENCY ARMOR PLATES" % SurvivalEconomy.COST_ARMOR_PLATES, RunUi.C_WARN)
		rebuild()
		return false
	armor_plates_bought_this_wave = true
	state.pending_overshield = 50.0
	if player:
		player.set_overshield(50.0)
	Sfx.play_menu(&"menu_accept")
	_set_status("EMERGENCY ARMOR PLATES FITTED: +50 OVERSHIELD  ·  −%d CREDS" % SurvivalEconomy.COST_ARMOR_PLATES, RunUi.C_GOLD)
	armor_plates_bought.emit()
	rebuild()
	return true


func drop_weapon_at(idx: int) -> bool:
	if state == null or idx < 0 or idx >= state.guns.size():
		return false
	if state.guns.size() <= 1:
		_set_status("CANNOT DROP YOUR LAST WEAPON", RunUi.C_WARN)
		rebuild()
		return false
	var g: WeaponData = state.guns[idx]
	var gain: int = state.drop_weapon(g)
	if gain < 0:
		return false
	Sfx.play_menu(&"menu_back")
	_set_status("DROPPED %s  +%d CREDS" % [g.display_name.to_upper(), gain], RunUi.C_GOLD)
	gun_dropped.emit(g)
	state_changed.emit()
	rebuild()
	return true


## B: from the other tabs back to the first, from the first out to the next
## wave. A free card still on the rack asks for a second press.
func back() -> void:
	if active_tab != 0:
		switch_tab(0)
	elif not free_pick_used and not drop_scrapped and not offers.is_empty() and not _warned_free:
		_warned_free = true
		_set_status(Glyphs.hint("YOUR FREE CARD IS STILL HERE   /   {B} AGAIN LEAVES IT"), RunUi.C_WARN)
		RunUi.click()
		rebuild()
	else:
		deploy_next_wave()


func deploy_next_wave() -> void:
	if not visible or deciding:
		return
	visible = false
	get_tree().paused = false
	if not CaptureDirector.is_capturing() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play_menu(&"menu_accept")
	deployed.emit()


# ------------------------------------------------------------------ UI rendering

func rebuild() -> void:
	if state == null or _content_box == null:
		return
	var accent: Color = _track_color()
	var m: BodyModel = state.body()
	var hp_now: int = roundi(player.health) if player else roundi(m.stat(&"max_health"))
	var hp_max: int = roundi(player.max_health()) if player else roundi(m.stat(&"max_health"))
	var shield_txt: String = "  +%d SHIELD" % roundi(state.pending_overshield) if state.pending_overshield > 0.0 else ""

	var header := _compact_box(false, accent, 10)
	header.set_border_width_all(0)
	header.border_color = accent
	header.border_width_left = 4
	header.content_margin_left = 17
	header.content_margin_right = 17
	_header_panel.add_theme_stylebox_override("panel", header)
	_title_lbl.text = "WAVE %d CLEARED" % maxi(state.wave, 1)
	_title_lbl.add_theme_color_override("font_color", RunUi.C_GOLD if not boss_resolved else accent)
	_stats_lbl.text = "%d CREDS     /     CAPACITY  %d / %d     /     HEALTH  %d / %d%s     /     %s" % [
		state.economy.creds, m.capacity_used, m.capacity_total(), hp_now, hp_max, shield_txt, state.doctrine.display_name.to_upper()
	]
	var bd: SurvivalEconomy.WaveBreakdown = state.economy.last_breakdown
	if bd and bd.summary != "":
		_breakdown_lbl.text = "SALVAGE +%d CREDS   /   %s" % [bd.total, bd.summary]
		_breakdown_lbl.visible = true
	else:
		_breakdown_lbl.visible = false

	# Tabs
	for i: int in _tab_buttons.size():
		var lit: bool = i == active_tab
		var lbl: String = TAB_NAMES[i]
		if i == 1 and state.free_mark_tokens > 0:
			lbl += "  /  %d TOKEN" % state.free_mark_tokens
		_tab_buttons[i].text = lbl
		RunUi.action(_tab_buttons[i], lit, RunUi.C_FOCUS, 7)
		_tab_buttons[i].focus_mode = Control.FOCUS_NONE

	# Boss Core Banner
	_clear_children(_boss_box)
	_boss_panel.visible = not boss_resolved

	# Content
	_clear_children(_content_box)
	_nav_actions.clear()
	_nav_nodes.clear()
	match active_tab:
		0:
			_build_requisition_tab(accent)
		1:
			_build_upgrade_bench_tab(accent)
		2:
			_build_surgical_bay_tab(accent, m)
		3:
			_build_supplies_tab(accent)

	# Keep card indices stable for Y to pin. Up from the first card
	# wraps to the core actions above the rack.
	if not boss_resolved:
		_boss_panel.add_theme_stylebox_override("panel", _compact_box(true, RunUi.C_GOLD, 12))
		_build_boss_banner()

	# Footer
	_rack_hints.visible = active_tab == 0
	_tab_hints.visible = active_tab != 0
	if _status_lbl.text != _status_msg:
		RunUi.reveal(_status_lbl)
	_status_lbl.text = _status_msg
	_status_lbl.add_theme_color_override("font_color", _status_color)
	_deploy_btn.text = "START    /    DEPLOY WAVE %d" % (state.wave + 1)
	_style_button(_deploy_btn, true, RunUi.C_ACCENT)

	focus_idx = clampi(focus_idx, 0, maxi(_nav_nodes.size() - 1, 0))
	_highlight_focus(accent)


func _build_boss_banner() -> void:
	var heading: String = "BOSS HARDWARE CORE   /   %s" % (boss_title if boss_title != "" else "BOSS ELIMINATED")
	_boss_box.add_child(RunUi.heading(heading, 19, RunUi.C_GOLD))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_boss_box.add_child(row)
	if boss_offer != null:
		state.refresh_offer(boss_offer)
		var b1: Button = Button.new()
		b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b1.custom_minimum_size = Vector2(0, 46)
		b1.add_theme_font_size_override("font_size", 16)
		var note: String = ""
		if boss_offer.over_capacity_by > 0:
			note = "  [NEEDS %d MORE CAPACITY]" % boss_offer.over_capacity_by
		elif boss_offer.adapter_bypass:
			note = "  [ADAPTED]"
		elif boss_offer.upgrade:
			note = "  [FREE MARK UPGRADE]"
		for p: PartData in boss_offer.replaces:
			if p.is_active():
				note += "  [REPLACES %s]" % (p as ActivePartData).short_name
		b1.text = "INSTALL: %s%s" % [boss_offer.title().to_upper(), note]
		b1.pressed.connect(take_boss_core)
		_style_button(b1, true, RunUi.C_GOLD if boss_offer.over_capacity_by == 0 else RunUi.C_WARN)
		row.add_child(b1)
		_register_nav(b1, take_boss_core)
	var b2: Button = Button.new()
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.custom_minimum_size = Vector2(0, 46)
	b2.add_theme_font_size_override("font_size", 16)
	b2.text = "SALVAGE CORE:  +1 FREE MARK TOKEN  +  %d CREDS" % SurvivalEconomy.BOSS_SALVAGE_CREDS
	b2.pressed.connect(salvage_boss_core)
	_style_button(b2, false, RunUi.C_GOLD)
	row.add_child(b2)
	_register_nav(b2, salvage_boss_core)


func _build_requisition_tab(accent: Color) -> void:
	var rack: HBoxContainer = HBoxContainer.new()
	rack.add_theme_constant_override("separation", 14)
	rack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_child(rack)

	for i: int in offers.size():
		state.refresh_offer(offers[i])
		var card := _offer_card(i, _slot_color(offers[i].slot_tag, accent))
		rack.add_child(card)
		if _dealing:
			_deal(card, i)
		_register_nav(card, pick_offer.bind(i))
	_dealing = false

	# Bottom Requisition action strip
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	_content_box.add_child(bar)

	var reroll_b: Button = Button.new()
	reroll_b.custom_minimum_size = Vector2(210, 36)
	reroll_b.add_theme_font_size_override("font_size", 16)
	reroll_b.text = Glyphs.hint("REROLL RACK [{X}]  ·  %d CREDS" % state.reroll_cost())
	reroll_b.pressed.connect(reroll)
	_style_button(reroll_b, false, RunUi.C_ACCENT if state.can_reroll() else RunUi.C_DIM)
	bar.add_child(reroll_b)

	var scrap_b: Button = Button.new()
	scrap_b.custom_minimum_size = Vector2(230, 36)
	scrap_b.add_theme_font_size_override("font_size", 16)
	var scrap_val: int = state.economy.scrap_offers_value(state.wave)
	scrap_b.text = "SCRAP FREE DROP  ·  +%d CREDS" % scrap_val
	scrap_b.disabled = free_pick_used or drop_scrapped
	scrap_b.pressed.connect(scrap_offers)
	_style_button(scrap_b, false, RunUi.C_GOLD if not scrap_b.disabled else RunUi.C_DIM)
	bar.add_child(scrap_b)
	if not scrap_b.disabled:
		_register_nav(scrap_b, scrap_offers)

	if state.pinned_id != &"":
		var pit: RunItem = state.config.item_by_id(state.pinned_id)
		var p_name: String = pit.display_name().to_upper() if pit else String(state.pinned_id).to_upper()
		bar.add_child(RunUi.label("PINNED   /   %s" % p_name, 16, RunUi.C_GOLD))


## Each card slides in after the one before it, once per visit.
func _deal(card: Control, i: int) -> void:
	card.modulate.a = 0.0
	var t := card.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_interval(0.12 + 0.13 * i)
	t.tween_callback(func() -> void:
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.92, 0.92)
		RunUi.tick())
	t.tween_property(card, "modulate:a", 1.0, 0.16)
	t.parallel().tween_property(card, "scale", Vector2.ONE, 0.24)


func _offer_card(i: int, tint: Color) -> PanelContainer:
	var o: RunState.Offer = offers[i]
	var ink: Color = RunUi.C_DIM if o.taken else RunUi.C_TEXT
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 310)
	card.add_theme_stylebox_override("panel", _compact_box(false, tint, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var kind := RunUi.heading("%s  ·  %s" % [o.slot_badge(), o.kind_label()] if o.slot_badge() != "" else o.kind_label(), 17, tint)
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kind)
	var paid: bool = free_pick_used or drop_scrapped
	top.add_child(RunUi.heading("CLAIMED" if o.taken else (RunUi.creds(o.buy_price) if paid else "FREE"), 17, RunUi.C_GOLD if paid else RunUi.C_ACCENT))

	var title := RunUi.heading(o.title(), 25, ink)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var facts: String = RunUi.tags_text(o.item.tags)
	var part := o.item.item as PartData
	if part and not o.upgrade:
		facts = "CAPACITY %d  ·  %s" % [part.capacity, facts]
	v.add_child(RunUi.label(facts, 16, RunUi.C_DIM, true))

	var gun := o.item.item as WeaponData
	if gun and gun.icon:
		var icon := TextureRect.new()
		icon.texture = gun.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y = 62
		icon.modulate = RunUi.C_DIM if o.taken else tint
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(icon)
	elif o.item.kind() == RunItem.Kind.ACTIVE and not o.taken and ActivePreview.has(o.item.id()):
		var film := ActivePreview.new(o.item.id())
		film.custom_minimum_size.y = 150
		v.add_child(film)

	if not o.taken:
		_compare(v, o)
	var words: String = Glyphs.say(o.item.description())
	if o.item.kind() == RunItem.Kind.ACTIVE and o.upgrade:
		words = RunUi.mark_changes(o.item, o.mark - 1, o.mark)
	var about := RunUi.label(words, 16, ink, true)
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about.clip_text = true
	about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(about)

	if not o.taken:
		if o.prereq_for != "":
			v.add_child(RunUi.label("Gets you to: %s" % o.prereq_for, 16, RunUi.C_ACCENT, true))
		if o.over_capacity_by > 0:
			v.add_child(RunUi.label("Needs %d more capacity: expand the frame or remove a part." % o.over_capacity_by, 16, RunUi.C_WARN, true))
		if o.offline != "":
			v.add_child(RunUi.label(Glyphs.hint("Offline now: %s  ({Y} pins what it needs)" % o.offline), 16, RunUi.C_WARN, true))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var take := Button.new()
	take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	take.custom_minimum_size = Vector2(0, 38)
	take.add_theme_font_size_override("font_size", 16)
	if o.taken:
		take.text = "CLAIMED"
	elif o.over_capacity_by > 0:
		take.text = "OVER CAPACITY"
	elif not state.can_take_offer(o):
		take.text = "KIT CONFLICT"
	else:
		take.text = "BUY  ·  %s" % RunUi.creds(o.buy_price) if paid else "TAKE  ·  FREE"
	take.disabled = o.taken or (o.over_capacity_by <= 0 and not state.can_take_offer(o))
	take.pressed.connect(pick_offer.bind(i))
	_style_button(take, false, tint)
	row.add_child(take)
	var pinned: bool = state.pinned_id == o.item.id()
	var pin := Button.new()
	pin.custom_minimum_size = Vector2(92, 38)
	pin.add_theme_font_size_override("font_size", 16)
	pin.text = "PINNED" if pinned else Glyphs.hint("PIN [{Y}]")
	pin.disabled = o.taken
	pin.pressed.connect(pin_offer.bind(i))
	_style_button(pin, pinned, RunUi.C_GOLD)
	row.add_child(pin)
	return card


## What taking it changes: better in green, worse in orange, with a sign so
## colour isn't the only cue.
func _compare(v: VBoxContainer, o: RunState.Offer) -> void:
	if o.upgrade:
		return
	var c := ItemCompare.of(state, o, player.weapon().data if player and player.weapon() else null)
	var heading: String = ""
	if o.item.kind() == RunItem.Kind.WEAPON:
		heading = "NEXT TO YOUR %s" % c.against
	elif not o.replaces.is_empty():
		heading = "REPLACES YOUR %s" % c.against
	elif not c.lines.is_empty():
		heading = "ON YOUR BODY"
	if heading == "" or (o.item.kind() == RunItem.Kind.WEAPON and c.lines.is_empty()):
		return
	v.add_child(RunUi.heading(heading, 16, RunUi.C_DIM))
	for line: ItemCompare.Line in c.lines:
		v.add_child(RunUi.label("%s  %s" % ["+" if line.good else "−", line.text], 16, RunUi.C_ACCENT if line.good else RunUi.C_WARN))
	var gap := Control.new()
	gap.custom_minimum_size.y = 3
	v.add_child(gap)


func _build_upgrade_bench_tab(accent: Color) -> void:
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_content_box.add_child(cols)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)

	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)

	# --- Active Mark Upgrades ---
	left.add_child(RunUi.heading("ACTIVE MARK UPGRADES", 18, RunUi.C_GOLD))
	var acts: Array[ActivePartData] = state.loadout.actives()
	for a: ActivePartData in acts:
		var id: StringName = a.id
		var cur_m: int = state.mark_of(id)
		var it: RunItem = state.config.item_by_id(id)
		var pc: PanelContainer = PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _compact_box(false, RunUi.C_GOLD, 10))
		left.add_child(pc)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		pc.add_child(vb)
		var row: HBoxContainer = HBoxContainer.new()
		vb.add_child(row)
		var slot_s: String = Augments.pick_name(state.loadout.slot_of(id))
		row.add_child(RunUi.heading("%s  ·  %s" % [slot_s, a.display_name], 17))
		var sp: Control = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(180, 30)
		btn.add_theme_font_size_override("font_size", 16)
		var lock: String = state.mark_upgrade_lock_reason(id)
		if cur_m >= RunItem.MAX_MARK:
			btn.text = "MAX (Mk III)"
			btn.disabled = true
		elif lock != "":
			btn.text = lock
			btn.disabled = true
		elif state.free_mark_tokens > 0:
			btn.text = "UPGRADE %s (FREE TOKEN)" % RunItem.MARK_NAMES[cur_m + 1]
		else:
			btn.text = "UPGRADE %s  ·  %d CREDS" % [RunItem.MARK_NAMES[cur_m + 1], state.mark_upgrade_price(id)]
		btn.pressed.connect(func() -> void: buy_mark_upgrade(id))
		_style_button(btn, state.can_upgrade_mark(id), RunUi.C_GOLD)
		row.add_child(btn)
		if it and cur_m < RunItem.MAX_MARK:
			var diff: String = RunUi.mark_changes(it, cur_m, cur_m + 1).replace("\n", "  ·  ")
			vb.add_child(RunUi.label(diff, 16, RunUi.C_ACCENT, true))
		_register_nav(pc, func() -> void: buy_mark_upgrade(id))

	# --- Frame Capacity Expansion ---
	left.add_child(RunUi.heading("FRAME CAPACITY EXPANSION", 18, accent))
	var cap_pc: PanelContainer = PanelContainer.new()
	cap_pc.add_theme_stylebox_override("panel", _compact_box(false, accent, 10))
	left.add_child(cap_pc)
	var cap_row: HBoxContainer = HBoxContainer.new()
	cap_pc.add_child(cap_row)
	var cap_info: VBoxContainer = VBoxContainer.new()
	cap_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_row.add_child(cap_info)
	var cur_cap: int = state.body().capacity_total()
	cap_info.add_child(RunUi.label("Permanent +2 Capacity  (%d / %d bought · Now %d)" % [
		state.capacity_expansions, SurvivalEconomy.CAPACITY_COSTS.size(), cur_cap
	], 16, Color.WHITE))
	cap_info.add_child(RunUi.label("Fit more hardware by raising capacity to a maximum of 24.", 16, RunUi.C_DIM, true))
	var cap_btn: Button = Button.new()
	cap_btn.custom_minimum_size = Vector2(170, 34)
	cap_btn.add_theme_font_size_override("font_size", 16)
	var cap_cost: int = state.next_capacity_cost()
	if cap_cost <= 0:
		cap_btn.text = "MAXED (+8)"
		cap_btn.disabled = true
	else:
		cap_btn.text = "EXPAND +2  ·  %d CREDS" % cap_cost
	cap_btn.pressed.connect(buy_capacity)
	_style_button(cap_btn, state.can_expand_capacity(), accent)
	cap_row.add_child(cap_btn)
	_register_nav(cap_pc, buy_capacity)

	# --- Passive Overclock ---
	right.add_child(RunUi.heading("PASSIVE OVERCLOCK   /   +20% STATS, -25% MASS AND HEAT", 17, accent))
	var passives_found: int = 0
	for p: PartData in state.loadout.parts:
		if p == null or p.fixed or p.is_active():
			continue
		passives_found += 1
		var pid: StringName = p.id
		var is_oc: bool = state.overclocked_parts.has(pid)
		var pc2: PanelContainer = PanelContainer.new()
		pc2.add_theme_stylebox_override("panel", _compact_box(false, accent, 8))
		right.add_child(pc2)
		var r2: HBoxContainer = HBoxContainer.new()
		pc2.add_child(r2)
		r2.add_child(RunUi.label("%s  (%.1f kg)" % [p.display_name, p.mass_kg], 16, RunUi.C_GOLD if is_oc else Color.WHITE))
		var sp2: Control = Control.new()
		sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(sp2)
		var ob: Button = Button.new()
		ob.custom_minimum_size = Vector2(150, 28)
		ob.add_theme_font_size_override("font_size", 16)
		ob.text = "OVERCLOCKED" if is_oc else "OVERCLOCK  ·  %d CREDS" % SurvivalEconomy.COST_OVERCLOCK
		ob.disabled = is_oc
		ob.pressed.connect(func() -> void: buy_overclock(pid))
		_style_button(ob, state.can_overclock(pid), RunUi.C_GOLD)
		r2.add_child(ob)
		_register_nav(pc2, func() -> void: buy_overclock(pid))
	if passives_found == 0:
		right.add_child(RunUi.label("No non-fixed passives installed.", 16, RunUi.C_DIM))

	# --- Track Pivot Order ---
	right.add_child(RunUi.heading("CHANGE TRACK   /   %d CREDS   /   WAVE 4+" % SurvivalEconomy.COST_TRACK_PIVOT, 17, RunUi.C_DIM))
	var pivot_row: HBoxContainer = HBoxContainer.new()
	pivot_row.add_theme_constant_override("separation", 6)
	right.add_child(pivot_row)
	for d: Doctrine in state.config.doctrines:
		var doc: Doctrine = d
		var pb: Button = Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 30)
		pb.add_theme_font_size_override("font_size", 16)
		pb.text = doc.display_name.to_upper()
		var is_cur: bool = doc == state.doctrine
		pb.disabled = is_cur or state.wave < 4
		pb.pressed.connect(func() -> void: buy_track_pivot(doc))
		_style_button(pb, is_cur, doc.badge_color)
		pivot_row.add_child(pb)
		if not pb.disabled:
			_register_nav(pb, func() -> void: buy_track_pivot(doc))


func _build_surgical_bay_tab(accent: Color, m: BodyModel) -> void:
	var tel: PanelContainer = PanelContainer.new()
	tel.add_theme_stylebox_override("panel", _compact_box(false, accent, 10))
	_content_box.add_child(tel)
	var net_p: float = m.stat(&"power_supply_w") - m.power_draw_w
	var net_h: float = m.stat(&"heat_dissipation_w") - m.heat_w
	tel.add_child(RunUi.label(
		"BODY   ·   MASS %.1f kg   ·   POWER %.0f / %.0f W (%+.0f W)   ·   COOLING %.0f W (HEAT %.0f W, NET %+.0f W)   ·   CAPACITY %d / %d" % [
			m.mass_kg, m.power_draw_w, m.stat(&"power_supply_w"), net_p,
			m.stat(&"heat_dissipation_w"), m.heat_w, net_h, m.capacity_used, m.capacity_total()
		], 16, RunUi.C_TEXT, true))

	_content_box.add_child(RunUi.heading("ACTIVES   /   MOVE THEM BETWEEN SLOTS FREE", 18, RunUi.C_GOLD))
	for a: ActivePartData in state.loadout.actives():
		var aid: StringName = a.id
		var pc: PanelContainer = PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _compact_box(false, RunUi.C_GOLD, 8))
		_content_box.add_child(pc)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		pc.add_child(row)
		var slot_s: String = Augments.pick_name(state.loadout.slot_of(aid))
		var status_s: String = "ONLINE" if m.is_online(aid) else "OFFLINE: %s" % m.offline.get(aid, "")
		row.add_child(RunUi.label("[%s]  %s  (%s)" % [slot_s, a.display_name, status_s], 16, Color.WHITE if m.is_online(aid) else RunUi.C_WARN))
		var sp: Control = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
		if a.fixed:
			row.add_child(RunUi.label("BUILT IN  ·  NO CAPACITY  ·  UPGRADED AT THE BENCH", 16, RunUi.C_GOLD))
			continue
		var rb: Button = Button.new()
		rb.custom_minimum_size = Vector2(150, 28)
		rb.add_theme_font_size_override("font_size", 16)
		rb.text = "MOVE TO OTHER SLOT"
		rb.disabled = state.loadout.actives().size() < 3
		rb.pressed.connect(func() -> void: surgical_reorder(aid))
		_style_button(rb, false, RunUi.C_ACCENT)
		row.add_child(rb)
		var ub: Button = Button.new()
		ub.custom_minimum_size = Vector2(140, 28)
		ub.add_theme_font_size_override("font_size", 16)
		ub.text = "%s  ·  +%d CREDS" % ["CONFIRM" if _confirm_uninstall_id == aid else "UNINSTALL", state.uninstall_refund_for(aid)]
		ub.pressed.connect(_uninstall_pressed.bind(a))
		_style_button(ub, _confirm_uninstall_id == aid, RunUi.C_WARN)
		row.add_child(ub)
		if not rb.disabled:
			_register_nav(rb, func() -> void: surgical_reorder(aid))
		_register_nav(ub, _uninstall_pressed.bind(a))

	_content_box.add_child(RunUi.heading("INSTALLED HARDWARE BY LOCATION", 18, accent))
	for p: PartData in state.loadout.parts:
		if p == null or p.is_active():
			continue
		var pid: StringName = p.id
		var pc2: PanelContainer = PanelContainer.new()
		pc2.add_theme_stylebox_override("panel", _compact_box(false, accent, 8))
		_content_box.add_child(pc2)
		var r2: HBoxContainer = HBoxContainer.new()
		r2.add_theme_constant_override("separation", 10)
		pc2.add_child(r2)
		var loc_name: String = PartData.location_name(p.location).to_upper()
		r2.add_child(RunUi.label("[%s]  %s  ·  CAPACITY %d  ·  %.1f kg" % [loc_name, p.display_name, p.capacity, p.mass_kg], 16, Color.WHITE))
		var sp2: Control = Control.new()
		sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(sp2)
		if p.fixed:
			r2.add_child(RunUi.label("FIXED SUIT", 16, RunUi.C_DIM))
		else:
			var breaks: PackedStringArray = state.uninstall_breaks_actives(pid)
			if not breaks.is_empty():
				r2.add_child(RunUi.label("DISABLES %s" % ", ".join(breaks), 16, RunUi.C_WARN))
			var ub2: Button = Button.new()
			ub2.custom_minimum_size = Vector2(165, 28)
			ub2.add_theme_font_size_override("font_size", 16)
			var refund: int = state.uninstall_refund_for(pid)
			ub2.text = "%s  ·  +%d CREDS" % ["CONFIRM" if _confirm_uninstall_id == pid else "UNINSTALL", refund]
			ub2.pressed.connect(_uninstall_pressed.bind(p))
			_style_button(ub2, _confirm_uninstall_id == pid, RunUi.C_WARN)
			r2.add_child(ub2)
			_register_nav(pc2, _uninstall_pressed.bind(p))


func _build_supplies_tab(accent: Color) -> void:
	var ammo_frac: float = player.weapon().total_ammo_fraction() if (player and player.weapon()) else 1.0
	var ammo_pct: int = roundi(ammo_frac * 100.0)
	var ammo_full: bool = player != null and player.weapon() != null and ammo_frac >= 0.999
	_add_supply_row(
		"FULL AMMO RESUPPLY",
		"All carried weapons are full." if ammo_full else "Refills loaded magazine and finite reserve on all carried weapons. (Current total ammo: %d%%)" % ammo_pct,
		"FULL AMMO" if ammo_full else "BUY  ·  %d CREDS" % SurvivalEconomy.COST_AMMO_RESUPPLY,
		not ammo_full and state.economy.can_afford(SurvivalEconomy.COST_AMMO_RESUPPLY),
		accent,
		buy_ammo
	)

	var hp_full: bool = player != null and player.health >= player.max_health() - 0.5
	var hp_txt: String = "Health is full." if hp_full else "Health from %d to %d." % [
		roundi(player.health) if player else 200, roundi(player.max_health()) if player else 200
	]
	_add_supply_row(
		"FULL MED-PATCH",
		hp_txt,
		"FULL HEALTH" if hp_full else "BUY  ·  %d CREDS" % SurvivalEconomy.COST_MED_PATCH,
		not hp_full and state.economy.can_afford(SurvivalEconomy.COST_MED_PATCH),
		accent,
		buy_med_patch
	)

	_add_supply_row(
		"EMERGENCY ARMOR PLATES",
		"Grants +50 temporary overshield for Wave %d (absorbs incoming damage before health)." % (state.wave + 1),
		"EQUIPPED (+50)" if armor_plates_bought_this_wave else "BUY  ·  %d CREDS" % SurvivalEconomy.COST_ARMOR_PLATES,
		not armor_plates_bought_this_wave and state.economy.can_afford(SurvivalEconomy.COST_ARMOR_PLATES),
		RunUi.C_GOLD,
		buy_armor_plates
	)

	_content_box.add_child(RunUi.heading("CARRIED WEAPONS (%d / %d  ·  DROP FOR +%d CREDS)" % [
		state.guns.size(), state.config.max_guns, SurvivalEconomy.REFUND_DROP_WEAPON
	], 18, RunUi.C_DIM))
	for i: int in state.guns.size():
		var g: WeaponData = state.guns[i]
		var idx: int = i
		var pc: PanelContainer = PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _compact_box(false, accent, 8))
		_content_box.add_child(pc)
		var r: HBoxContainer = HBoxContainer.new()
		pc.add_child(r)
		var ammo_note: String = ""
		if player and player.weapon() and i < player.weapon().slots.size():
			var sl: PlayerWeapon.Slot = player.weapon().slots[i]
			ammo_note = "  ·  %d / %d" % [sl.mechanism.loaded(), sl.mechanism.reserve]
		r.add_child(RunUi.label("%s%s" % [g.display_name, ammo_note], 16, Color.WHITE))
		var sp: Control = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(sp)
		var db: Button = Button.new()
		db.custom_minimum_size = Vector2(150, 28)
		db.add_theme_font_size_override("font_size", 16)
		var asked: bool = _confirm_uninstall_id == StringName("gun:%d" % idx)
		db.text = "LAST GUN" if state.guns.size() <= 1 else "%s  ·  +%d CREDS" % ["CONFIRM" if asked else "DROP", SurvivalEconomy.REFUND_DROP_WEAPON]
		db.disabled = state.guns.size() <= 1
		db.pressed.connect(_drop_pressed.bind(idx))
		_style_button(db, asked, RunUi.C_WARN if not db.disabled else RunUi.C_DIM)
		r.add_child(db)
		if state.guns.size() > 1:
			_register_nav(pc, _drop_pressed.bind(idx))


func _add_supply_row(title: String, desc: String, btn_text: String, enabled: bool, col: Color, cb: Callable) -> void:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _compact_box(false, col, 12))
	_content_box.add_child(pc)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	pc.add_child(row)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	row.add_child(v)
	v.add_child(RunUi.heading(title, 19, RunUi.C_TEXT if enabled else RunUi.C_DIM))
	v.add_child(RunUi.label(desc, 16, RunUi.C_TEXT if enabled else RunUi.C_DIM, true))
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(170, 38)
	b.add_theme_font_size_override("font_size", 16)
	b.text = btn_text
	b.disabled = not enabled
	b.pressed.connect(cb)
	_style_button(b, enabled, col)
	row.add_child(b)
	_register_nav(pc, cb)


func _register_nav(node: Control, action: Callable) -> void:
	var idx: int = _nav_nodes.size()
	_nav_nodes.append(node)
	_nav_actions.append(action)
	node.mouse_entered.connect(func() -> void:
		focus_idx = idx
		_highlight_focus(_track_color()))


func _highlight_focus(accent: Color) -> void:
	# Rebuilds replace the rows in place. The ScrollContainer can position
	# a new focus target only after the containers have sorted their children.
	_ensure_focus.call_deferred()
	for i: int in _nav_nodes.size():
		var button: Button = _nav_nodes[i] as Button
		if button:
			RunUi.action(button, i == focus_idx, RunUi.C_FOCUS, 6)
			continue
		var pc: PanelContainer = _nav_nodes[i] as PanelContainer
		if pc == null:
			continue
		var col: Color = accent
		if active_tab == 0 and i < offers.size():
			col = _slot_color(offers[i].slot_tag, accent)
		pc.add_theme_stylebox_override("panel", _compact_box(i == focus_idx, RunUi.C_FOCUS if i == focus_idx else col, 14 if active_tab == 0 else 10))


func _ensure_focus() -> void:
	if is_inside_tree() and visible and focus_idx < _nav_nodes.size() and _content_box.is_ancestor_of(_nav_nodes[focus_idx]):
		_scroll.ensure_control_visible(_nav_nodes[focus_idx])


func _slot_color(tag: StringName, accent: Color) -> Color:
	match tag:
		&"PIN", &"BOSS":
			return RunUi.C_GOLD
		&"PREREQ", &"TRACK":
			return accent
		&"SYNERGY":
			return RunUi.C_ACCENT
		&"WILDCARD":
			return Color(0.74, 0.64, 1.0)
		&"PRIORITY":
			return RunUi.C_GOLD
	return accent


func _compact_box(lit: bool, accent: Color, pad: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = RunUi.box(lit, accent)
	if not lit:
		sb.bg_color = Color("101b22f5")
		sb.border_color = RunUi.C_LINE.lerp(accent, 0.10)
	sb.set_content_margin_all(pad)
	return sb


func _style_button(b: Button, lit: bool, accent: Color) -> void:
	# Navigation is manual in the terminal. Native focus must not produce
	# a second cursor after a mouse click followed by a D-pad press.
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", maxi(16, b.get_theme_font_size("font_size")))
	RunUi.action(b, false, RunUi.C_FOCUS, 6)
	if lit:
		b.add_theme_color_override("font_color", accent)


func _clear_children(n: Node) -> void:
	for c: Node in n.get_children():
		c.queue_free()


# ------------------------------------------------------------------ controller & keyboard input

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if TimeControl.now_ms() - _open_time < 350:
		if InputBindings.menu_pressed(event, &"pause"):
			get_viewport().set_input_as_handled()
		return
	if deciding:
		if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
			focus_idx = 1 - focus_idx
			_highlight_gate()
			RunUi.tick()
		elif event.is_action_pressed(&"ui_accept"):
			choose_end(focus_idx == 1)
		elif not InputBindings.menu_pressed(event, &"pause") and not event.is_action_pressed(&"ui_cancel"):
			return
		get_viewport().set_input_as_handled()
		return
	var handled: bool = true
	if InputBindings.menu_pressed(event, &"active_use"):  # LB
		switch_tab(active_tab - 1)
	elif InputBindings.menu_pressed(event, &"menu_jump") or InputBindings.menu_pressed(event, &"clinch"):  # RB
		switch_tab(active_tab + 1)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		if not _nav_nodes.is_empty():
			focus_idx = posmod(focus_idx - 1, _nav_nodes.size())
			RunUi.tick()
			_highlight_focus(_track_color())
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		if not _nav_nodes.is_empty():
			focus_idx = posmod(focus_idx + 1, _nav_nodes.size())
			RunUi.tick()
			_highlight_focus(_track_color())
	elif event.is_action_pressed(&"ui_accept"):  # A
		if focus_idx >= 0 and focus_idx < _nav_actions.size():
			_nav_actions[focus_idx].call()
	elif InputBindings.menu_pressed(event, &"reload"):  # X: Reroll on Tab 1
		if active_tab == 0:
			reroll()
		else:
			handled = false
	elif InputBindings.menu_pressed(event, &"switch_weapon"):  # Y: Pin focused offer on Tab 1
		if active_tab == 0 and focus_idx < offers.size():
			pin_offer(focus_idx)
		else:
			handled = false
	elif InputBindings.menu_pressed(event, &"pause"):  # Start: Deploy
		deploy_next_wave()
	elif event.is_action_pressed(&"ui_cancel"):
		back()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
