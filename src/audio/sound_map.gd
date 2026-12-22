class_name SoundMap
extends Resource
## What each part of a map sounds like: data/audio/maps/<scene name>.tres.
## Boxes in the map's own coordinates, so the geometry isn't touched.

const DIR: String = "res://data/audio/maps/"

## Everywhere no zone covers.
@export var space: SoundSpace
## The first box that holds the point wins: small places before big ones.
@export var zones: Array[SoundZone] = []
## Standing water, its top at the surface. Rounds and boots that end up inside splash.
@export var waters: Array[AABB] = []


static func of(scene: String) -> SoundMap:
	var path: String = DIR + scene + ".tres"
	return load(path) as SoundMap if ResourceLoader.exists(path) else null


func space_at(at: Vector3) -> SoundSpace:
	for z: SoundZone in zones:
		if z.box.has_point(at):
			return z.space
	return space


func wet_at(at: Vector3) -> bool:
	for box: AABB in waters:
		if box.has_point(at):
			return true
	return false
