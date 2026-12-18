extends PanelContainer

const BoardArt = preload("res://scripts/ui/board_art.gd")
const GameManager = preload("res://scripts/game/game_manager.gd")
const SyncedContinueBar = preload("res://scripts/ui/synced_continue_bar.gd")

# Roman-themed election panel with three sections:
# Top: nomination info / header
# Middle: voting cards
# Bottom: election result + continue

const COLOR_GOLD = Color("812916")
const COLOR_CREAM = Color("392215")
const COLOR_RED = Color(0.85, 0.15, 0.1, 1)
const COLOR_GREEN = Color("145736")
const COLOR_DIM = Color("64402b")

var game_manager = null

# Section containers
var _top_section: VBoxContainer
var _middle_section: VBoxContainer
var _bottom_section: VBoxContainer
var _sep1: HSeparator
var _sep2: HSeparator
var _middle_content: VBoxContainer
var _bottom_content: VBoxContainer

# Content refs
var _header_label: Label
var _consul_label: Label
var _nominee_label: Label
var _instruction_label: Label
var _nominee_btn_container: VBoxContainer
## Offline: use game_manager.hotseat_viewer_seat (shared with policy secrecy UI).
var _hotseat_ai_nominate_attempted: bool = false
var _last_device_row_key: String = ""
var _ballot_seat := -1
var _voter_grid: HBoxContainer
var _result_label: Label
var _result_breakdown: Label
var _synced_continue_bar: Node

# state tracking
var _last_vote_signature: String = ""
var _last_phase: String = ""
var _showing_result: bool = false
var _auto_resolve_queued: bool = false
var _result_reveal_played: bool = false
var _voting_reveal_played: bool = false

func _ready():
	add_theme_stylebox_override("panel", BoardArt.parchment(32))
	clip_contents = true

	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 0)
	margin.add_child(root)

	# ── Top Section: Header + Nomination ──
	_top_section = VBoxContainer.new()
	_top_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_top_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_section.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_section.add_theme_constant_override("separation", 10)
	root.add_child(_top_section)

	_header_label = _make_label("SENATE ELECTION", 40, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_top_section.add_child(_header_label)

	_consul_label = _make_label("Consul: —", 18, COLOR_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_top_section.add_child(_consul_label)

	_nominee_label = _make_label("", 23, COLOR_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_nominee_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nominee_label.custom_minimum_size = Vector2(520, 0)
	_top_section.add_child(_nominee_label)

	_nominee_btn_container = VBoxContainer.new()
	_nominee_btn_container.add_theme_constant_override("separation", 8)
	_top_section.add_child(_nominee_btn_container)

	# ── Separator 1 ──
	_sep1 = HSeparator.new()
	root.add_child(_sep1)

	# ── Middle Section: Voting ──
	_middle_section = VBoxContainer.new()
	_middle_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_middle_section.alignment = BoxContainer.ALIGNMENT_CENTER
	_middle_section.add_theme_constant_override("separation", 0)
	root.add_child(_middle_section)

	_middle_content = VBoxContainer.new()
	_middle_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_middle_content.add_theme_constant_override("separation", 10)
	_middle_content.visible = false
	_middle_section.add_child(_middle_content)

	_instruction_label = _make_label("Citizens of Rome, cast your votes!", 18, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction_label.custom_minimum_size = Vector2(560, 0)
	_middle_content.add_child(_instruction_label)

	_voter_grid = HBoxContainer.new()
	_voter_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voter_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	_voter_grid.add_theme_constant_override("separation", 12)
	_middle_content.add_child(_voter_grid)

	# ── Separator 2 ──
	_sep2 = HSeparator.new()
	_sep2.visible = false
	root.add_child(_sep2)

	# ── Bottom Section: Result ──
	_bottom_section = VBoxContainer.new()
	_bottom_section.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bottom_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_section.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bottom_section.add_theme_constant_override("separation", 0)
	root.add_child(_bottom_section)

	_bottom_content = VBoxContainer.new()
	_bottom_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_content.add_theme_constant_override("separation", 10)
	_bottom_content.visible = false
	_bottom_section.add_child(_bottom_content)

	_result_label = _make_label("", 26, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_bottom_content.add_child(_result_label)

	_result_breakdown = _make_label("", 16, COLOR_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_result_breakdown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bottom_content.add_child(_result_breakdown)

	_synced_continue_bar = SyncedContinueBar.new()
	_synced_continue_bar.expected_gate_kind = GameManager.CONTINUE_GATE_ELECTION_RESULT
	_bottom_content.add_child(_synced_continue_bar)

func is_showing_result() -> bool:
	return _showing_result

func _process(_delta):
	if not game_manager:
		return
	if _synced_continue_bar and _synced_continue_bar.game_manager != game_manager:
		_synced_continue_bar.game_manager = game_manager
	var state = game_manager.state
	if not state:
		return
	if state.game_phase != "election":
		if _showing_result:
			_showing_result = false
			if _synced_continue_bar and _synced_continue_bar.has_method("reset_local_state"):
				_synced_continue_bar.reset_local_state()
		return
	if state.game_phase == "election" and state.auto_election_award_active and _is_election_resolved(state) and not _showing_result:
		_show_auto_election_result(state)
	if state.game_phase == "election" and not state.auto_election_award_active and _is_election_resolved(state) and not _showing_result:
		_enter_election_result_overlay()
	if _showing_result:
		_update_result(state)
		return
	_middle_section.visible = state.election_nominee_index >= 0
	_sep1.visible = _middle_section.visible
	_update_consul_info(state)
	_update_nominee(state)
	_update_voting(state)
	_update_result(state)

func _update_consul_info(state) -> void:
	var consul = state.players[state.current_consul_index]
	_consul_label.text = "Consul: %s" % _player_name(consul.player_id)

func _update_nominee(state) -> void:
	if state.election_nominee_index < 0:
		_nominee_label.text = _format_nomination_phase_message(state)
		_middle_content.visible = false
		_bottom_content.visible = false
		_voting_reveal_played = false
		if game_manager.is_online_game():
			_clear_hotseat_device_row()
		else:
			if state.players[state.current_consul_index].is_ai:
				_clear_hotseat_device_row()
				if not _hotseat_ai_nominate_attempted:
					_hotseat_ai_nominate_attempted = true
					game_manager.auto_select_ai_nominee()
			else:
				_sync_hotseat_device_row(state)
	else:
		_clear_hotseat_device_row()
		var nominee = state.players[state.election_nominee_index]
		_nominee_label.text = "Elect %s as co-consul?" % _player_name(nominee.player_id)

func can_nominate(state) -> bool:
	if state.election_nominee_index >= 0:
		return false
	if state.players[state.current_consul_index].is_ai:
		return false
	var eff: int = _effective_device_seat()
	if eff < 0 or eff >= state.players.size():
		return false
	if state.players[eff].is_dead:
		return false
	return eff == state.current_consul_index

func _effective_device_seat() -> int:
	if game_manager.is_online_game():
		return game_manager.get_local_seat()
	if game_manager:
		return game_manager.hotseat_viewer_seat
	return -1

func _format_nomination_phase_message(state) -> String:
	var consul_name: String = _player_name(state.current_consul_index)
	var candidates: Array = game_manager.get_nominee_candidates()
	var name_parts: Array = []
	for idx in candidates:
		name_parts.append(_player_name(idx))
	var pool: String = ", ".join(name_parts) if name_parts.size() > 0 else "— none eligible —"

	if state.players[state.current_consul_index].is_ai:
		return "The consul %s weighs the Senate.\nThose who may stand as co-consul: %s." % [consul_name, pool]

	var is_online: bool = game_manager.is_online_game()
	var holder: int = game_manager.get_local_seat() if is_online else (game_manager.hotseat_viewer_seat if game_manager else -1)

	if is_online:
		if holder < 0:
			return "Consul: %s.\nEligible representatives: %s." % [consul_name, pool]
		if holder == state.current_consul_index:
			return "Consul %s — the floor is yours.\nSelect a portrait to nominate one of these senators: %s." % [consul_name, pool]
		return "Consul: %s.\nEligible: %s.\nThe Curia waits — only the consul nominates; you will vote when the ballot opens." % [consul_name, pool]

	if holder < 0:
		return "Consul: %s.\nEligible co-consuls: %s.\nWho holds the device? Touch your name below, then pass it to the consul." % [consul_name, pool]
	if holder == state.current_consul_index:
		return "Consul %s — the ivory seat speaks through you.\nEligible: %s.\nChoose a highlighted portrait on either side." % [consul_name, pool]
	return "Consul: %s.\nEligible: %s.\nYou are seated as %s — hand the device to Consul %s so they may nominate." % [consul_name, pool, _player_name(holder), consul_name]

func _sync_hotseat_device_row(state) -> void:
	if game_manager.is_online_game() or state.election_nominee_index >= 0:
		return
	if state.players[state.current_consul_index].is_ai:
		return
	var key_parts: Array = []
	for i in range(state.players.size()):
		if not state.players[i].is_dead:
			key_parts.append(str(i))
	var row_key: String = "|".join(key_parts) + "@" + str(game_manager.hotseat_viewer_seat if game_manager else -1)
	if row_key == _last_device_row_key and _nominee_btn_container.get_node_or_null("HotseatDeviceHolderRow"):
		return
	_clear_hotseat_device_row()
	_last_device_row_key = row_key

	var row = HBoxContainer.new()
	row.name = "HotseatDeviceHolderRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)

	var hint = Label.new()
	hint.text = "Who holds the device?"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", COLOR_DIM)
	row.add_child(hint)

	for i in range(state.players.size()):
		if state.players[i].is_dead:
			continue
		var b = Button.new()
		b.text = _player_name(i)
		b.clip_text = true
		b.custom_minimum_size.x = 104
		b.tooltip_text = b.text
		if i == (game_manager.hotseat_viewer_seat if game_manager else -1):
			b.modulate = Color(1.1, 1.05, 0.85, 1)
		b.pressed.connect(_on_hotseat_device_seat_pressed.bind(i))
		row.add_child(b)

	_nominee_btn_container.add_child(row)

func _on_hotseat_device_seat_pressed(seat: int) -> void:
	if game_manager:
		game_manager.hotseat_viewer_seat = seat
	_last_device_row_key = ""

func _clear_hotseat_device_row() -> void:
	var row = _nominee_btn_container.get_node_or_null("HotseatDeviceHolderRow")
	if row:
		_nominee_btn_container.remove_child(row)
		row.queue_free()
	_last_device_row_key = ""

func _update_voting(state) -> void:
	if state.election_nominee_index < 0:
		return
	if not _middle_content.visible:
		_middle_content.visible = true
		if not _voting_reveal_played:
			_play_voting_reveal_animation()

	var sig = ""
	for v in state.election_vote_inputs:
		sig += str(v) + ","
	if sig == _last_vote_signature and _last_phase == state.game_phase:
		return
	_last_vote_signature = sig
	_last_phase = state.game_phase

	for child in _voter_grid.get_children():
		child.queue_free()

	if game_manager.is_online_game():
		_instruction_label.text = "Cast your vote, senator — Yea or Nay before the Curia."
	else:
		_instruction_label.text = "Citizens of Rome, cast your votes!"

	var all_humans_voted = game_manager.are_human_player_election_votes_complete()
	var all_voted = game_manager.are_election_votes_complete()
	var election_resolved = state.election_votes_yes.size() > 0 or state.election_votes_no.size() > 0

	var local_seat := -1
	if game_manager.is_online_game():
		local_seat = game_manager.get_local_seat()
		if local_seat >= 0 and local_seat < state.players.size():
			if state.players[local_seat].is_dead:
				var dead_note = Label.new()
				dead_note.text = "You hold no ballot — Rome does not call the dead to vote."
				dead_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				dead_note.add_theme_font_size_override("font_size", 18)
				dead_note.add_theme_color_override("font_color", COLOR_DIM)
				dead_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				dead_note.custom_minimum_size = Vector2(400, 0)
				_voter_grid.add_child(dead_note)
				return
			if not game_manager.is_player_election_vote_required(local_seat):
				var silence_note = Label.new()
				silence_note.text = "The Senate has stripped your ballot this round. You cannot vote."
				silence_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				silence_note.add_theme_font_size_override("font_size", 18)
				silence_note.add_theme_color_override("font_color", COLOR_DIM)
				silence_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				silence_note.custom_minimum_size = Vector2(400, 0)
				_voter_grid.add_child(silence_note)
				return
		else:
			var wait_label = Label.new()
			wait_label.text = "Waiting for seat assignment…"
			wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			wait_label.add_theme_font_size_override("font_size", 18)
			wait_label.add_theme_color_override("font_color", COLOR_DIM)
			_voter_grid.add_child(wait_label)
			return

	var eligible: Array = []
	var voted := 0
	for i in range(state.players.size()):
		if game_manager.is_player_election_vote_required(i):
			eligible.append(i)
			if state.election_vote_inputs[i] != -1:
				voted += 1
	_instruction_label.text = "%d of %d voted" % [voted, eligible.size()]
	if not election_resolved and not eligible.is_empty():
		var ballot := VBoxContainer.new()
		ballot.add_theme_constant_override("separation", 14)
		_voter_grid.add_child(ballot)
		if game_manager.is_online_game():
			_ballot_seat = local_seat
		else:
			if not eligible.has(_ballot_seat):
				_ballot_seat = eligible[0]
				for i in eligible:
					if state.election_vote_inputs[i] == -1:
						_ballot_seat = i
						break
			var seats := HBoxContainer.new()
			seats.alignment = BoxContainer.ALIGNMENT_CENTER
			ballot.add_child(seats)
			for i in eligible:
				var seat := Button.new()
				seat.text = _player_name(i)
				if i == _ballot_seat:
					seat.modulate = Color(1.5, 1.4, 1.2)
				seat.clip_text = true
				seat.custom_minimum_size.x = 118
				seat.tooltip_text = seat.text
				seat.pressed.connect(_select_ballot.bind(i))
				seats.add_child(seat)
		var prompt := "Voting as %s" % _player_name(_ballot_seat)
		if state.election_vote_inputs[_ballot_seat] != -1:
			prompt += "  /  Vote recorded"
		var voter := _make_label(prompt, 21, COLOR_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		ballot.add_child(voter)
		var choices := HBoxContainer.new()
		choices.alignment = BoxContainer.ALIGNMENT_CENTER
		choices.add_theme_constant_override("separation", 24)
		ballot.add_child(choices)
		for yes in [true, false]:
			var choice := Button.new()
			choice.text = "YES" if yes else "NO"
			choice.custom_minimum_size = Vector2(242, 76)
			choice.add_theme_font_size_override("font_size", 30)
			var enamel := get_theme_stylebox("normal", "Button").duplicate() as StyleBoxFlat
			enamel.bg_color = Color("114a34") if yes else Color("821e17")
			enamel.set_border_width_all(3)
			choice.add_theme_stylebox_override("normal", enamel)
			var highlight := enamel.duplicate() as StyleBoxFlat
			highlight.bg_color = enamel.bg_color.lightened(0.12)
			highlight.border_color = Color("ffce69")
			choice.add_theme_stylebox_override("hover", highlight)
			choice.pressed.connect(_cast_ballot.bind(_ballot_seat, yes))
			choices.add_child(choice)

	var ready_to_tally: bool = all_humans_voted if game_manager.is_online_game() else all_voted
	if ready_to_tally and not election_resolved and not _auto_resolve_queued and not _showing_result:
		if game_manager.is_online_game():
			var nm = get_node_or_null("/root/NetworkManager")
			if nm and nm.is_host():
				_auto_resolve_queued = true
				call_deferred("_resolve_election_and_show_result")
		else:
			_auto_resolve_queued = true
			call_deferred("_resolve_election_and_show_result")

func _update_result(state) -> void:
	var election_resolved = state.election_votes_yes.size() > 0 or state.election_votes_no.size() > 0
	if not election_resolved:
		_bottom_content.visible = false
		_result_reveal_played = false
		return

	_bottom_content.visible = true
	if state.election_passed:
		_result_label.text = "Election successful"
		_result_label.add_theme_color_override("font_color", COLOR_GREEN)
	else:
		_result_label.text = "Election unsuccessful"
		_result_label.add_theme_color_override("font_color", COLOR_RED)

	var yes_names = []
	for pid in state.election_votes_yes:
		yes_names.append(_player_name(pid))
	var no_names = []
	for pid in state.election_votes_no:
		no_names.append(_player_name(pid))
	var yes_str = ", ".join(yes_names) if yes_names.size() > 0 else "none"
	var no_str = ", ".join(no_names) if no_names.size() > 0 else "none"
	var transition_text = _build_transition_text(state)
	var details = "%s\n\nYea: %s\nNay: %s" % [transition_text, yes_str, no_str]
	_result_breakdown.text = details

func _build_transition_text(state) -> String:
	var consul_name = _player_name(state.current_consul_index)
	var nominee_name = _player_name(state.election_nominee_index)
	if state.auto_election_award_active:
		return "Plebeian influence reached 6. %s names %s co-consul, and the senate yields without a vote." % [consul_name, nominee_name]
	if state.election_passed:
		var co_consul_name = _player_name(state.current_co_consul_index) if state.current_co_consul_index >= 0 else nominee_name
		return "%s and %s step into power as consul and co-consul." % [consul_name, co_consul_name]
	return "%s and %s do not gain power. The senate rejects their rise this round." % [consul_name, nominee_name]

func _is_election_resolved(state) -> bool:
	return state.election_votes_yes.size() > 0 or state.election_votes_no.size() > 0

func _enter_election_result_overlay() -> void:
	if _showing_result:
		return
	if not game_manager or not game_manager.state:
		return
	var st = game_manager.state
	_showing_result = true
	_last_vote_signature = ""
	_result_reveal_played = false
	_update_voting(st)
	_update_result(st)
	_play_result_reveal_animation()

func _show_auto_election_result(state) -> void:
	_showing_result = true
	_clear_hotseat_device_row()
	_middle_content.visible = false
	_bottom_content.visible = true
	_last_vote_signature = ""
	_update_result(state)
	_play_result_reveal_animation()

func reset_panel() -> void:
	_ballot_seat = -1
	_last_vote_signature = ""
	_last_phase = ""
	_showing_result = false
	_auto_resolve_queued = false
	_result_reveal_played = false
	_voting_reveal_played = false
	_hotseat_ai_nominate_attempted = false
	_last_device_row_key = ""
	if _synced_continue_bar and _synced_continue_bar.has_method("reset_local_state"):
		_synced_continue_bar.reset_local_state()
	_middle_content.visible = false
	_middle_content.modulate = Color(1, 1, 1, 1)
	_bottom_content.visible = false
	_bottom_content.modulate = Color(1, 1, 1, 1)
	_clear_hotseat_device_row()
	for child in _voter_grid.get_children():
		child.queue_free()

# --- callbacks ---

func nominate_from_board(nominee_index: int) -> void:
	if _showing_result:
		return
	if game_manager and game_manager.state and _is_election_resolved(game_manager.state):
		return
	var st = game_manager.state
	if st.game_phase != "election" or not can_nominate(st) or not game_manager.get_nominee_candidates().has(nominee_index):
		return
	if game_manager.is_online_game():
		game_manager.rpc_select_nominee.rpc_id(1, nominee_index)
	else:
		game_manager.select_election_nominee(nominee_index)

func _select_ballot(seat: int) -> void:
	_ballot_seat = seat
	_last_vote_signature = ""

func _cast_ballot(seat: int, yes: bool) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_submit_my_election_vote.rpc_id(1, yes)
	else:
		game_manager.set_election_vote(seat, yes)
		_select_ballot(-1)

func _resolve_election_and_show_result() -> void:
	_auto_resolve_queued = false
	if not game_manager or not game_manager.state:
		return
	var state = game_manager.state
	if state.game_phase != "election":
		return
	var election_resolved = state.election_votes_yes.size() > 0 or state.election_votes_no.size() > 0
	if election_resolved:
		return
	if game_manager.is_online_game():
		if not game_manager.are_human_player_election_votes_complete():
			return
		var nm = get_node_or_null("/root/NetworkManager")
		if nm == null or not nm.is_host():
			return
		game_manager.rpc_resolve_election_tally.rpc_id(1)
		return
	if not game_manager.are_election_votes_complete():
		return
	if game_manager.resolve_election_tally_if_ready():
		_enter_election_result_overlay()

func _play_result_reveal_animation() -> void:
	if not _bottom_content or _result_reveal_played:
		return
	_result_reveal_played = true
	_bottom_content.modulate = Color(1, 1, 1, 0)
	var tween = create_tween()
	tween.tween_property(_bottom_content, "modulate:a", 1.0, 0.50).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _play_voting_reveal_animation() -> void:
	if not _middle_content:
		return
	_voting_reveal_played = true
	_middle_content.modulate = Color(1, 1, 1, 0)
	var tween = create_tween()
	tween.tween_property(_middle_content, "modulate:a", 1.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

# --- helpers ---

func _make_label(text: String, font_size: int, color: Color, align: int) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _player_name(player_id: int) -> String:
	return game_manager.get_player_name(player_id)
