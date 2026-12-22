class_name GoreConfig
extends Resource
## Dismemberment and gibbing (docs/design.md §5.5; owner, 2026-11-11:
## Soldier of Fortune style, "decapitations, dismemberments, gibbing, based
## on ballistic impact and location"). data/gore/gore_default.tres.
##
## How a hit takes a body apart (Dismemberment):
## - The body comes apart at cuts: the neck (head), 60 % down each upper arm,
##   the forearms, the wrists (hands), 65 % down each thigh (above the knee)
##   and below the knees. Cuts nest: an arm off at the upper arm takes the
##   forearm and hand with it.
## - A hit's violence at a zone = energy it left there + a share of the energy
##   it arrived with (a fast round going through still tears: the ballistics
##   only take ~11 J per cm out of a rifle round, far less than the cavity it
##   makes), × the damage type's factor (blades cut far above their energy).
## - It acts on the cut nearest where it landed: full strength within
##   `full_m`, falling to nothing `reach_m` away. A thigh hit near the knee
##   takes the leg off below the knee; near the hip, above it. A hit on the
##   head itself acts on the head at full strength.
## - One volley (a shot, a shotgun shell) past a cut's threshold severs it.
##   Hits of at least `min_share` of the threshold add up, and the sum severs
##   at threshold × `accumulate_factor`: a few pistol rounds take a hand or a
##   forearm, sustained fire saws a leg off.
## - Energy that stays in the piece destroys it instead (chunks, no limb):
##   past threshold × `pulp_factor` left in it by one volley (buckshot at
##   arm's length, a blast). A round that goes clean through severs.
## - The head: a hit on it past `head_destroy_j` breaks it apart (skull cap,
##   jaw, chunks); between `head_j` and that it comes off whole; a neck hit
##   past `head_j` takes it off whole.
## - The torso has no cut: a big enough volley into it (or into a corpse over
##   time) bursts the whole body. Blasts sever by distance and gib up close.
## Only at Maximum gore; Standard keeps wounds and blood.
##
## Retuned 2026-11-11 (owner's playtest: "no heads, arms, or anything else is
## coming off"). Measured with every gun at every zone: with the first
## numbers only the rail carbine and the Gauss arm ever met a threshold.

## × every threshold below (Pause → Tuning → Gore). Under 1: bodies come
## apart more easily.
@export_range(0.2, 4.0) var toughness: float = 1.0
## × how much blood a hit throws (Pause → Tuning → Gore).
@export_range(0.2, 3.0) var blood_amount: float = 1.0
@export_group("Impact visuals")
## Entry spray reach (metres at pistol energy) and lifetime in game seconds.
@export var entry_reach: float = 0.165
@export var entry_cone_deg: float = 52.0
@export var entry_life: float = 0.15
@export var exit_life: float = 0.22
@export_group("Blood under lamps")
## × the light a map's nearest lamps add to the blood under them. What it gets
## everywhere on that map: NightAtmosphereConfig.blood_light.
@export var lamp_gain: float = 1.0
@export_group("Splatter and spurts (Maximum only)")
## Owner, 2026-12-22: "way more blood splatters and spurts". Nothing here
## changes damage, bleeding out or what comes off. Standard ignores it all.
## × the drops a hit, a blow or a burst throws, on top of Blood amount.
@export_range(1.0, 5.0) var splatter: float = 2.4
## × the reach and the lifetime of the entry and exit bursts.
@export var burst_reach: float = 1.7
@export var burst_life: float = 1.4
## Extra gouts out of an exit, besides the one that always flies. Each leaves
## a stain between these two sizes (m); the main one goes up to `gout_max`.
@export_range(0, 8) var gouts: int = 4
@export var gout_stain_min: float = 0.2
@export var gout_stain_max: float = 0.6
@export var gout_max: float = 1.3
## × how much a stream pumps, and × how hard.
@export_range(0.5, 4.0) var spurt_amount: float = 1.9
@export var spurt_speed: float = 1.25
## A round that leaves this much energy (J) opens a wound that spurts for
## `spurt_time` seconds even when it missed every vessel. At most
## `spurt_wounds` of those on one man.
@export var spurt_min_j: float = 55.0
@export var spurt_time: float = 2.6
@export_range(0, 12) var spurt_wounds: int = 5
## Seconds for the pressure to fall to a third once the heart has stopped
## (0.55 at Standard), and how long a stump goes on (5 at Standard).
@export var dead_pressure_time: float = 1.7
@export var stump_time: float = 9.0
## The pool under a body, and under each stump (m).
@export var pool_radius: float = 0.95
@export var stump_pool_radius: float = 0.5
## Metres a wounded man walks between drips.
@export var drip_step: float = 0.32
@export_group("Wound tracks and reactions")
## Deposited joules, minimum path and entry radius in metres.
@export var channel_min_j: float = 165.0
@export var channel_min_m: float = 0.055
@export var channel_radius: float = 0.008
@export var heart_bleed: float = 22.0
@export var artery_bleed: float = 11.0
@export var organ_bleed: float = 5.0
@export var lung_bleed: float = 3.0
@export var support_loss_j: float = 92.0
@export var buckling_time: float = 0.38
@export var panic_run_time: float = 3.4
@export var crawl_speed: float = 0.45
@export_group("Cut thresholds (J)")
@export var head_j: float = 600.0
@export var upper_arm_j: float = 1000.0
@export var forearm_j: float = 600.0
@export var hand_j: float = 300.0
@export var thigh_j: float = 1300.0
@export var shin_j: float = 750.0
@export_group("Violence of a hit")
## Share of the energy a round arrived with that counts on top of what it left.
@export_range(0.0, 1.0) var arrival_share: float = 0.3
## × for blades (the monofilament whip) and blunt (strikes, slides).
@export var blade_factor: float = 2.2
@export var blunt_factor: float = 0.5
@export var explosive_factor: float = 1.0
## Cuts within this distance of the hit feel it (m); full strength within
## `full_m`.
@export var reach_m: float = 0.4
@export var full_m: float = 0.1
@export_group("Severing")
## Past threshold × this left in the piece by one volley, it is destroyed,
## not severed.
@export var pulp_factor: float = 2.6
## A hit on the head past this breaks it apart (J): skull and jaw fragments.
@export var head_destroy_j: float = 800.0
## Hits under this share of a threshold don't add up toward it...
@export_range(0.0, 1.0) var min_share: float = 0.2
## ...and the sum of those that do severs at threshold × this.
@export var accumulate_factor: float = 1.25
## Speed a severed piece flies at per kJ of the hit (m/s), and the most.
@export var fling_per_kj: float = 0.9
@export var fling_min: float = 2.0
@export var fling_max: float = 6.5
@export_group("Gibbing")
## One volley into the torso (chest, stomach, pelvis) past this bursts the body.
@export var gib_volley_j: float = 12000.0
## A corpse that has taken this much in total bursts (sustained fire on a body).
@export var gib_corpse_j: float = 8000.0
## Blasts: a cut this close to the blast (1 = at the centre, 0 = at the edge
## of the radius) comes off; this close to the chest, the body bursts.
@export_range(0.0, 1.0) var blast_sever_f: float = 0.45
@export_range(0.0, 1.0) var blast_gib_f: float = 0.8
## Speed the pieces of a burst body fly at (m/s).
@export var gib_speed: float = 7.5
## Organ, rib and meat pieces thrown by a burst torso.
@export_range(0, 16) var gib_torso_pieces: int = 8


## Threshold for a segment (J).
func threshold(segment: StringName) -> float:
	var s: String = String(segment)
	if s == "head":
		return head_j * toughness
	if s.begins_with("upper_arm"):
		return upper_arm_j * toughness
	if s.begins_with("forearm"):
		return forearm_j * toughness
	if s.begins_with("hand"):
		return hand_j * toughness
	if s.begins_with("thigh"):
		return thigh_j * toughness
	if s.begins_with("shin"):
		return shin_j * toughness
	return INF


## × for a damage type.
func type_factor(type: DamageInfo.Type) -> float:
	match type:
		DamageInfo.Type.BLADE:
			return blade_factor
		DamageInfo.Type.EXPLOSIVE:
			return explosive_factor
		DamageInfo.Type.BLUNT, DamageInfo.Type.FALL:
			return blunt_factor
	return 1.0


## How much of a hit reaches a cut `d` metres away (0..1).
func falloff(d: float) -> float:
	if d <= full_m:
		return 1.0
	return clampf(1.0 - (d - full_m) / maxf(reach_m - full_m, 0.001), 0.0, 1.0)
