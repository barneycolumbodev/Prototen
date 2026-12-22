class_name NavWait
extends RefCounted
## The paths are baked on a thread, in real time. Tests run at a fixed frame
## rate, often much faster, so waiting game seconds for them isn't enough.


static func ready(map: ChinatownMap, seconds: float = 20.0) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while map.spawns_fixed < 0 and Time.get_ticks_msec() < end:
		await map.get_tree().process_frame
