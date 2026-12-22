class_name HurtInfo
extends RefCounted
## What last hurt the operative, and how (docs/design.md §5.11). Written just
## before the damage lands, so whoever listens to `died` knows what did it.

## Hits closer together than this are one going-over (a burst, a dog, a fire).
const SPELL_MS: int = 900

## Who did it: an Enemy, an AttackDog, a HunterKiller, or nobody.
var source: Node
## &"shot", &"melee", &"fire", &"blast", &"dog", &"saw" or &"ram".
var kind: StringName = &"shot"
var weapon: WeaponData
var point: Vector3
## The way the blow travelled (world).
var direction: Vector3 = Vector3.FORWARD
var amount: float = 0.0
var time_ms: int = 0
## Hits of this kind, from guns of this make, in the going-over it ended, this one included.
var hits: int = 1


static func make(kind_now: StringName, by: Node, at: Vector3, along: Vector3, much: float, gun: WeaponData, before: HurtInfo) -> HurtInfo:
	var h: HurtInfo = HurtInfo.new()
	h.kind = kind_now
	h.source = by
	h.weapon = gun
	h.point = at
	h.direction = along.normalized() if along.length_squared() > 0.0001 else Vector3.FORWARD
	h.amount = much
	h.time_ms = TimeControl.now_ms()
	if before and before.kind == kind_now and before.weapon == gun and h.time_ms - before.time_ms < SPELL_MS:
		h.hits = before.hits + 1
	return h


func from() -> Node3D:
	return source as Node3D if is_instance_valid(source) else null
