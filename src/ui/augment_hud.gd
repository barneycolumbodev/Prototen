class_name AugmentHud
extends CanvasLayer
## The active parts above the health bar (owner, 2026-11-07: three actives,
## LB fires the one the D-pad picked). One row per installed part: its
## D-pad direction, short name and charge. The selected row is bright and
## tagged LB; the others are dim. Parts that spend charge per use (the arm
## cannon's rounds) show it as pips instead of a bar.
## Bright amber while running, seaglass when ready, dim red when it can't
## start yet.

const Instrument := preload("res://src/ui/instrument.gd")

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
	const W := 252.0
	const ROW := 31.0
	const H := 4.0

	func _draw() -> void:
		if not hud.augments:
			return
		var parts: Dictionary[int, ActivePart] = hud.augments.parts
		var i := 0
		var swap := hud.augments.switchback
		if swap.charge_fraction() < 1.0 or swap.is_offline():
			var base := Vector2(0, -ROW * parts.size())
			var note := swap.offline_reason() if swap.is_offline() else "SWAP"
			var ink := Instrument.ALERT if swap.is_offline() else Color("7ceaff")
			var title := "XS-4   " + note
			var track := maxf(121, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20)
			Instrument.plate(self, Rect2(base - Vector2(0, 28), Vector2(track + 131, 26)))
			draw_rect(Rect2(base + Vector2(track, -17), Vector2(116, 4)), Color(ink, 0.25))
			draw_rect(Rect2(base + Vector2(track, -17), Vector2(116 * swap.charge_fraction(), 4)), ink)
			draw_string(font, base + Vector2(10, -10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
		for slot: int in [3, 2, 1]:
			if not parts.has(slot):
				continue
			var p: ActivePart = parts[slot]
			var sel := slot == hud.augments.selected
			var y := -i * ROW
			i += 1
			var ready := p.charge >= p.data.min_to_start and p.state == ActivePart.State.IDLE
			var col := Instrument.AMBER if p.is_running() else (Instrument.SEA if ready else Instrument.ALERT)
			var label := p.hud_name()
			var why := p.offline_reason()
			if not why.is_empty():
				col = Instrument.ALERT
				label += "   OFFLINE   " + why
				var hint := BodyStatus.fix_hint(LoadoutStore.LIBRARY, p.data, p.body) if p.body else ""
				if not hint.is_empty():
					label += "  (%s · View)" % hint
			var alpha := 1.0 if sel or p.is_running() else 0.74
			var x0 := 61.0
			var width := maxf(W, x0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0)
			var flash := hud._flash if sel else 0.0
			var back := Color(Instrument.INK, 0.87 if sel else 0.63)
			Instrument.plate(self, Rect2(0, y - 28, width, 28), back.lerp(col, 0.22 * flash), 5)
			# Light just one arm of a small D-pad silhouette.
			var centre := Vector2(16, y - 14)
			for d: int in 4:
				var arm := Vector2.LEFT.rotated(-d * PI * 0.5).round()
				var half := Vector2(2.5, 3.0) if d % 2 == 0 else Vector2(3.0, 2.5)
				draw_rect(Rect2((centre + arm * 6.0 - half).round(), half * 2.0),
						Instrument.PAPER if slot == d + 1 else Color(Instrument.STEEL, 0.33))
			if sel:
				Instrument.key(self, Rect2(30, y - 24, 26, 20), "LB", col.lerp(Instrument.PAPER, flash), 14)
			if why.is_empty():
				_charge(p, Vector2(x0, y - 6), width - x0 - 12, Color(col, alpha))
			draw_string(font, Vector2(x0, y - (10 if why.is_empty() else 8)), label, HORIZONTAL_ALIGNMENT_LEFT,
					-1, 16, Color((Instrument.PAPER if sel else Instrument.STEEL) if why.is_empty() else col, alpha))

	func _charge(p: ActivePart, at: Vector2, w: float, col: Color) -> void:
		var pips := p.hud_pips()
		draw_rect(Rect2(at, Vector2(w, H)), Color(Instrument.STEEL, 0.26))
		if pips > 0:
			var gap := 3.0
			var pw := (w - gap * (pips - 1)) / pips
			for k: int in pips:
				var x := at.x + k * (pw + gap)
				var f := clampf(p.charge - k, 0.0, 1.0)
				draw_rect(Rect2(x, at.y, pw * f, H), col if f >= 0.999 else Color(col, col.a * 0.48))
				if k > 0:
					draw_rect(Rect2(x - gap, at.y, gap, H), Instrument.INK)
		else:
			draw_rect(Rect2(at, Vector2(w * p.charge_fraction(), H)), col)
			var mx := at.x + w * p.data.min_to_start / maxf(p.charge_capacity(), 0.01)
			draw_rect(Rect2(roundf(mx), at.y - 1, 2, H + 2), Instrument.PAPER)


func _ready() -> void:
	layer = 6
	_view = View.new()
	_view.hud = self
	_view.font = Instrument.FACE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)


## The D-pad picked a part: pulse its row.
func flash_selection() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - TimeControl.real_delta(delta) * 3.0)
	var pad: Vector4 = Settings.hud_insets
	var origin := Vector2(24.0 + pad.x, get_viewport().get_visible_rect().size.y - 80.0 - pad.w)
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
