extends RefCounted
## Local transforms of the free hand and its load. Sample the mechanism's
## clock, including active reloads, stalls and time dilation. Neither the
## firing grip nor the muzzle used by the simulation moves with this layer.

var hand := Transform3D.IDENTITY
var magazine := Transform3D.IDENTITY
var lift: float = 0.0
var _from_lift: float = 0.0
var _working: bool = false
var _return: float = 0.0
var _closing: bool = false
var _closing_hand := Transform3D.IDENTITY
var _from_hand := Transform3D.IDENTITY
var _from_mag := Transform3D.IDENTITY
## How far the feed cover was last seen open: it falls shut if the reload is cut short.
var _cover: float = 0.0


func reset() -> void:
	hand = Transform3D.IDENTITY
	magazine = Transform3D.IDENTITY
	lift = 0.0
	_cover = 0.0
	_working = false
	_return = 0.0


func _recover() -> void:
	_from_hand = hand
	_from_mag = magazine
	_from_lift = lift
	_return = 0.0 if hand.is_equal_approx(Transform3D.IDENTITY) and is_zero_approx(lift) else 0.12


## Return false when the rig is at rest so no transform is dirtied each frame.
func update(m: GunMechanism, cfg: ViewmodelConfig, delta: float) -> bool:
	var working := m.state == GunMechanism.State.RELOADING
	if not working and not _working and _return <= 0.0:
		return false
	var palm := cfg.support_grip + cfg.support_hand_offset
	if working != _working:
		# Let an interrupted hand finish its arc even if firing immediately,
		# or reverse that motion if another reload starts during recovery.
		_recover()
		_closing = false
		_working = working

	if working and m.data.loads_singly() and m.load_phase == GunMechanism.LoadPhase.CLOSING and not _closing:
		_closing = true
		_closing_hand = hand
		# Firing before the cylinder fully opens can skip the first half of
		# the closing stroke. Keep the hand continuous across that cut.
		if m.open_amount() < 1.0:
			_recover()

	hand = Transform3D.IDENTITY
	magazine = Transform3D.IDENTITY
	lift = 0.0
	if working:
		if m.data.loads_singly():
			lift = m.open_amount()
			_single(m, cfg, palm)
		elif m.data.speedloader:
			_loader(m, cfg, palm)
		else:
			_box(m, cfg, palm)
	if _return > 0.0:
		_return = maxf(0.0, _return - delta)
		var remaining := smoothstep(0.0, 0.12, _return)
		hand = hand.interpolate_with(_from_hand, remaining)
		magazine = magazine.interpolate_with(_from_mag, remaining)
		lift = lerpf(lift, _from_lift, remaining)
	return true


## Magazine hand travels around the guard, grasps the floorplate, pulls
## straight until clear, then folds in to the belt. A fresh magazine rises
## along a different arc before aligning with the well.
func _box(m: GunMechanism, cfg: ViewmodelConfig, palm: Vector3) -> void:
	var d := m.data
	var t := m.reload_progress()
	var take := smoothstep(d.mag_out_point * 0.12, d.mag_out_point * 0.94, t)
	var release := smoothstep(d.mag_in_point + 0.025, lerpf(d.mag_in_point, 1.0, 0.80), t)
	var grasp := take - release
	lift = smoothstep(0.0, d.mag_out_point, t) - smoothstep(d.mag_in_point, 0.96, t)
	var swing := 4.0 * grasp * (1.0 - grasp)
	var top := d.magazine_travel.y > 0.0
	var clearance := Vector3(0, -0.048, -0.075) if not top else Vector3(0, 0.025, -0.115)
	var reach := cfg.reload_grip + clearance * swing
	var k := clampf((t - d.mag_out_point) / maxf(d.mag_in_point - d.mag_out_point, 0.01), 0.0, 1.0)
	var out := smoothstep(0.0, 0.42, k) - smoothstep(0.52, 1.0, k)
	var fold := smoothstep(0.25, 0.92, out)
	lift *= 1.0 - 0.12 * out
	var load := d.magazine_travel.normalized() * (0.165 if top else 0.245) * out
	load += Vector3(-0.025, -0.035, lerpf(-0.09, -0.055, smoothstep(0.37, 0.58, k))) * fold
	# Slide the top-mounted cell sideways to clear the stock.
	if top:
		load += Vector3(0.03, 0.035, -0.16) * fold
	var roll := Basis.from_euler(Vector3(0.18, -0.11, -0.15) * fold)
	magazine = Transform3D(roll, cfg.reload_grip + load - roll * cfg.reload_grip)
	# Roll the elbow under a high canted handguard while raising the
	# rifle and regaining the foregrip. Keep the palm pinned throughout.
	var brace := Vector3.ZERO
	if cfg.release_grip != Vector3.ZERO:
		brace = cfg.release_wrist_deg * (0.75 * smoothstep(0.0, 0.08, t))
	_place(palm, reach, cfg.reload_wrist_deg, grasp, brace)
	hand = magazine * hand
	if not is_zero_approx(d.cover_open_deg):
		# Lift the lid by its near edge, then slap it shut over the fresh belt.
		var cover := Basis(Vector3.BACK, deg_to_rad(d.cover_open_deg * cover_open(m)))
		var edge := d.cover_hinge + cover * Vector3(-0.14, 0.035, -0.031)
		var opening := smoothstep(0.0, 0.10, t) - smoothstep(0.18, d.mag_out_point, t)
		var closing := smoothstep(d.mag_in_point, d.mag_in_point + 0.08, t) - smoothstep(d.mag_in_point + 0.15, 0.96, t)
		_press(palm, edge, cfg.release_wrist_deg, opening + closing)
	elif m.empty_reload and cfg.release_grip != Vector3.ZERO:
		# Reach over the handguard just before the bolt goes home.
		var hit := GunMechanism.SLIDE_RELEASE_POINT
		var slap := smoothstep(d.mag_in_point + 0.035, hit - 0.02, t) - smoothstep(hit, 0.99, t)
		_press(palm, cfg.release_grip, cfg.release_wrist_deg, slap)


func _press(palm: Vector3, contact: Vector3, angles: Vector3, amount: float) -> void:
	if amount <= 0.0:
		return
	var wrist := hand.basis.slerp(Basis.from_euler(angles * (PI / 180.0)), amount)
	var point := (hand * palm).lerp(contact, amount)
	point.z -= 0.065 * 4.0 * amount * (1.0 - amount)
	hand = Transform3D(wrist, point - wrist * palm)


## The hand, hinge and cover sound all use this same clock.
func cover_open(m: GunMechanism) -> float:
	if m.state != GunMechanism.State.RELOADING:
		return _cover if _working else _cover * smoothstep(0.0, 0.12, _return)
	var t := m.reload_progress()
	var close_start := m.data.mag_in_point + 0.08
	_cover = smoothstep(0.0, m.data.mag_out_point * 0.85, t) - smoothstep(close_start, close_start + 0.07, t)
	return _cover


## The Model 629 ejects upright, turns, then takes the six-round loader.
func _loader(m: GunMechanism, cfg: ViewmodelConfig, palm: Vector3) -> void:
	var d := m.data
	var t := m.reload_progress()
	var start := d.reload_load_turn.y - 0.06
	var grasp := smoothstep(0.02, start, t) - smoothstep(d.mag_in_point, 0.94, t)
	var load := smoothstep(start, d.mag_in_point, t)
	var offset := d.speedloader_from * (1.0 - smoothstep(0.0, 1.0, load))
	offset += Vector3(0.0, -0.095, -0.085) * (4.0 * grasp * (1.0 - grasp))
	_place(palm, cfg.reload_grip + offset, cfg.reload_wrist_deg, grasp)


## A partial tube or cylinder reload can close after any round. Keep the
## closing hand where it was released, then blend it to the fore-end.
func _single(m: GunMechanism, cfg: ViewmodelConfig, palm: Vector3) -> void:
	if _closing:
		hand = Transform3D.IDENTITY.interpolate_with(_closing_hand, m.open_amount())
		return
	var pull := m.data.load_round_from
	if m.data.cylinder_chambers > 0:
		pull = Vector3(-0.09, -0.045, 0.015)
	var k := m.round_progress()
	var offer := smoothstep(0.0, 0.80, k)
	var withdraw := smoothstep(0.80, 1.0, k)
	var offset := pull * (1.0 - offer + withdraw)
	offset += Vector3(-0.025, -0.05, -0.012) * (1.0 - smoothstep(0.0, 0.35, k) + withdraw)
	var grasp := m.open_amount()
	offset += Vector3(0, -0.078, -0.04) * (4.0 * grasp * (1.0 - grasp))
	_place(palm, cfg.reload_grip + offset, cfg.reload_wrist_deg, grasp)


func _place(palm: Vector3, reach: Vector3, angles: Vector3, grasp: float, brace: Vector3 = Vector3.ZERO) -> void:
	var wrist := Basis.from_euler(brace.lerp(angles, grasp) * (PI / 180.0))
	hand = Transform3D(wrist, palm.lerp(reach, grasp) - wrist * palm)
