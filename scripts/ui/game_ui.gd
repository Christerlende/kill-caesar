extends Control

const ROME_COLLAPSE_WINNER: String = "collapse"
const GM = preload("res://scripts/game/game_manager.gd")
const SyncedContinueBar = preload("res://scripts/ui/synced_continue_bar.gd")

var game_manager
var round_label: Label
var influence_label: Label
var consul_label: Label
var phase_overview_container: VBoxContainer
var round_phase_strip: HBoxContainer
var nominee_buttons_container: HBoxContainer
var election_votes_container: VBoxContainer
var policy_discard_buttons_container: HBoxContainer
var spending_controls_container: VBoxContainer
var player_purses_label: Label
var gold_gain_label: Label
var phase_info_label: Label
var next_button: Button
var patrician_influence_bar: HBoxContainer
var plebeian_influence_bar: HBoxContainer
var patrician_influence_value_label: Label
var plebeian_influence_value_label: Label
var _nominee_ui_key: String = ""
var _vote_ui_key: String = ""
var _policy_ui_key: String = ""
var _spending_ui_key: String = ""
var _spend_selected_option: String = "A"
var _spend_amount_draft: int = 0
var _spend_player_id_draft: int = -1
var _last_seen_round: int = -1
var _round_transition_message: String = ""
var _round_transition_time_left: float = 0.0
var election_panel = null
var policy_panel = null
var spending_panel = null
var result_panel = null
var round_start_panel = null
var greed_panel = null
var award_panel = null
var info_panel = null
var assassination_tokens_panel = null
var _was_election_panel_active: bool = false
var _was_policy_panel_active: bool = false
var _was_spending_panel_active: bool = false
var _was_result_panel_active: bool = false
var _was_round_start_panel_active: bool = false
var _was_greed_panel_active: bool = false
var _was_award_panel_active: bool = false
var _collapse_endgame_started: bool = false
var _prev_game_phase_for_election_reset: String = ""

var _chaos_hud_row: HBoxContainer
var _chaos_hint_label: Label
var _chaos_square_panels: Array = []
var _chaos_square_styles: Array = []
var _influence_tooltip_panel: PanelContainer
var _influence_tooltip_label: Label
var _hovered_influence_marker: Control = null

const SIDE_SPACE := 340.0
const ACTION_PANEL_OFFSET_TOP := 262.0
const ACTION_PANEL_OFFSET_BOTTOM := -76.0
const SenatorCard = preload("res://scripts/ui/senator_card.gd")
var _cards: Array[SenatorCard] = []
var _private_button := Button.new()
var _board_key := ""
var _private_viewer := -1
var _shade := ColorRect.new()
const INFLUENCE_SEGMENT_HEIGHT: float = 24.0
const INFLUENCE_MILESTONES: Array = [2, 4, 6]
const INFLUENCE_MARKER_HOVER_PAD: float = 8.0
const CLAIM_DEVICE_PURSE: String = "Claim your seat (Who holds the device?) to see your purse."
const CLAIM_DEVICE_GOLD: String = "Claim your seat (Who holds the device?) to see your income here."

func _ready():
	# determine game manager reference
	if get_parent() and get_parent().has_method("start_round"):
		game_manager = get_parent()
	else:
		var scene = get_tree().get_current_scene()
		# if the root scene is a Window wrapper, look for a child named "Game"
		if scene.has_node("Game"):
			game_manager = scene.get_node("Game")
		else:
			game_manager = scene
	print("game_manager is", game_manager, "class", game_manager.get_class())

	# grab persistent HUD elements first
	var top_hud_panel = get_node_or_null("TopHudPanel")
	if top_hud_panel:
		top_hud_panel.clip_contents = false

	round_label = get_node_or_null("TopHudPanel/HudMargin/HudVBox/HudTopRow/RoundLabel")
	influence_label = get_node_or_null("TopHudPanel/HudMargin/HudVBox/HudTopRow/InfluenceLabel")
	consul_label = get_node_or_null("TopHudPanel/HudMargin/HudVBox/HudTopRow/ConsulLabel")
	phase_overview_container = get_node_or_null("TopHudPanel/HudMargin/HudVBox/PhaseOverviewContainer")
	if phase_overview_container:
		round_phase_strip = phase_overview_container.get_node_or_null("RoundPhaseStrip")
	patrician_influence_bar = get_node_or_null("TopHudPanel/HudMargin/HudVBox/InfluenceBarsRow/PatricianBarBox/PatricianBarValueRow/PatricianInfluenceBar")
	plebeian_influence_bar = get_node_or_null("TopHudPanel/HudMargin/HudVBox/InfluenceBarsRow/PlebeianBarBox/PlebeianBarValueRow/PlebeianInfluenceBar")
	patrician_influence_value_label = get_node_or_null("TopHudPanel/HudMargin/HudVBox/InfluenceBarsRow/PatricianBarBox/PatricianBarValueRow/PatricianInfluenceValue")
	plebeian_influence_value_label = get_node_or_null("TopHudPanel/HudMargin/HudVBox/InfluenceBarsRow/PlebeianBarBox/PlebeianBarValueRow/PlebeianInfluenceValue")

	# fallback to legacy nodes if HUD nodes are unavailable
	if not round_label:
		round_label = $VBoxContainer.get_node_or_null("RoundLabel")
	if not influence_label:
		influence_label = $VBoxContainer.get_node_or_null("InfluenceLabel")
	if not consul_label:
		consul_label = $VBoxContainer.get_node_or_null("ConsulLabel")

	# grab legacy/main control containers
	nominee_buttons_container = $VBoxContainer.get_node_or_null("NomineeButtonsContainer")
	election_votes_container = $VBoxContainer.get_node_or_null("ElectionVotesContainer")
	policy_discard_buttons_container = $VBoxContainer.get_node_or_null("PolicyDiscardButtonsContainer")
	spending_controls_container = $VBoxContainer.get_node_or_null("SpendingControlsContainer")
	player_purses_label = get_node_or_null("HiddenInfoPanel/HiddenInfoMargin/HiddenInfoRow/HiddenInfoLabel")
	gold_gain_label = get_node_or_null("HiddenInfoPanel/HiddenInfoMargin/HiddenInfoRow/GoldGainLabel")
	if not player_purses_label:
		player_purses_label = $VBoxContainer.get_node_or_null("PlayerPursesLabel")
	phase_info_label = $VBoxContainer.get_node_or_null("PhaseInfoLabel")
	next_button = $VBoxContainer.get_node_or_null("NextButton")
	print("labels:", round_label, influence_label, consul_label, phase_overview_container, nominee_buttons_container, election_votes_container, policy_discard_buttons_container, spending_controls_container, player_purses_label, phase_info_label, "button", next_button)

	# hide legacy duplicated labels when persistent HUD is available
	var legacy_round = $VBoxContainer.get_node_or_null("RoundLabel")
	if legacy_round and legacy_round != round_label:
		legacy_round.visible = false
	var legacy_influence = $VBoxContainer.get_node_or_null("InfluenceLabel")
	if legacy_influence and legacy_influence != influence_label:
		legacy_influence.visible = false
	var legacy_consul = $VBoxContainer.get_node_or_null("ConsulLabel")
	if legacy_consul and legacy_consul != consul_label:
		legacy_consul.visible = false
	var legacy_actor = $VBoxContainer.get_node_or_null("ActorPromptLabel")
	if legacy_actor:
		legacy_actor.visible = false
	var legacy_hidden = $VBoxContainer.get_node_or_null("PlayerPursesLabel")
	if legacy_hidden and legacy_hidden != player_purses_label:
		legacy_hidden.visible = false

	# debug: list children
	print("GameUI children:", get_children())
	for c in get_children():
		print("  child", c.name, "type", c.get_class())

	# connect election panel
	election_panel = get_node_or_null("ElectionPanel")
	if election_panel:
		election_panel.game_manager = game_manager
		_apply_action_panel_frame(election_panel)
		election_panel.visible = false

	# connect policy panel
	policy_panel = get_node_or_null("PolicyPanel")
	if policy_panel:
		policy_panel.game_manager = game_manager
		_apply_action_panel_frame(policy_panel)
		policy_panel.visible = false

	# connect spending panel
	spending_panel = get_node_or_null("SpendingPanel")
	if spending_panel:
		spending_panel.game_manager = game_manager
		_apply_action_panel_frame(spending_panel)
		spending_panel.visible = false

	# connect result panel
	result_panel = get_node_or_null("ResultPanel")
	if result_panel:
		result_panel.game_manager = game_manager
		_apply_action_panel_frame(result_panel)
		result_panel.visible = false

	# connect round start panel (full screen overlay)
	round_start_panel = get_node_or_null("RoundStartPanel")
	if round_start_panel:
		round_start_panel.game_manager = game_manager
		_apply_action_panel_frame(round_start_panel)
		round_start_panel.visible = false

	greed_panel = get_node_or_null("GreedPanel")
	if greed_panel:
		greed_panel.game_manager = game_manager
		_apply_action_panel_frame(greed_panel)
		greed_panel.visible = false

	award_panel = get_node_or_null("AwardPanel")
	if award_panel:
		award_panel.game_manager = game_manager
		_apply_action_panel_frame(award_panel)
		award_panel.visible = false

	# connect info panel (left sidebar)
	info_panel = get_node_or_null("InfoPanel")
	if info_panel:
		info_panel.game_manager = game_manager

	# create assassination tokens panel (dynamically)
	assassination_tokens_panel = preload("res://scripts/ui/assassination_tokens_panel.gd").new()
	assassination_tokens_panel.game_manager = game_manager
	assassination_tokens_panel.set_viewing_player(0)  # Default to player 0, updated per turn
	assassination_tokens_panel.visible = false
	if info_panel and info_panel.has_method("set_lower_sidebar_panel"):
		info_panel.set_lower_sidebar_panel(assassination_tokens_panel)
	else:
		add_child(assassination_tokens_panel)

	# hide legacy bottom info panel
	var hidden_info_panel = get_node_or_null("HiddenInfoPanel")
	if hidden_info_panel:
		hidden_info_panel.visible = false

	# connect button if available
	if next_button:
		next_button.connect("pressed", Callable(self, "_on_NextButton_pressed"))
		next_button.visible = false
	else:
		print("next_button is null")
	if phase_info_label:
		phase_info_label.visible = false

	_apply_influence_bar_styles()
	_build_chaos_counter_hud()
	_build_influence_tooltip_popup()
	_build_senate()

func _apply_influence_bar_styles() -> void:
	if not patrician_influence_bar or not plebeian_influence_bar:
		return

	var influence_target = max(1, game_manager.influence_to_win)
	_ensure_influence_segments(patrician_influence_bar, influence_target, true)
	_ensure_influence_segments(plebeian_influence_bar, influence_target, false)

func _ensure_influence_segments(bar: HBoxContainer, segment_count: int, is_patrician: bool) -> void:
	var expected_children = segment_count + _milestone_count_for_target(segment_count)
	if bar.get_child_count() == expected_children and bar.get_child_count() > 0 and bar.get_child(0).has_meta("influence_segment_index"):
		return
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()
	for i in range(segment_count):
		var segment = PanelContainer.new()
		segment.custom_minimum_size = Vector2(INFLUENCE_SEGMENT_HEIGHT, INFLUENCE_SEGMENT_HEIGHT)
		segment.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		segment.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		segment.set_meta("influence_segment_index", i)
		bar.add_child(segment)
		var threshold = i + 1
		if INFLUENCE_MILESTONES.has(threshold) and threshold < segment_count:
			var marker = PanelContainer.new()
			marker.custom_minimum_size = Vector2(6, INFLUENCE_SEGMENT_HEIGHT)
			marker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			marker.mouse_filter = Control.MOUSE_FILTER_STOP
			marker.tooltip_text = _influence_award_tooltip(is_patrician, threshold, false, false)
			marker.set_meta("influence_milestone_threshold", threshold)
			marker.set_meta("influence_milestone_is_patrician", is_patrician)
			marker.mouse_entered.connect(_on_influence_milestone_hovered.bind(marker))
			marker.mouse_exited.connect(_hide_influence_tooltip)
			bar.add_child(marker)

func _milestone_count_for_target(segment_count: int) -> int:
	var count = 0
	for threshold in INFLUENCE_MILESTONES:
		if threshold < segment_count:
			count += 1
	return count

func _update_influence_segments(bar: HBoxContainer, value: int, segment_count: int, fill_color: Color, is_patrician: bool) -> void:
	_ensure_influence_segments(bar, segment_count, is_patrician)
	for child in bar.get_children():
		if child.has_meta("influence_segment_index"):
			var i = int(child.get_meta("influence_segment_index"))
			var st = StyleBoxFlat.new()
			st.bg_color = fill_color if i < value else Color(0.12, 0.08, 0.06, 0.95)
			st.set_border_width_all(2)
			st.border_color = Color("dcb169")
			st.set_corner_radius_all(12)
			st.shadow_size = 3
			st.shadow_offset = Vector2(0, 2)
			child.add_theme_stylebox_override("panel", st)
		elif child.has_meta("influence_milestone_threshold"):
			var threshold = int(child.get_meta("influence_milestone_threshold"))
			var forfeited_list: Array = (
				game_manager.state.patrician_milestones_forfeited
				if is_patrician
				else game_manager.state.plebeian_milestones_forfeited
			) if game_manager and game_manager.state else []
			var is_forfeited: bool = value >= threshold and forfeited_list.has(threshold)
			var earned_bar: bool = value >= threshold and not is_forfeited
			child.tooltip_text = _influence_award_tooltip(is_patrician, threshold, earned_bar, is_forfeited)
			child.add_theme_stylebox_override("panel", _influence_milestone_style(earned_bar, is_forfeited))

func _influence_milestone_style(earned: bool, forfeited: bool) -> StyleBoxFlat:
	var st = StyleBoxFlat.new()
	if forfeited:
		st.bg_color = Color(0.38, 0.38, 0.42, 0.88)
		st.border_color = Color(0.58, 0.58, 0.62, 0.92)
	elif earned:
		st.bg_color = Color(1.0, 0.86, 0.24, 1.0)
		st.border_color = Color(1.0, 0.95, 0.58, 0.95)
	else:
		st.bg_color = Color(0.48, 0.38, 0.15, 0.72)
		st.border_color = Color(0.76, 0.62, 0.26, 0.75)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.corner_radius_top_left = 2
	st.corner_radius_top_right = 2
	st.corner_radius_bottom_left = 2
	st.corner_radius_bottom_right = 2
	return st

func _influence_award_tooltip(is_patrician: bool, threshold: int, reached: bool, is_forfeited: bool = false) -> String:
	var desc: String = ""
	if is_patrician:
		match threshold:
			2:
				desc = "Next consul removes two policies; the co-consul removes none."
			4:
				desc = "Consul may inspect one player's secret role."
			6:
				desc = "Consul must kill a player."
			_:
				desc = "Influence award."
	else:
		match threshold:
			2:
				desc = "Consul may inspect one player's secret role."
			4:
				desc = "Consul inspects two chosen roles, without knowing which player has which role."
			6:
				desc = "Next co-consul nomination is automatically approved."
			_:
				desc = "Influence award."
	if is_forfeited:
		return "At %d influence: %s\n\n(Lost — a policy milestone had already resolved first this round; decree influence crossed this band without a reward.)" % [threshold, desc]
	if reached:
		return desc
	return "At %d influence: %s" % [threshold, desc]

func _build_influence_tooltip_popup() -> void:
	_influence_tooltip_panel = PanelContainer.new()
	_influence_tooltip_panel.visible = false
	_influence_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_influence_tooltip_panel.z_index = 100
	var st = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.04, 0.03, 0.96)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color(0.95, 0.82, 0.25, 0.9)
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	_influence_tooltip_panel.add_theme_stylebox_override("panel", st)

	_influence_tooltip_label = Label.new()
	_influence_tooltip_label.custom_minimum_size = Vector2(260, 0)
	_influence_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_influence_tooltip_label.add_theme_font_size_override("font_size", 13)
	_influence_tooltip_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 1))
	_influence_tooltip_panel.add_child(_influence_tooltip_label)
	add_child(_influence_tooltip_panel)

func _on_influence_milestone_hovered(marker: Control) -> void:
	if not _influence_tooltip_panel or not _influence_tooltip_label:
		return
	_hovered_influence_marker = marker
	_show_influence_tooltip_for_marker(marker)

func _show_influence_tooltip_for_marker(marker: Control) -> void:
	if not _influence_tooltip_panel or not _influence_tooltip_label or not game_manager or not game_manager.state:
		return
	var threshold = int(marker.get_meta("influence_milestone_threshold", 0))
	var is_patrician = bool(marker.get_meta("influence_milestone_is_patrician", false))
	var current_value = game_manager.state.influence_patrician if is_patrician else game_manager.state.influence_plebian
	var forfeited_list: Array = (
		game_manager.state.patrician_milestones_forfeited
		if is_patrician
		else game_manager.state.plebeian_milestones_forfeited
	)
	var is_forfeited: bool = current_value >= threshold and forfeited_list.has(threshold)
	var reached_bar: bool = current_value >= threshold and not is_forfeited
	_influence_tooltip_label.text = _influence_award_tooltip(is_patrician, threshold, reached_bar, is_forfeited)
	_influence_tooltip_panel.visible = true
	_influence_tooltip_panel.reset_size()
	var marker_rect = marker.get_global_rect()
	_influence_tooltip_panel.global_position = marker_rect.position + Vector2(-120, marker_rect.size.y + 8)

func _hide_influence_tooltip() -> void:
	_hovered_influence_marker = null
	if _influence_tooltip_panel:
		_influence_tooltip_panel.visible = false

func _update_influence_tooltip_hover() -> void:
	var marker = _find_hovered_influence_marker()
	if marker:
		_hovered_influence_marker = marker
		_show_influence_tooltip_for_marker(marker)
	else:
		_hide_influence_tooltip()

func _find_hovered_influence_marker() -> Control:
	var mouse_pos = get_global_mouse_position()
	for bar in [patrician_influence_bar, plebeian_influence_bar]:
		if not bar:
			continue
		for child in bar.get_children():
			if not child.has_meta("influence_milestone_threshold"):
				continue
			var rect = child.get_global_rect()
			rect.position -= Vector2(INFLUENCE_MARKER_HOVER_PAD, INFLUENCE_MARKER_HOVER_PAD)
			rect.size += Vector2(INFLUENCE_MARKER_HOVER_PAD * 2.0, INFLUENCE_MARKER_HOVER_PAD * 2.0)
			if rect.has_point(mouse_pos):
				return child
	return null

func _build_chaos_counter_hud() -> void:
	var hud_vbox = get_node_or_null("TopHudPanel/HudMargin/HudVBox")
	if not hud_vbox or not game_manager:
		return
	var overview = phase_overview_container if phase_overview_container else hud_vbox.get_node_or_null("PhaseOverviewContainer")
	if not overview or overview.get_parent() != hud_vbox:
		return
	var insert_idx: int = overview.get_index()
	hud_vbox.remove_child(overview)

	_chaos_hud_row = HBoxContainer.new()
	_chaos_hud_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chaos_hud_row.add_theme_constant_override("separation", 10)
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chaos_hud_row.add_child(overview)

	var block = VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_SHRINK_END
	block.custom_minimum_size = Vector2(150, 0)
	block.add_theme_constant_override("separation", 4)
	_chaos_hud_row.add_child(block)

	var title = Label.new()
	title.text = "Chaos counter"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.78, 0.72, 0.62, 0.95))
	block.add_child(title)

	var squares_row = HBoxContainer.new()
	squares_row.alignment = BoxContainer.ALIGNMENT_CENTER
	squares_row.add_theme_constant_override("separation", 5)
	block.add_child(squares_row)

	var slot_count: int = game_manager.get_greed_chaos_slot_count()
	_chaos_square_panels.clear()
	_chaos_square_styles.clear()
	for i in range(slot_count):
		var p = PanelContainer.new()
		p.custom_minimum_size = Vector2(18, 18)
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.22, 0.42, 0.28, 0.42)
		style.set_border_width_all(1)
		style.border_color = Color(0.38, 0.58, 0.44, 0.55)
		style.corner_radius_top_left = 3
		style.corner_radius_top_right = 3
		style.corner_radius_bottom_left = 3
		style.corner_radius_bottom_right = 3
		p.add_theme_stylebox_override("panel", style)
		squares_row.add_child(p)
		_chaos_square_panels.append(p)
		_chaos_square_styles.append(style)

	_chaos_hint_label = Label.new()
	_chaos_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chaos_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chaos_hint_label.clip_text = false
	_chaos_hint_label.add_theme_font_size_override("font_size", 11)
	_chaos_hint_label.add_theme_color_override("font_color", Color(0.62, 0.58, 0.52, 0.92))
	_chaos_hint_label.visible = false
	block.add_child(_chaos_hint_label)

	hud_vbox.add_child(_chaos_hud_row)
	hud_vbox.move_child(_chaos_hud_row, insert_idx)

func _update_chaos_counter_hud(state) -> void:
	if not _chaos_hud_row or not game_manager:
		return
	_chaos_hud_row.visible = state.game_phase != "game_over"
	if not _chaos_hud_row.visible:
		return
	var completed: int = clampi(state.greed_events_completed, 0, game_manager.get_greed_chaos_slot_count())
	for i in range(_chaos_square_panels.size()):
		var filled: bool = i < completed
		var st: StyleBoxFlat = _chaos_square_styles[i]
		if filled:
			st.bg_color = Color(0.40, 0.26, 0.50, 0.48)
			st.border_color = Color(0.52, 0.38, 0.62, 0.62)
		else:
			st.bg_color = Color(0.22, 0.40, 0.30, 0.40)
			st.border_color = Color(0.36, 0.55, 0.42, 0.55)
	if state.greed_events_completed > 0:
		var min_spend: int = game_manager.get_greed_min_collective_spend()
		_chaos_hint_label.text = "Spend at least %d gold in total on decrees to avoid Chaos." % min_spend
		_chaos_hint_label.visible = true
	else:
		_chaos_hint_label.visible = false

func _process(_delta):
	if not game_manager:
		return
	var state = game_manager.state
	if not state:
		return
	if state.players.size() == 6:
		_refresh_senate(state)
	if state.game_phase == "game_over" and GM.last_winner_text == ROME_COLLAPSE_WINNER:
		if not _collapse_endgame_started:
			_collapse_endgame_started = true
			var collapse_timer = get_tree().create_timer(0.12)
			collapse_timer.timeout.connect(_go_collapse_end_game)
		return

	# Fresh election UI each new round (fixes stale votes when election overlay was still "showing result")
	if state.game_phase == "round_start" and _prev_game_phase_for_election_reset != "round_start":
		if election_panel:
			election_panel.reset_panel()
	_prev_game_phase_for_election_reset = state.game_phase
	if state.round_number != _last_seen_round:
		_last_seen_round = state.round_number
		if state.players.size() > 0:
			var round_consul = state.players[state.current_consul_index]
			_round_transition_message = "Round %d starts. Consul: %s" % [state.round_number, _player_name(round_consul.player_id)]
			_round_transition_time_left = 2.5
	if _round_transition_time_left > 0.0:
		_round_transition_time_left = max(_round_transition_time_left - _delta, 0.0)
	if round_label:
		round_label.text = "Round: %d" % state.round_number
	if influence_label:
		influence_label.text = state.game_phase.replace("_", " ").to_upper()
	if patrician_influence_bar and plebeian_influence_bar:
		var influence_target = max(1, game_manager.influence_to_win)
		_update_influence_segments(
			patrician_influence_bar,
			state.influence_patrician,
			influence_target,
			Color(0.76, 0.16, 0.12, 0.95),
			true
		)
		_update_influence_segments(
			plebeian_influence_bar,
			state.influence_plebian,
			influence_target,
			Color(0.2, 0.36, 0.82, 0.95),
			false
		)
		if patrician_influence_value_label:
			patrician_influence_value_label.text = "%d/%d" % [state.influence_patrician, influence_target]
		if plebeian_influence_value_label:
			plebeian_influence_value_label.text = "%d/%d" % [state.influence_plebian, influence_target]
		_update_influence_tooltip_hover()
	if player_purses_label:
		player_purses_label.text = _build_player_purses_text(state)
	if gold_gain_label and state.players.size() > 0:
		var vg: int = _sidebar_policy_viewer_index(state)
		if vg < 0:
			gold_gain_label.text = CLAIM_DEVICE_GOLD
		else:
			var viewer_role = state.players[vg].role
			gold_gain_label.text = "Gold gain each round: %d" % _gold_gain_for_role(viewer_role)
	var collapse: bool = state.game_phase == "game_over" and GM.last_winner_text == ROME_COLLAPSE_WINNER
	if round_phase_strip and round_phase_strip.has_method("sync"):
		round_phase_strip.sync(state, game_manager, collapse, _build_phase_subtitle_text(state))
	_update_chaos_counter_hud(state)
	if election_panel:
		_apply_action_panel_frame(election_panel)
	if policy_panel:
		_apply_action_panel_frame(policy_panel)
	if spending_panel:
		_apply_action_panel_frame(spending_panel)
	if result_panel:
		_apply_action_panel_frame(result_panel)
	if greed_panel:
		_apply_action_panel_frame(greed_panel)
	if award_panel:
		_apply_action_panel_frame(award_panel)
	# Toggle election panel vs legacy debug controls
	var in_election = state.game_phase == "election"
	var election_transition_active = false
	if election_panel:
		election_transition_active = election_panel.is_showing_result()
	var election_panel_active = in_election or election_transition_active
	if election_panel:
		election_panel.visible = election_panel_active
		if _was_election_panel_active and not election_panel_active:
			election_panel.reset_panel()
	_was_election_panel_active = election_panel_active
	if election_panel and election_panel_active:
		if nominee_buttons_container:
			nominee_buttons_container.visible = false
		if election_votes_container:
			election_votes_container.visible = false
	else:
		if nominee_buttons_container:
			nominee_buttons_container.visible = true
		if election_votes_container:
			election_votes_container.visible = true
	# Toggle policy panel vs legacy debug controls
	var policy_stage = game_manager.get_policy_discard_stage() if game_manager else ""
	var in_policy = state.game_phase == "policy" and (state.policy_enacted == null or policy_stage == "reveal") and not election_transition_active
	if policy_panel:
		policy_panel.visible = in_policy
		if _was_policy_panel_active and not in_policy:
			policy_panel.reset_panel()
	_was_policy_panel_active = in_policy
	if policy_panel and in_policy:
		if policy_discard_buttons_container:
			policy_discard_buttons_container.visible = false
	else:
		if policy_discard_buttons_container:
			policy_discard_buttons_container.visible = true

	var in_greed = state.game_phase == "greed"
	if greed_panel:
		greed_panel.visible = in_greed
		if _was_greed_panel_active and not in_greed:
			greed_panel.reset_panel()
	_was_greed_panel_active = in_greed

	var in_award = state.game_phase == "award"
	if award_panel:
		award_panel.visible = in_award
		if _was_award_panel_active and not in_award:
			award_panel.reset_panel()
	_was_award_panel_active = in_award

	# Toggle spending panel vs legacy spending controls
	var in_spending = state.game_phase == "spending"
	if spending_panel:
		spending_panel.visible = in_spending
		if _was_spending_panel_active and not in_spending:
			spending_panel.reset_panel()
	_was_spending_panel_active = in_spending
	if spending_controls_container:
		spending_controls_container.visible = not in_spending

	# Toggle result panel (keep visible during game_over so victory transition completes; not for Rome collapse)
	var collapse_over = state.game_phase == "game_over" and GM.last_winner_text == ROME_COLLAPSE_WINNER
	var in_result = state.game_phase == "result" or (state.game_phase == "game_over" and not collapse_over)
	if result_panel:
		var result_viewer_index = _sidebar_policy_viewer_index(state)
		if result_viewer_index < 0:
			result_viewer_index = -1
		result_panel.set_viewing_player(result_viewer_index)
		result_panel.visible = in_result
		if _was_result_panel_active and not in_result:
			result_panel.reset_panel()
	_was_result_panel_active = in_result

	# Toggle round start panel (full screen overlay)
	var in_round_start = state.game_phase == "round_start"
	if round_start_panel:
		if in_round_start and not round_start_panel.visible:
			var consul = state.players[state.current_consul_index]
			var consul_name = _player_name(consul.player_id)
			round_start_panel.show_round(state.round_number, consul_name)
		round_start_panel.visible = in_round_start
		if _was_round_start_panel_active and not in_round_start:
			round_start_panel.reset_panel()
	_was_round_start_panel_active = in_round_start

	# Toggle assassination tokens panel in the sidebar during active play, round start, and result
	var in_assassination_mode = state.game_phase in ["round_start", "election", "policy", "spending", "greed", "result", "award"]
	if assassination_tokens_panel:
		var av: int = _sidebar_policy_viewer_index(state)
		if in_assassination_mode and av >= 0:
			assassination_tokens_panel.set_viewing_player(av)
			assassination_tokens_panel.visible = true
		else:
			assassination_tokens_panel.set_viewing_player(-1)
			assassination_tokens_panel.visible = false

	_update_nominee_buttons(state)
	_update_election_vote_buttons(state)
	_update_policy_discard_buttons(state)
	_update_spending_controls(state)

func _go_collapse_end_game() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/end_game.tscn")

func _apply_action_panel_frame(panel: Control) -> void:
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = SIDE_SPACE
	panel.offset_top = ACTION_PANEL_OFFSET_TOP
	panel.offset_right = -SIDE_SPACE
	panel.offset_bottom = ACTION_PANEL_OFFSET_BOTTOM
	panel.custom_minimum_size = Vector2.ZERO

func _update_nominee_buttons(state) -> void:
	if not nominee_buttons_container:
		return
	var ui_key = "%s|%d|%d" % [state.game_phase, state.current_consul_index, state.election_nominee_index]
	if ui_key == _nominee_ui_key:
		return
	_nominee_ui_key = ui_key
	for child in nominee_buttons_container.get_children():
		child.queue_free()
	if state.game_phase != "election" or state.election_nominee_index >= 0:
		return
	var candidates = game_manager.get_nominee_candidates()
	for candidate_index in candidates:
		var b = Button.new()
		b.text = "Choose Co-Consul: %s" % _player_name(candidate_index)
		b.pressed.connect(Callable(self, "_on_nominee_button_pressed").bind(candidate_index))
		nominee_buttons_container.add_child(b)

func _update_election_vote_buttons(state) -> void:
	if not election_votes_container:
		return
	var ui_key = "%s|%d|%s" % [state.game_phase, state.election_nominee_index, _vote_inputs_signature(state)]
	if ui_key == _vote_ui_key:
		return
	_vote_ui_key = ui_key
	for child in election_votes_container.get_children():
		child.queue_free()
	if state.game_phase != "election" or state.election_nominee_index < 0:
		return
	for player_id in range(state.players.size()):
		var row = HBoxContainer.new()
		var vote_state = state.election_vote_inputs[player_id]
		var vote_text = "Pending"
		if vote_state == 1:
			vote_text = "YES"
		elif vote_state == 0:
			vote_text = "NO"
		var label = Label.new()
		if not state.players[player_id].is_dead and not game_manager.is_player_election_vote_required(player_id):
			label.text = "%s vote: Silenced (cannot vote this round)" % _player_name(player_id)
			row.add_child(label)
			election_votes_container.add_child(row)
			continue
		label.text = "%s vote: %s" % [_player_name(player_id), vote_text]
		var yes_button = Button.new()
		yes_button.text = "Yes"
		yes_button.pressed.connect(Callable(self, "_on_vote_yes_pressed").bind(player_id))
		var no_button = Button.new()
		no_button.text = "No"
		no_button.pressed.connect(Callable(self, "_on_vote_no_pressed").bind(player_id))
		row.add_child(label)
		row.add_child(yes_button)
		row.add_child(no_button)
		election_votes_container.add_child(row)

func _vote_inputs_signature(state) -> String:
	var parts = []
	for vote in state.election_vote_inputs:
		parts.append(str(vote))
	return ",".join(parts)

func _update_policy_discard_buttons(state) -> void:
	if not policy_discard_buttons_container:
		return
	var candidates = game_manager.get_policy_discard_candidates()
	var ui_key = "%s|%s|%s|%d" % [state.game_phase, game_manager.get_policy_discard_stage(), _int_list_signature(candidates), state.policy_discarded_ids.size()]
	if ui_key == _policy_ui_key:
		return
	_policy_ui_key = ui_key
	for child in policy_discard_buttons_container.get_children():
		child.queue_free()
	if state.game_phase != "policy" or state.policy_enacted != null:
		return
	var stage = game_manager.get_policy_discard_stage()
	if stage == "":
		return
	var actor = "Consul" if stage == "consul" else "Co-Consul"
	for policy_id in candidates:
		var b = Button.new()
		b.text = "%s discards Policy #%d" % [actor, policy_id]
		b.pressed.connect(Callable(self, "_on_policy_discard_pressed").bind(policy_id))
		policy_discard_buttons_container.add_child(b)

func _int_list_signature(values: Array) -> String:
	var parts = []
	for v in values:
		parts.append(str(v))
	return ",".join(parts)

func _update_spending_controls(state) -> void:
	if not spending_controls_container:
		return
	var ui_key = "%s|%s|%d|%s|%d" % [
		state.game_phase,
		state.spending_stage,
		game_manager.get_policy_viewer_seat(),
		_spend_selected_option,
		_spend_amount_draft,
	]
	if ui_key == _spending_ui_key:
		return
	_spending_ui_key = ui_key
	for child in spending_controls_container.get_children():
		child.queue_free()
	if state.game_phase != "spending":
		return
	if state.spending_stage == "input":
		var player_id = game_manager.get_current_spending_player_id()
		if player_id < 0 or player_id >= state.players.size():
			var claim = Label.new()
			claim.text = "Claim your seat (election panel) to render tribute from this sidebar."
			claim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			spending_controls_container.add_child(claim)
			return
		var money = game_manager.get_current_spending_player_money()
		if _spend_player_id_draft != player_id:
			_spend_player_id_draft = player_id
			_spend_selected_option = "A"
			_spend_amount_draft = 0
		var title = Label.new()
		title.text = "Private spending input: %s" % _player_name(player_id)
		spending_controls_container.add_child(title)
		var hint = Label.new()
		hint.text = "Choose one decree and how much gold to spend. Unspent gold stays in your purse."
		spending_controls_container.add_child(hint)

		var option_row = HBoxContainer.new()
		option_row.alignment = BoxContainer.ALIGNMENT_CENTER
		option_row.add_theme_constant_override("separation", 10)
		var a_btn = Button.new()
		a_btn.text = "Decree 1"
		a_btn.disabled = _spend_selected_option == "A"
		a_btn.pressed.connect(Callable(self, "_on_spending_option_selected").bind("A"))
		option_row.add_child(a_btn)
		var b_btn = Button.new()
		b_btn.text = "Decree 2"
		b_btn.disabled = _spend_selected_option == "B"
		b_btn.pressed.connect(Callable(self, "_on_spending_option_selected").bind("B"))
		option_row.add_child(b_btn)
		spending_controls_container.add_child(option_row)

		var spend_label = Label.new()
		spend_label.text = "Spend gold: %d" % _spend_amount_draft
		spend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		spending_controls_container.add_child(spend_label)

		var adjust_row = HBoxContainer.new()
		adjust_row.alignment = BoxContainer.ALIGNMENT_CENTER
		adjust_row.add_theme_constant_override("separation", 14)
		var minus_btn = Button.new()
		minus_btn.text = "-"
		minus_btn.disabled = _spend_amount_draft <= 0
		minus_btn.pressed.connect(Callable(self, "_on_spending_minus_pressed").bind(money))
		adjust_row.add_child(minus_btn)
		var plus_btn = Button.new()
		plus_btn.text = "+"
		plus_btn.disabled = _spend_amount_draft >= money
		plus_btn.pressed.connect(Callable(self, "_on_spending_plus_pressed").bind(money))
		adjust_row.add_child(plus_btn)
		spending_controls_container.add_child(adjust_row)

		var purse_preview = Label.new()
		purse_preview.text = "Purse after payment: %d" % max(0, money - _spend_amount_draft)
		purse_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		spending_controls_container.add_child(purse_preview)

		var commit_btn = Button.new()
		commit_btn.text = "Render Tribute"
		commit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		commit_btn.pressed.connect(Callable(self, "_on_spending_pay_pressed"))
		spending_controls_container.add_child(commit_btn)
	elif state.spending_stage == "handoff":
		var handoff = Label.new()
		handoff.text = "Private entry saved. Pass to next player."
		spending_controls_container.add_child(handoff)
		var ready_button = Button.new()
		ready_button.text = "Ready for next player"
		ready_button.pressed.connect(Callable(self, "_on_spending_ready_next_pressed"))
		spending_controls_container.add_child(ready_button)
	elif state.spending_stage == "resolved":
		var done = Label.new()
		done.text = "All private spending captured. Totals are now public."
		spending_controls_container.add_child(done)
		if not state.greed_round:
			var bar = SyncedContinueBar.new()
			bar.game_manager = game_manager
			bar.expected_gate_kind = GM.CONTINUE_GATE_SPENDING_RESOLVED
			bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			spending_controls_container.add_child(bar)

func _sidebar_policy_viewer_index(state) -> int:
	if not game_manager or state.players.size() == 0:
		return -1
	var v: int = game_manager.get_policy_viewer_seat()
	if v >= 0 and v < state.players.size():
		return v
	return -1

func _build_player_purses_text(state) -> String:
	if state.players.size() == 0:
		return "No players"

	var viewer_index = _sidebar_policy_viewer_index(state)
	if viewer_index < 0:
		return CLAIM_DEVICE_PURSE
	var viewer = state.players[viewer_index]
	var viewer_role = viewer.role
	var own_gold = _visible_gold_for_player(state, viewer_index)

	if viewer_role == game_manager.Role.CAESAR:
		var patricians = []
		var plebeians = []
		for player in state.players:
			if player.player_id == viewer.player_id:
				continue
			if player.role == game_manager.Role.PATRICIAN:
				patricians.append(_player_name(player.player_id))
			elif player.role == game_manager.Role.PLEBIAN:
				plebeians.append(_player_name(player.player_id))
		var patrician_text = " & ".join(patricians) if patricians.size() > 0 else "none"
		var plebeian_text = ", ".join(plebeians) if plebeians.size() > 0 else "none"
		return "%s (Caesar) | Own gold: %d | Patricians: %s | Plebeians: %s" % [_player_name(viewer.player_id), own_gold, patrician_text, plebeian_text]

	if viewer_role == game_manager.Role.PATRICIAN:
		var other_patrician = "Unknown"
		for player in state.players:
			if player.player_id != viewer.player_id and player.role == game_manager.Role.PATRICIAN:
				other_patrician = _player_name(player.player_id)
				break
		return "%s (Patrician) | Own gold: %d | Allied Patrician: %s" % [_player_name(viewer.player_id), own_gold, other_patrician]

	return "%s (Plebeian) | Own gold: %d" % [_player_name(viewer.player_id), own_gold]

func _visible_gold_for_player(state, player_index: int) -> int:
	var current = state.players[player_index].money
	if spending_panel and spending_panel.is_preview_active() and spending_panel.preview_player_id() == player_index:
		var preview = spending_panel.preview_remaining_gold()
		if preview >= 0:
			return preview
	return current

func _gold_gain_for_role(role: int) -> int:
	if role == game_manager.Role.CAESAR:
		return 8
	if role == game_manager.Role.PATRICIAN:
		return 6
	return 4

func _build_actor_prompt_text(state) -> String:
	var actor_text = "Current actor: "
	match state.game_phase:
		"init":
			actor_text += "Preparing Rome"
		"round_start":
			actor_text += "The Curia gathers for a new round"
		"election":
			if state.election_nominee_index < 0:
				actor_text += "Consul chooses a co-consul nominee"
			elif not game_manager.are_election_votes_complete():
				actor_text += "All representatives cast their vote"
			else:
				actor_text += "Election result."
		"policy":
			var pst = game_manager.get_policy_discard_stage()
			if pst == "reveal":
				actor_text += "Decree reveal"
			elif pst == "consul":
				actor_text += "Consul discards one policy"
			elif pst == "co_consul":
				actor_text += "Co-Consul discards one policy"
			else:
				actor_text += "Resolve policy"
		"spending":
			if state.spending_stage == "input":
				var vs: int = game_manager.get_policy_viewer_seat()
				if vs < 0 or vs >= state.players.size():
					actor_text += "Private tribute — claim your seat to participate"
				elif vs < state.spending_confirmed_players.size() and state.spending_confirmed_players[vs]:
					actor_text += "You have rendered tribute — waiting on others"
				else:
					actor_text += "Cast your private treasury vote"
			elif state.spending_stage == "handoff":
				actor_text += "Pass to next player"
			elif state.spending_stage == "resolved":
				actor_text += "Resolve tribute"
			else:
				actor_text += "Spending"
		"greed":
			actor_text += "Chaos claims the empty treasury — witness the reckoning"
		"result":
			actor_text += "The Senate reads this round’s judgment"
		"award":
			actor_text += "Consul — privilege of office"
		"round_end":
			actor_text += "Starting next round"
		"game_over":
			actor_text += "The republic has chosen its fate"
		_:
			actor_text += state.game_phase

	if _round_transition_time_left > 0.0 and _round_transition_message != "":
		return "%s | %s" % [_round_transition_message, actor_text]
	return actor_text


func _build_phase_subtitle_text(state) -> String:
	var full: String = _build_actor_prompt_text(state)
	const PREFIX := "Current actor: "
	full = full.trim_prefix(PREFIX)
	const MAX_LEN := 140
	if full.length() > MAX_LEN:
		return full.substr(0, MAX_LEN - 1) + "…"
	return full


func _build_phase_text(state) -> String:
	var lines = ["Phase: %s" % state.game_phase]

	# Election results (show after election has run)
	if state.election_nominee_index >= 0:
		var nominee = state.players[state.election_nominee_index]
		lines.append("Nominee: %s" % _player_name(nominee.player_id))
		if state.game_phase == "election" and state.ineligible_co_consul_indices.size() > 0:
			lines.append("Blocked from co-consul this round: %s" % _player_list(state.ineligible_co_consul_indices))
		if state.election_votes_yes.size() > 0 or state.election_votes_no.size() > 0:
			var yes_str = _player_list(state.election_votes_yes)
			var no_str = _player_list(state.election_votes_no)
			lines.append("Voted YES: %s" % yes_str)
			lines.append("Voted NO: %s" % no_str)
			if state.election_passed:
				lines.append(">> Election PASSED")
			else:
				lines.append(">> Election FAILED")
		else:
			lines.append("Set each player's vote (Yes/No), then press Next step")
	elif state.game_phase == "election":
		lines.append("Choose a co-consul nominee to continue")
		if state.ineligible_co_consul_indices.size() > 0:
			lines.append("Blocked from co-consul this round: %s" % _player_list(state.ineligible_co_consul_indices))

	# Policy results (show after policy phase)
	if state.game_phase == "policy" and game_manager.get_policy_discard_stage() == "reveal":
		lines.append("")
		lines.append("Decree reveal — public reading before tribute.")
	elif state.game_phase == "policy" and state.policy_enacted == null:
		lines.append("")
		lines.append("Policies drawn: %s" % _policy_list(state.policy_drawn_ids))
		lines.append("Policies discarded so far: %s" % _policy_list(state.policy_discarded_ids))
		var stage = game_manager.get_policy_discard_stage()
		if stage == "consul":
			lines.append("Consul must discard one policy")
		elif stage == "co_consul":
			lines.append("Co-Consul must discard one policy")
		else:
			lines.append("Preparing policy choices")

	if state.policy_enacted != null:
		var is_policy_reveal = state.game_phase == "policy" and game_manager.get_policy_discard_stage() == "reveal"
		if not is_policy_reveal:
			var faction_name = "Patrician" if state.policy_enacted.faction == game_manager.Role.PATRICIAN else "Plebeian"
			var discarded_str = ", ".join(state.policy_discarded_ids.map(func(id): return "Policy #%d" % id))
			lines.append("")
			lines.append("Policies discarded: %s" % discarded_str)
			lines.append("Policy enacted: #%d (%s)" % [state.policy_enacted.id, faction_name])
			lines.append("  Decree 1: %s" % state.policy_enacted.option_a_text)
			lines.append("  Decree 2: %s" % state.policy_enacted.option_b_text)

	# Spending results (show after spending phase)
	if state.game_phase == "spending" and state.spending_stage == "input":
		lines.append("")
		var vph: int = game_manager.get_policy_viewer_seat()
		if vph < 0 or vph >= state.players.size():
			lines.append("Private tribute: claim your seat to see your status.")
		elif vph < state.spending_confirmed_players.size() and state.spending_confirmed_players[vph]:
			lines.append("You have rendered tribute. Waiting on other representatives.")
		else:
			lines.append("Cast your treasury vote on one decree (main panel).")
	elif state.game_phase == "spending" and state.spending_stage == "handoff":
		lines.append("")
		lines.append("Pass device to next player")
	elif state.game_phase == "spending" and state.spending_stage == "resolved":
		lines.append("")
		lines.append("Private spending complete")

	if state.spending_winner != "":
		lines.append("")
		lines.append("Gold spent on Decree 1: %d" % state.spending_option_a_total)
		lines.append("Gold spent on Decree 2: %d" % state.spending_option_b_total)
		# Deadlock uses spending_winner "D"; deadlock_round may already be cleared after result.
		if state.deadlock_round or state.spending_winner == "D":
			lines.append(">> Deadlock: both decrees are vetoed.")
		else:
			lines.append(">> Decree %s wins!" % _decree_number_from_option_key(state.spending_winner))

	# Game over
	if state.game_phase == "game_over":
		if state.influence_patrician >= game_manager.influence_to_win:
			lines.append("")
			lines.append("PATRICIANS WIN!")
		elif state.influence_plebian >= game_manager.influence_to_win:
			lines.append("")
			lines.append("PLEBEIANS WIN!")

	return "\n".join(lines)

func _player_list(ids: Array) -> String:
	if ids.size() == 0:
		return "none"
	var parts = []
	for id in ids:
		parts.append(_player_name(id))
	return ", ".join(parts)

func _player_name(player_id: int) -> String:
	return game_manager.get_player_name(player_id)

func _policy_list(ids: Array) -> String:
	if ids.size() == 0:
		return "none"
	var parts = []
	for id in ids:
		parts.append("Policy #%d" % id)
	return ", ".join(parts)

func _decree_number_from_option_key(option_key: String) -> String:
	if option_key == "A":
		return "1"
	if option_key == "B":
		return "2"
	return option_key

func _on_NextButton_pressed():
	print("Next button pressed")
	if game_manager.is_online_game():
		game_manager.rpc_progress.rpc_id(1)
	else:
		game_manager.progress()

func _on_nominee_button_pressed(nominee_index: int) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_select_nominee.rpc_id(1, nominee_index)
	else:
		game_manager.select_election_nominee(nominee_index)

func _on_vote_yes_pressed(player_id: int) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_submit_my_election_vote.rpc_id(1, true)
	else:
		game_manager.set_election_vote(player_id, true)

func _on_vote_no_pressed(player_id: int) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_submit_my_election_vote.rpc_id(1, false)
	else:
		game_manager.set_election_vote(player_id, false)

func _on_policy_discard_pressed(policy_id: int) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_discard_policy.rpc_id(1, policy_id)
	else:
		game_manager.discard_policy_by_id(policy_id)

func _on_spending_choice_pressed(option_key: String, spend_amount: int) -> void:
	if game_manager.is_online_game():
		game_manager.rpc_set_spending.rpc_id(1, option_key, spend_amount)
	else:
		game_manager.set_spending_allocation(option_key, spend_amount)

func _on_spending_ready_next_pressed() -> void:
	game_manager.advance_spending_turn()

func _on_spending_option_selected(option_key: String) -> void:
	_spend_selected_option = option_key
	_spending_ui_key = ""

func _on_spending_minus_pressed(max_money: int) -> void:
	_spend_amount_draft = clamp(_spend_amount_draft - 1, 0, max_money)
	_spending_ui_key = ""

func _on_spending_plus_pressed(max_money: int) -> void:
	_spend_amount_draft = clamp(_spend_amount_draft + 1, 0, max_money)
	_spending_ui_key = ""

func _on_spending_pay_pressed() -> void:
	if game_manager.is_online_game():
		game_manager.rpc_set_spending.rpc_id(1, _spend_selected_option, _spend_amount_draft)
	else:
		game_manager.set_spending_allocation(_spend_selected_option, _spend_amount_draft)
	_spending_ui_key = ""

func _build_senate() -> void:
	$TopHudPanel.offset_left = SIDE_SPACE
	$TopHudPanel.offset_right = -SIDE_SPACE
	consul_label.text = "KILL CAESAR"
	consul_label.add_theme_font_size_override("font_size", 34)
	consul_label.add_theme_color_override("font_color", Color("ffda89"))
	consul_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_label.add_theme_font_size_override("font_size", 22)
	influence_label.visible = true
	influence_label.clip_text = true
	influence_label.add_theme_font_size_override("font_size", 16)
	var board_theme := preload("res://scenes/ui/themes/roman_theme.tres")
	for side in range(2):
		var stack := VBoxContainer.new()
		stack.theme = board_theme
		add_child(stack)
		stack.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE if side == 0 else PRESET_RIGHT_WIDE)
		stack.offset_top = 180
		stack.offset_bottom = -20
		stack.offset_left = 24 if side == 0 else -SIDE_SPACE + 20
		stack.offset_right = SIDE_SPACE - 20 if side == 0 else -24
		stack.add_theme_constant_override("separation", 14)
		for row in range(3):
			var seat := side * 3 + row
			var card := SenatorCard.new(seat)
			card.pressed.connect(election_panel.nominate_from_board.bind(seat))
			stack.add_child(card)
			_cards.append(card)
	_shade.color = Color(0, 0, 0, 0.58)
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	move_child(info_panel, -1)
	info_panel.hide()
	info_panel.z_index = 3
	info_panel.anchor_left = 0.5
	info_panel.anchor_right = 0.5
	info_panel.offset_left = -220
	info_panel.offset_right = 220
	info_panel.offset_top = 80
	info_panel.offset_bottom = -80
	_private_button.theme = board_theme
	_private_button.toggle_mode = true
	_private_button.clip_text = true
	add_child(_private_button)
	_private_button.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_private_button.offset_left = -175
	_private_button.offset_right = 175
	_private_button.offset_top = -64
	_private_button.offset_bottom = -12
	_private_button.toggled.connect(_toggle_private)
	_toggle_private(false)

func _toggle_private(open: bool) -> void:
	_shade.visible = open
	info_panel.visible = open
	if open:
		_private_button.text = "Close dossier"
	elif _private_viewer >= 0:
		_private_button.text = "%s  /  Role, gold & tokens" % _player_name(_private_viewer)
	else:
		_private_button.text = "Senate rules & information"

func _refresh_senate(state) -> void:
	var viewer := _sidebar_policy_viewer_index(state)
	if viewer != _private_viewer or state.game_phase != _prev_game_phase_for_election_reset:
		_private_button.button_pressed = false
		_private_viewer = viewer
		_toggle_private(false)
	var key := str([state.game_phase, state.current_consul_index, state.current_co_consul_index,
		state.election_nominee_index, state.ineligible_co_consul_indices, viewer, info_panel.visible])
	for player in state.players:
		key += str([player.display_name, player.is_dead, player.is_ai])
	if key == _board_key:
		return
	_board_key = key
	var candidates: Array = []
	if state.game_phase == "election" and not info_panel.visible and election_panel.can_nominate(state):
		candidates = game_manager.get_nominee_candidates()
	for seat in range(_cards.size()):
		var status := ""
		if state.players[seat].is_dead:
			status = "DECEASED"
		elif seat == state.current_consul_index:
			status = "CONSUL"
		elif seat == state.current_co_consul_index:
			status = "CO-CONSUL"
		elif state.game_phase == "election" and seat == state.election_nominee_index:
			status = "NOMINEE"
		_cards[seat].refresh(_player_name(seat), status, candidates.has(seat), state.players[seat].is_dead)
