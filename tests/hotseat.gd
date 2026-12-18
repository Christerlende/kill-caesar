extends SceneTree
# Run with godot --headless --fixed-fps 60 --script res://tests/hotseat.gd

func _initialize() -> void:
	call_deferred("_run")

func _frames(count := 6) -> void:
	for i in count:
		await process_frame

func _press(label: String) -> void:
	for button in current_scene.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.text == label:
			button.pressed.emit()
			await _frames()
			return
	push_error("Missing active button: " + label)
	quit(1)
	await process_frame

func _run() -> void:
	root.size = Vector2i(1600, 900)
	change_scene_to_file("res://scenes/ui/pre_game_setup.tscn")
	await scene_changed
	var setup = current_scene
	for i in 6:
		setup.name_input.text = "Senator %d" % i
		setup.name_confirm_button.pressed.emit()
		await _frames(130)
		setup.reveal_ready_button.pressed.emit()
	await scene_changed
	await _frames(300)
	var game = current_scene
	var state = game.state
	var ui = game.get_node("GameUI")
	await _press(game.get_player_name(state.current_consul_index))
	var nominee = game.get_nominee_candidates()[0]
	if ui._cards[nominee].disabled:
		push_error("Cannot nominate")
		quit(1)
		return
	ui._cards[nominee].pressed.emit()
	await _frames()
	for i in 6:
		await _press("YES")
	await _press("Continue")
	for seat in [state.current_consul_index, nominee]:
		await _press("Show my policies")
		if game.get_policy_viewer_seat() != seat:
			push_error("Wrong policy holder")
			quit(1)
			return
		await _press("Remove")
		await _press("Confirm Discard")
	await _press("Continue")
	for i in 6:
		await _press("Pass to Senator %d  /  Start private vote" % i)
		await _press("+")
		await _press("Render Tribute")
	if state.spending_option_a_total != 6 or state.spending_option_b_total != 0:
		push_error("Wrong spending totals")
		quit(1)
		return
	await _press("Continue")
	if state.game_phase != "result":
		push_error("Expected results")
		quit(1)
		return
	print("PASS: hotseat election, two discards and six private payments")
	quit()
