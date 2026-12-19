class_name AugmentHud
extends CanvasLayer
## The active parts above the health bar (owner, 2026-11-07: three actives,
## LB fires the one the D-pad picked). One row per installed part: its
## D-pad direction, short name and charge. The selected row is bright and
## tagged LB; the others are dim. Parts that spend charge per use (the arm
## cannon's rounds) show it as pips instead of a bar.
## Bright amber while running, seaglass when ready, dim red when it can't
## start yet.

var augments: Augments
var _view: View
var _flash: float = 0.0
var _last_origin := Vector2.INF
var _last_sel: int = -1
var _last_swap: int = -1
var _last_flash: float = -1.0
var _last_sig: PackedInt64Array = PackedInt64Array([-1, -1, -1])
var _last_name: PackedStringArray = PackedStringArray(["", "", ""])
var _last_why: PackedStringArray = PackedStringArray(["", "", ""])


class View:
	extends Control
	var hud: AugmentHud
	var font: Font
	const W: float = 240.0
	const H: float = 6.0
	const ROW: float = 22.0

	func _draw() -> void:
		var parts: Dictionary[int, ActivePart] = hud.augments.parts
		var i: int = 0
		var swap := hud.augments.switchback
		if swap.charge_fraction() < 1.0 or swap.is_offline():
			var base := Vector2(0, -ROW * parts.size() - 4.0)
			var ink := Color(0.38, 0.94, 1)
			var note := swap.offline_reason() if swap.is_offline() else "SWAP"
			draw_string_outline(font, base, "XS-4   " + note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color.BLACK)
			draw_string(font, base, "XS-4   " + note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
			draw_rect(Rect2(base + Vector2(100, -8), Vector2(116, 4)), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(base + Vector2(100, -8), Vector2(116 * swap.charge_fraction(), 4)), ink)
		for slot: int in [3, 2, 1]:
			if not parts.has(slot):
				continue
			var p: ActivePart = parts[slot]
			var sel: bool = slot == hud.augments.selected
			var y: float = -i * ROW
			var running: bool = p.is_running()
			var ready: bool = p.charge >= p.data.min_to_start and p.state == ActivePart.State.IDLE
			var col: Color = Color(1.0, 0.72, 0.3) if running else (Color(0.36, 0.86, 0.78) if ready else Color(0.75, 0.3, 0.25))
			var alpha: float = 0.95 if sel else 0.45
			var x0: float = 0.0
			if sel:
				var pulse: float = hud._flash
				draw_rect(Rect2(-6, y - 17, W + 12, ROW + 2), Color(col, 0.10 + 0.25 * pulse))
				draw_string(font, Vector2(0, y - 3), "LB", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))
			x0 = 24.0
			var label: String = "%s  %s" % [Augments.SLOT_ARROWS[slot - 1], p.hud_name()]
			var why: String = p.offline_reason()
			if why != "":
				# Requirements not met (or a brown-out): grey, with the reason.
				col = Color(0.5, 0.52, 0.54)
				label += "  OFFLINE: " + why
				var hint: String = BodyStatus.fix_hint(LoadoutStore.LIBRARY, p.data, p.body) if p.body else ""
				if hint != "":
					label += " (%s; View)" % hint
			draw_string(font, Vector2(x0, y - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, alpha))
			if why != "":
				i += 1
				continue
			var w: float = W - x0
			var pips: int = p.hud_pips()
			if pips > 0:
				var gap: float = 3.0
				var pw: float = (w - gap * (pips - 1)) / pips
				var full: int = floori(p.charge + 0.001)
				for k: int in pips:
					var r: Rect2 = Rect2(x0 + k * (pw + gap), y, pw, H)
					draw_rect(r, Color(0, 0, 0, 0.45))
					if k < full:
						draw_rect(r, Color(col, 0.9 * alpha + 0.05))
					elif k == full:
						draw_rect(Rect2(r.position, Vector2(pw * (p.charge - full), H)), Color(col, 0.35 * alpha))
			else:
				draw_rect(Rect2(x0, y, w, H), Color(0, 0, 0, 0.45))
				draw_rect(Rect2(x0, y, w * p.charge_fraction(), H), Color(col, 0.9 * alpha + 0.05))
				# Where it can start again.
				var mx: float = x0 + w * p.data.min_to_start / maxf(p.charge_capacity(), 0.01)
				draw_line(Vector2(mx, y - 1), Vector2(mx, y + H + 1), Color(1, 1, 1, 0.4), 1.0)
				draw_rect(Rect2(x0, y, w, H), Color(1, 1, 1, 0.3 if sel else 0.15), false, 1.0)
			i += 1


func _ready() -> void:
	layer = 6
	_view = View.new()
	_view.hud = self
	_view.font = ThemeDB.fallback_font
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)


## The D-pad picked a part: pulse its row.
func flash_selection() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - TimeControl.real_delta(delta) * 3.0)
	var pad: Vector4 = Settings.hud_insets
	var origin := Vector2(26.0 + pad.x, get_viewport().get_visible_rect().size.y - 62.0 - pad.w)
	var dirty: bool = false
	if origin != _last_origin:
		_last_origin = origin
		_view.position = origin
		dirty = true
	if absf(_flash - _last_flash) > 0.002:
		_last_flash = _flash
		dirty = true
	if augments == null:
		return
	var swap := floori(augments.switchback.charge_fraction() * 116) + ceili(augments.player.body.emp_left * 10.0) * 117
	if swap != _last_swap:
		_last_swap = swap
		dirty = true
	if augments.selected != _last_sel:
		_last_sel = augments.selected
		dirty = true
	var parts: Dictionary[int, ActivePart] = augments.parts
	for idx: int in 3:
		var slot: int = idx + 1
		if not parts.has(slot):
			if _last_sig[idx] != -2:
				_last_sig[idx] = -2
				_last_name[idx] = ""
				_last_why[idx] = ""
				dirty = true
			continue
		var p: ActivePart = parts[slot]
		var sig: int = int(p.state) * 1000000 + roundi(p.charge * 250.0) * 16 + p.hud_pips()
		var nm: String = p.hud_name()
		var why: String = p.offline_reason()
		if sig != _last_sig[idx] or nm != _last_name[idx] or why != _last_why[idx]:
			_last_sig[idx] = sig
			_last_name[idx] = nm
			_last_why[idx] = why
			dirty = true
	if dirty:
		_view.queue_redraw()
