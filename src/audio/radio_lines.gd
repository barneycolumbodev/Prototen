class_name RadioLines
extends RefCounted
## Handler transmission scripts. Keep variant indices stable for recorded clips.

const DIR: String = "res://assets/audio/radio/"
const LINES: Dictionary[StringName, Array] = {
	&"intro_chinatown": [
		"Signal's clean. Pier 3 is crawling with Triad muscle—docks are locked down until you clear the block. Stay moving; wet asphalt hides nothing on thermal.",
	],
	&"intro_hotel": [
		"You're inside the Golden Dragon. Elevators are still live—expect hit squads pouring out of the lift hall and street doors. Watch the gallery glass.",
	],
	&"intro_jungle": [
		"Daylight op, Red Teak logging camp. They're scattered through the treeline and paddies—use the trunks, hit fast, and don't get boxed in at the longhouse.",
	],
	&"intro_island": [
		"House reads empty. No staff, no guests, no target. Just music, and ice still melting in the glasses. He knew you were coming.",
	],
	&"island_bait": [
		"This was never his party. He has friends in places we don't, and one of them sold him your landing time. Speedboat at the pier, more of them under the rocks.",
	],
	&"island_deep": [
		"They brought you out to deep water to drown you, operative. Show them who's still swimming.",
	],
	&"island_house": [
		"They've lost you. Glass hides you as long as it's whole. Let them crowd the door, then put your boot through it.",
	],
	&"debut_grenadier": [
		"Heads up—picked up a 40-millimeter launcher on the net. Watch for red impact markers and flush him out before he walks rounds over your cover.",
	],
	&"debut_hatchet": [
		"Triad blade-runners closing in. Fast, loud, no gun—sidestep the chop or put them down before they vault your cover.",
	],
	&"debut_dogs": [
		"They just slipped the kennels. German shepherds on your scent—listen for the growl and catch their leap with a strike or a Clinch.",
	],
	&"debut_flamer": [
		"Arsonist on the field carrying pressurized aerosol. Keep your distance—or punch one clean round through the red can in his hand.",
	],
	&"debut_mg42": [
		"Thermal's flagging a two-man belt-fed crew. Hit them while they're hauling the tripod—once it's planted, drop the loader or flank outside their firing arc.",
	],
	&"debut_emp": [
		"Black-market specialist incoming—carrying EMP charges and a drone jammer. Keep your distance or he'll brown out your hardware.",
	],
	&"ravager_in": [
		"That's not one of theirs. Mark 50, Ravager-class, off its chain. Don't trade with it, operative: put the RK-8 on it while it's roaring.",
		"Another Ravager inbound. Nothing you're carrying will stop it. Take it, then take the block back.",
	],
	&"ravager_taken": [
		"It's yours, and its head cooks the second the link drops. Spend every one of them on somebody.",
		"Link's solid. Fists, wall, repeat.",
	],
	&"boss_incense_warn": [
		"Big thermal spike dropping straight into the block. That's the Incense Master—black-market Gauss prosthetic. Jump the ground pound and break line of sight when those coils whine.",
	],
	&"boss_incense_dead": [
		"Target flatlined. Clean work. Rip his hardware core or cash it in at the drop terminal—more vans are already rolling in.",
	],
	&"breather_clean": [
		"Barely a scratch on your telemetry. Drop pod's unlocked—upgrade while they regroup.",
		"Textbook sweep. That frame's earning its keep. Terminal's live.",
	],
	&"breather_rough": [
		"Your vitals are redlining—patch up at the terminal before wave %d hits.",
		"Too many hits through the weave. Grab a med-patch or rethink your cover.",
	],
	&"breather_brutal": [
		"Half the squad broke watching you toss their own guys around. Keep that pressure up.",
		"Using their own iron against them—saves us ammo budget. Nice.",
	],
	&"breather_ghost": [
		"They're screaming into dead air trying to find you. Phantom protocol's working.",
		"Drone telemetry looked clean. Keep your thermal signature low before the next wave.",
	],
	&"breather_low_ammo": [
		"Mag counts are getting thin. Hit Field Supplies or snatch hardware off the next pack.",
	],
	&"breather_hot": [
		"Core temp spiked hard last wave—consider cooling or a phase sink before you cook your own cloak.",
	],
	&"terminal_open": [
		"Requisition uplink live. Pick fast.",
		"Supply channel open—make every cred count.",
		"Pod's down. Upgrade, patch up, and lock in.",
	],
}


static func clip_id(key: StringName, index: int) -> StringName:
	return key if LINES[key].size() == 1 else StringName("%s_%d" % [key, index])
