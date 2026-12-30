extends GutTest
## The field terminal's cards say what an item changes next to what you have
## (docs/polish-plan.md F6).

var cfg: SurvivalConfig = preload("res://data/run/survival.tres")


func _run() -> RunState:
	var r := RunState.new(cfg, 7)
	var d := cfg.doctrine_named("Phantom")
	r.start(d, cfg.starter_weapons[1], d.starter_actives[0])
	return r


func _said(c: ItemCompare, good: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	for line: ItemCompare.Line in c.lines:
		if line.good == good:
			out.append(line.text)
	return out


func test_a_gun_is_measured_against_the_one_you_carry() -> void:
	var r := _run()
	var spas: RunItem = null
	for it: RunItem in cfg.pool:
		if it.kind() == RunItem.Kind.WEAPON and it.display_name() == "SPAS-12":
			spas = it
	var c := ItemCompare.of(r, r.make_offer(spas), r.guns[0])
	assert_eq(c.against, "MP5/SD-L")
	assert_eq(_said(c, true), PackedStringArray(["Hits harder"]))
	assert_true("Fires slower" in _said(c, false))
	assert_true("8 rounds, not 30" in _said(c, false))


func test_a_part_says_what_moves_on_your_body_and_never_touches_the_run() -> void:
	var r := _run()
	var before: int = r.loadout.parts.size()
	var o := r.make_offer(cfg.item_by_id(&"ir3_thermographic_retinas"))
	var c := ItemCompare.of(r, o)
	assert_false(c.lines.is_empty(), "the retinas change something")
	assert_true(c.lines[0].good)
	assert_string_contains(c.lines[0].text, "→")
	assert_eq(r.loadout.parts.size(), before)
