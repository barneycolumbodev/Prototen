extends Node
## The first scene: straight to the loading screen, so there's something to
## look at while the main menu's map is read (docs/polish-plan.md F1).

const FIRST: String = "res://src/levels/chinatown/chinatown.tscn"


func _ready() -> void:
	Loading.go.call_deferred(FIRST, "", true)
