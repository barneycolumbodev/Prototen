extends "res://tests/scene/survival_fixture.gd"


func test_gunman_engages_the_nearer_hacked_unit_then_reacquires_the_operator() -> void:
	var gunner := spawn("gunman")
	gunner.config = gunner.config.duplicate() as EnemyConfig
	gunner.config.aim_error_deg = 0.0
	var bot := HunterKiller.spawn(room, squad, Vector3(3, 0, 7), HunterKiller.AIR_ROLE)
	bot.set_physics_process(false)
	assert_true(bot.hack(1, 10.0))
	await wait_physics_frames(3)
	gunner._update_perception(1.0)
	assert_eq(gunner.combat_target(), bot)
	assert_eq(gunner.last_known, bot.global_position)
	var hp := player.health
	var armor := bot.health
	gunner._act(0.1)
	await wait_physics_frames(2)
	assert_lt(bot.health, armor)
	assert_eq(player.health, hp)
	bot.end_hack()
	gunner._update_perception(0.15)
	assert_eq(gunner.combat_target(), player)


func test_hatchet_and_dog_hit_the_piloted_chassis_only() -> void:
	var bot := HunterKiller.spawn(room, squad, Vector3(2, 0, 7))
	bot.set_physics_process(false)
	var man := spawn("hatchet_man", bot.global_position + Vector3.BACK * 1.2)
	var dog := AttackDog.new()
	dog.player = player
	room.add_child(dog)
	dog.global_position = bot.global_position + Vector3.LEFT
	dog.face(PI * 0.5)
	dog.set_physics_process(false)
	var hp := player.health
	assert_true(bot.hack(2, 10.0))
	await wait_physics_frames(3)
	var armor := bot.health
	man._update_perception(1.0)
	assert_eq(man.combat_target(), bot)
	man.melee.act(0.01)
	man.melee.act(man.config.melee_windup)
	assert_lt(bot.health, armor)
	armor = bot.health
	dog._physics_process(0.01)
	dog._physics_process(dog.config.bite_at)
	assert_eq(dog.bites, 1)
	assert_lt(bot.health, armor)
	assert_eq(player.health, hp)
	bot.end_hack()
