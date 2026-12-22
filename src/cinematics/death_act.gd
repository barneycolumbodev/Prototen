class_name DeathAct
extends RefCounted
## One way for the operative to go down, or one way to be finished
## (docs/design.md §5.11). `fits` and `build` take the DeathContext; `build`
## writes the keys and the moments.

var id: StringName
var fits: Callable
var build: Callable
var weight: float = 1.0
## A finisher: where it needs him by then (DeathContext.Ends).
var needs: DeathContext.Ends = DeathContext.Ends.LIMP


static func make(p_id: StringName, p_fits: Callable, p_build: Callable, p_weight: float = 1.0) -> DeathAct:
	var a: DeathAct = DeathAct.new()
	a.id = p_id
	a.fits = p_fits
	a.build = p_build
	a.weight = p_weight
	return a


static func finisher(p_id: StringName, p_needs: DeathContext.Ends, p_fits: Callable, p_build: Callable, p_weight: float = 1.0) -> DeathAct:
	var a: DeathAct = make(p_id, p_fits, p_build, p_weight)
	a.needs = p_needs
	return a
