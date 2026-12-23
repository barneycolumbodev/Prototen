extends GutTest
## The first minute of a fresh install (docs/polish-plan.md F2): it never
## stands in the way of a test or a capture, every page can be skipped, and
## it shows once.

var screen: SetupScreen
var _was: Array[int] = []


func before_each() -> void:
	TutorialStore.clear_for_tests()
	_was = [Settings.brightness, Settings.gore_level]
	screen = SetupScreen.new()
	add_child_autofree(screen)
	watch_signals(screen)


func after_each() -> void:
	Settings.brightness = _was[0]
	Settings.gore_level = _was[1]
	Settings.apply()
	TutorialStore.clear_for_tests()


func _press(action: StringName) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	screen._input(e)


func test_never_opens_under_tests_or_captures() -> void:
	assert_true(TutorialStore.is_fresh(), "nothing seen yet")
	assert_false(SetupScreen.wanted(), "but this run isn't a player's")


func test_a_walks_through_it_and_ends_in_boot_camp() -> void:
	_press(&"ui_right")
	assert_eq(Settings.brightness, mini(_was[0] + 1, 7), "right raises the brightness")
	assert_almost_eq(screen._picture.modulate.r, Settings.brightness_gain(), 0.001, "on the picture at once")
	for page: int in SetupScreen.TITLES.size() - 1:
		assert_eq(screen._title.text, SetupScreen.TITLES[page])
		_press(&"ui_accept")
	_press(&"ui_cancel")
	assert_eq(screen._title.text, "CONTROLLER", "B goes back a page")
	_press(&"ui_accept")
	_press(&"ui_accept")
	assert_signal_emitted_with_parameters(screen, "finished", [true])
	assert_true(TutorialStore.seen(SetupScreen.SEEN), "never again on its own")


func test_y_skips_the_rest() -> void:
	_press(&"switch_weapon")
	assert_signal_emitted_with_parameters(screen, "finished", [false])
	assert_true(TutorialStore.seen(SetupScreen.SEEN))
	assert_false(TutorialStore.is_fresh())
