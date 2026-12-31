class_name RavagerClips
extends Resource
## How long each of the HK-50's clips is and when things happen in it, in
## seconds: a blow lands (`hit`), a man leaves the hand (`go`), the next move
## may take over (`free`). Written by moves.py along with the clips.

@export var clips: Dictionary[StringName, Dictionary] = {}


func length(clip: StringName) -> float:
	return at(clip, "length")


## A named moment, or `otherwise` if the clip hasn't got one.
func at(clip: StringName, mark: String, otherwise := 0.0) -> float:
	var d: Dictionary = clips.get(clip, {})
	var v: float = d.get(mark, otherwise)
	return v


func loops(clip: StringName) -> bool:
	var d: Dictionary = clips.get(clip, {})
	var v: bool = d.get("loop", false)
	return v


## When each hand and foot lands: left hand, right hand, left foot, right
## foot, as shares of the stride.
func steps(clip: StringName) -> PackedFloat32Array:
	var d: Dictionary = clips.get(clip, {})
	var v: Array = d.get("steps", [])
	return PackedFloat32Array(v)
