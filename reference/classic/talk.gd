class_name TalkBar
extends CanvasLayer

## Conversation, at the bottom of the screen where games put it.
##
## You type whatever you like. There is no dialogue tree and no list of approved
## questions: the parser finds what you are asking about and how you are saying it,
## and the person answers out of their own opinion ledger, their own beliefs and what
## they can feel of themselves. Two people in the same doorway give different answers
## because they have heard different things.
##
## The first version of this laid itself out with nested containers sizing themselves
## to their contents, and came out as a pale rectangle with nothing legible in it. The
## layout here is explicit: a fixed-height bar pinned to the bottom, a reply area with
## a stated size, and a text field that is obviously a text field — sunk, bordered,
## with a caret and a prompt character in front of it.

const HISTORY: int = 48
const BAR_H: float = 300.0
const BOTTOM: float = 28.0   ## gap between the bar and the bottom of the screen

signal closed

var _who: int = -1
var _world: SimWorld
var _log: RichTextLabel
var _topics: HFlowContainer
var _asked := {}
var _entry: LineEdit
var _name: Label
var _bar: PanelContainer
var _lines: Array[String] = []
var _mind: Node
var _settings: Node
var _waiting: bool = false
var _pending: Dictionary = {}
## The exchange as the model sees it, so a follow-up has something to refer back to —
## "what are the vents?" only means anything against the line before it.
var _history: Array = []
var _accept: Button
var _offer_action := ""
var _offer_terms: Dictionary = {}
var _ended := false
var _started := 0
var _detail: Label
var _docked := false

func open(world: SimWorld, who: int, dock: Container = null) -> void:
	_docked = dock != null
	_world = world
	_who = who
	_started = world.tick
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	# a full-rect root, so everything below is positioned against the screen and not
	# against whatever a parent container decided it wanted to be
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", UI.page(18))
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 48
	_bar.offset_right = -48
	_bar.offset_top = -(BAR_H + BOTTOM)
	_bar.offset_bottom = -BOTTOM
	if dock != null:
		_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var surface := UI.page(12)
		surface.bg_color = Color("#17232e")
		surface.border_color = Color("#344553")
		_bar.add_theme_stylebox_override("panel", surface)
	# Whatever changes the bar's height has to be able to re-place its top edge, and a
	# deferred _fit is not enough on its own: measured, the topic chips were added and
	# _fit ran in the same deferred flush as the container's own minimum-size recompute,
	# so it placed the top edge for 308 px of contents that then asked for 392 — and the
	# bar overflowed 56 px past the bottom of a 1080 screen, taking the text field with
	# it. The signal fires after the recompute, which is the only order that works.
	_bar.minimum_size_changed.connect(_fit)
	if dock == null:
		root.add_child(_bar)
	else:
		dock.add_child(_bar)
		tree_exiting.connect(_bar.queue_free, CONNECT_ONE_SHOT)
	var bar: PanelContainer = _bar

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	bar.add_child(box)

	var head := HBoxContainer.new()
	_name = UI.heading(world.people.given_name[who], 26)
	if _docked:
		_name.add_theme_color_override("font_color", Color("#e1eae9"))
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	# UI.note word-wraps, which is right in a column and wrong in a row: beside the
	# name its minimum width collapses, the four words stack into a tower and the
	# header's minimum height measured 291 px, pushing the bar to half the screen.
	var esc := _chat_button("Leave  ·  Esc")
	esc.custom_minimum_size = Vector2(98, 32)
	esc.pressed.connect(close)
	head.add_child(esc)
	box.add_child(head)
	_detail = UI.note(_describe(who), 14)
	if _docked:
		_detail.add_theme_color_override("font_color", Color("#a7bac6"))
	_detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_detail)
	if not _docked:
		box.add_child(UI.rule_line())

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size = Vector2(0, 130)
	_log.add_theme_color_override("default_color", Color("#e1eae9") if _docked else UI.INK)
	_log.add_theme_font_size_override("normal_font_size", 16)
	box.add_child(_log)
	var actions := HFlowContainer.new()
	var toggle := _chat_button("Actions  ▸")
	toggle.custom_minimum_size = Vector2(96, 32)
	head.add_child(toggle)
	toggle.pressed.connect(func():
		actions.visible = not actions.visible
		toggle.text = "Actions  ▾" if actions.visible else "Actions  ▸"
		_fit.call_deferred())
	actions.hide()
	box.add_child(actions)
	for item in [["Buy ration", "buy"], ["Sell ration", "sell"], ["Give food", "give"],
			["Offer work", "hire"], ["Join watch", "enlist"], ["Steal food", "steal"], ["Strike", "strike"]]:
		var action: String = item[1]
		if action == "enlist" and world.people.job[who] != SimJob.J_GUARD:
			continue
		var button := _chat_button(item[0], action in ["steal", "strike"])
		button.custom_minimum_size = Vector2(90, 32)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func(): _deal(action))
		actions.add_child(button)
	_accept = _chat_button("")
	_accept.custom_minimum_size = Vector2(160, 32)
	_accept.focus_mode = Control.FOCUS_NONE
	_accept.hide()
	_accept.pressed.connect(_accept_offer)
	box.add_child(_accept)

	_topics = HFlowContainer.new()
	# Named so tools/uiprobe.gd can find this row and no other. There are two
	# HFlowContainers in the bar and the probe was measuring the wrong one.
	_topics.name = "Topics"
	box.add_child(_topics)
	_asked.clear()
	_refresh_topics()
	# the field, made to look like one
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)

	var caret := UI.heading("›", 22)
	if _docked:
		caret.add_theme_color_override("font_color", Color("#65e7cf"))
	caret.custom_minimum_size = Vector2(16, 0)
	row.add_child(caret)

	_entry = LineEdit.new()
	_entry.keep_editing_on_text_submit = true
	_entry.placeholder_text = "Say something…"
	_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry.custom_minimum_size = Vector2(0, 40)
	_entry.caret_blink = true
	_entry.add_theme_color_override("font_color", UI.INK)
	_entry.add_theme_color_override("font_placeholder_color", Color(0.478, 0.447, 0.388))
	_entry.add_theme_color_override("caret_color", UI.INK)
	_entry.add_theme_font_size_override("font_size", 17)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.957, 0.937, 0.871)   # a lighter sheet, sunk into the page
	field.border_color = UI.INK
	field.set_border_width_all(1)
	field.border_width_bottom = 2
	field.set_content_margin_all(9)
	if _docked:
		field.bg_color = Color("#101820")
		field.border_color = Color("#65e7cf")
		_entry.add_theme_color_override("font_color", Color("#e1eae9"))
		_entry.add_theme_color_override("caret_color", Color("#65e7cf"))
		_entry.add_theme_color_override("font_placeholder_color", Color("#a7bac6"))
	_entry.add_theme_stylebox_override("normal", field)
	_entry.add_theme_stylebox_override("focus", field)
	_entry.text_submitted.connect(_submit)
	_entry.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_entry.accept_event()
			close())
	row.add_child(_entry)

	var send := _chat_button("Say")
	# the button must never hold focus, or clicking it once takes the caret out of the
	# field and typing goes nowhere
	send.focus_mode = Control.FOCUS_NONE
	send.custom_minimum_size = Vector2(90, 40)
	send.alignment = HORIZONTAL_ALIGNMENT_CENTER
	send.pressed.connect(func(): _submit(_entry.text))
	row.add_child(send)

	# Resolved by path, not by the autoload name. Naming the autoloads directly made
	# this script impossible to compile outside a running game, which killed
	# tools/uiprobe.gd — and that probe is the only way the bar's layout gets measured.
	if is_inside_tree():
		_mind = get_node_or_null("/root/Mind")
		_settings = get_node_or_null("/root/Settings")
	if _mind != null:
		_mind.spoke.connect(_on_spoke)
		_mind.failed.connect(_on_failed)

	# they speak first, so the bar is never an empty box waiting on you
	_push("[i]%s is here. What do you say?[/i]" % world.people.given_name[who])
	_restore_offer()
	_fit.call_deferred()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit)
	check_availability()
	_focus.call_deferred()

func _chat_button(value: String, red := false) -> Button:
	if not _docked:
		return UI.button(value, red)
	var button := Button.new()
	button.text = value
	if red:
		button.add_theme_color_override("font_color", Color("#ffc781"))
	return button

## A PanelContainer cannot be smaller than its contents, so a stated height that the
## contents outgrow does not shrink them — it pushes the bar's bottom edge down past
## the screen and takes the text field with it. Measured headless: at a 260 px bar the
## contents wanted 288, and the row with the field sat below the viewport. So the top
## edge is placed from the height the contents actually ask for, and the bar grows
## upward from a bottom edge that stays put.
func _fit() -> void:
	if _bar == null or _bar.get_parent() is Container or not is_inside_tree() or get_viewport() == null:
		return
	var need: float = maxf(_bar.get_combined_minimum_size().y, BAR_H)
	var width := get_viewport().get_visible_rect().size.x
	var inset := maxf(10, (width - 760) * 0.5)
	_bar.offset_left = inset
	_bar.offset_right = -inset
	_bar.offset_top = -(need + BOTTOM)
	_bar.offset_bottom = -BOTTOM

func _focus() -> void:
	if _entry != null and _entry.is_inside_tree():
		_entry.grab_focus()
		if _entry.editable:
			_entry.edit()

func _refresh_topics() -> void:
	for old in _topics.get_children():
		_topics.remove_child(old)
		old.queue_free()
	var p := _world.people
	var choices := {}
	var job := p.job[_who]
	# One question per trade, in the words that trade uses, and every one of them has
	# to be a sentence SimSpeech can place — a chip that returns "I do not take your
	# meaning" is worse than no chip, because the player cannot tell whether he asked
	# badly or the man has nothing to say. The parser was taught CRAFT_WORDS for these;
	# `.\tools\sim.ps1 -ChipProbe` is what proves it, and the order here is the order
	# of SimJob.DEFS.
	var trades := ["How is the harvest looking?", "How is your herd doing?",
		"What are you mining?", "What glassware do you make?",
		"How is the tapping going?", "How do you harvest salt?",
		"What have you caught lately?", "What have you been hauling?",
		"What has the watch been like?", "What are you brewing?",
		"What work have you found lately?"]
	# Both of these land on TOPIC_WORK, and with an errand standing that branch answers
	# with the trade AND the errand and its pay — so offering both chips is offering
	# the same sentence twice. When there is something on the table that is the chip
	# worth pressing, so it takes the slot.
	var on_offer: bool = _accept != null and _accept.visible
	if on_offer:
		choices["Your offer"] = "Is there any work you want doing?"
	elif job<trades.size() and job>=0:
		choices[SimJob.label_of(job).capitalize()+" work"] = trades[job]
	if not p.beliefs[_who].is_empty():
		choices["Word around town"] = "What news have you heard lately?"
	if p.spouse[_who]>=0:
		choices["Family"] = "How is your family doing?"
	# Only if they actually hold something about the place. TOPIC_TOWN answers out of
	# their own beliefs, so a man with nothing about his own town answers "I have not
	# been to Halford" about the town he lives in, which reads as a fault and is not.
	if p.home[_who]>=0:
		var town := str(_world.towns[p.home[_who]]["name"])
		for b in p.beliefs[_who]:
			if str(b["text"]).contains(town):
				choices[town] = "What is life like in "+town+"?"
				break
	for label: String in choices:
		var question: String = choices[label]
		if _asked.has(question):
			continue
		var chip := _chat_button(label)
		# UI.button is a menu button and states a 300 px minimum width, which is right
		# in a column and wrong in a row — measured, three of them could not fit across
		# a 724 px bar and wrapped onto two lines, 84 px of height for what is one line
		# of buttons. This is the same fault UI.note's autowrap has, in the other
		# direction. A chip is as wide as its label.
		chip.custom_minimum_size = Vector2(0, 32)
		chip.tooltip_text = question
		chip.focus_mode = Control.FOCUS_NONE
		chip.pressed.connect(_choose_topic.bind(question))
		_topics.add_child(chip)
		if _topics.get_child_count()==3:
			break
	_fit.call_deferred()

func _choose_topic(question: String) -> void:
	if _waiting or _ended:
		return
	var draft := _entry.text
	_asked[question] = true
	_submit(question)
	_entry.text = draft
	_entry.caret_column = draft.length()
	_focus()

func _describe(who: int) -> String:
	var p: SimPeople = _world.people
	var where: String = ""
	if p.at[who] >= 0:
		where = " of " + str(_world.towns[p.at[who]]["name"])
	return "%s%s   ·   %s   ·   %s   ·   %d rations" % [p.given_name[who], where,
		SimJob.label_of(p.job[who]), SimWorld.TASK_NAMES[p.task[who]], p.rations[who]]

func _deal(action: String) -> void:
	if _ended or _waiting:
		return
	_accept.hide()
	var result := _world.player_deal(_who, action)
	_record_result(result)
	_detail.text = _describe(_who)
	_focus()

func _accept_offer() -> void:
	if _waiting or _ended or not _accept.visible:
		return
	if _offer_terms.is_empty():
		return
	_accept.hide()
	var terms := _offer_terms
	_forget_offer()
	var report := preload("res://sim/sim_commitment.gd").accept(_world, _who, _offer_action, terms)
	_record_result(report)
	if _offer_action == "job" and _world.guide.is_empty():
		var job: Dictionary = terms
		var venue := "market"
		if job.has("id"):
			var pact: Variant = SimPact.by_id(_world, job.id)
			if pact == null or pact.state != SimPact.TAKEN or pact.to != _world.player:
				return
			if pact.kind == "hand":
				venue = "tavern"
		elif _world.shift_referral != job:
			return
		_pending.commitments = preload("res://sim/sim_commitment.gd").choices(_world, _who)
		_show_commitment("guide_job")
		if _accept.visible:
			_accept.text = "Lead me to the job · " + venue
		else:
			_push("The job destination is here at the " + venue + ".")
		return
	if _offer_action.begins_with("guide_") and _world.guide.get("who", -1) == _who:
		close()

func _show_commitment(key: String) -> void:
	if _ended or not _pending.get("commitments", {}).has(key):
		return
	_offer_action = key
	_offer_terms = _pending.commitments[key].duplicate(true)
	_world.people.talk_of(_who, _world.people.given_name[_world.player])["standing_offer"] = {"key": key, "terms": _offer_terms}
	_accept.text = str(_offer_terms.label)
	_accept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_accept.show()

func _forget_offer() -> void:
	_world.people.talk_of(_who, _world.people.given_name[_world.player]).erase("standing_offer")
	_offer_terms = {}
	_accept.hide()

func _restore_offer() -> void:
	var record := _world.people.talk_of(_who, _world.people.given_name[_world.player])
	var saved: Dictionary = record.get("standing_offer", {})
	if saved.is_empty() or _ended:
		return
	var current := preload("res://sim/sim_commitment.gd").choices(_world, _who)
	if current.get(saved.key, {}) != saved.terms:
		_forget_offer()
		return
	_offer_action = saved.key
	_offer_terms = saved.terms
	_accept.text = str(_offer_terms.label)
	_accept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_accept.show()

func _submit(text: String) -> void:
	var said: String = text.strip_edges()
	if said == "" or _waiting or _ended:
		return
	if _accept.visible and said.to_lower().strip_edges().trim_suffix(".") in ["no", "no thanks", "no thank you", "i decline"]:
		_entry.clear()
		_forget_offer()
		_push("You declined the offer.")
		return
	if _accept.visible and said.to_lower().trim_suffix(".").trim_suffix("!") in ["yes", "sure", "okay", "ok", "lead the way", "i accept", "let's go"]:
		_entry.clear()
		_accept_offer()
		return
	_accept.hide()
	_entry.clear()
	_focus()
	_push("[color=#5E564A]you —[/color] %s" % said.replace("[", "[lb]"))
	var offers := {"buy a ration": "buy", "sell a ration": "sell", "give a ration": "give"}
	if offers.has(said.to_lower()):
		_deal(offers[said.to_lower()])
		return
	if not _world.people.is_alive(_who):
		_push("[color=#8E2B20]They are dead.[/color]")
		return

	# The simulation decides everything that persists; the model only finds the words.
	# If it is not there, the written answer is used and nothing else changes.
	var prep: Dictionary = _world.player_prepare(_who, said)
	if prep.is_empty():
		return
	_pending = prep
	var use_mind: bool = _mind != null and _settings != null \
		and bool(_settings.mind_enabled) and bool(_mind.available)
	if use_mind and _mind.say_to(_who, prep["dossier"], said, _history,
			str(prep.get("direction", "")), _resolve_turn):
		_waiting = true
		_history.append({"role": "user", "content": said})
		_push("[color=#8C8372]…[/color]")
		return
	_push("[i]Using built-in local dialogue.[/i]")
	if _mind != null and _settings != null and _settings.mind_enabled and not _mind.available:
		_mind.probe()
	_offline_reply()

func _on_spoke(who: int, text: String, effects: Dictionary) -> void:
	if who != _who or not _waiting:
		return
	_waiting = false
	# The simulation's own verdicts survive the model: if it decided they have had
	# enough of you, they have, whatever words came back.
	var e: Dictionary = _pending["written"].duplicate()
	var key := str(effects.get("offer", "none"))
	var terms: Dictionary = _pending.commitments.get(key, {})
	if not terms.is_empty() and not _pending.has("action_result"):
		var fresh := preload("res://sim/sim_commitment.gd").choices(_world, _who)
		if _pending.leave or fresh.get(key, {}) != terms or _world.people.gap(_who, _world.player) > 3.0:
			text = "I can't offer that now."
			key = "none"
			terms = {}
	if effects.get("use_receipt", false):
		if _pending.has("action_result"):
			text = str(_pending.action_result)
		elif not terms.is_empty():
			text = "Here are the terms: " + str(terms.label) + ". Do you agree?"
		else:
			text = "I can't promise that."
	if bool(_pending.get("leave", false)):
		e["leave"] = true
	_history.append({"role": "assistant", "content": text})
	while _history.size() > 12:
		_history.remove_at(0)
	_drop_waiting()
	_finish(text, e)
	if not _pending.has("action_result"):
		_show_commitment(key)
	if not _accept.visible:
		_restore_offer()

func _resolve_turn(key: String, grounding: String) -> String:
	if not _waiting or _ended or is_queued_for_deletion():
		return ""
	if _pending.has("action_result"):
		return "Already resolved: " + str(_pending.action_result)
	var item: Dictionary = _pending.commitments.get(key, {})
	if item.is_empty():
		return grounding
	if key == "hear_plot":
		var outcome := preload("res://sim/sim_plot.gd").hear(_world, _who, str(_pending.said))
		_pending["action_result"] = outcome
		_drop_waiting()
		_record_result(outcome)
		return "Your decision about the proposal is settled: " + outcome + " Answer in character about your feelings and allegiance. Keep the discussion at the level of loyalties and consequences."
	var current := preload("res://sim/sim_commitment.gd").choices(_world, _who)
	if current.get(key, {}) != item or item.get("immediate", false):
		var result := preload("res://sim/sim_commitment.gd").accept(_world, _who, key, item)
		_pending["action_result"] = result
		_drop_waiting()
		_record_result(result)
		return "The world has already resolved your action. Exact outcome (visitor's perspective): " + result
	return grounding

func _record_result(result: String) -> void:
	var record := _world.people.talk_of(_who, _world.people.given_name[_world.player])
	record["last_result"] = result
	_push("[i]%s[/i]" % result.replace("[", "[lb]"))
	_detail.text = _describe(_who)

func _on_failed(who: int, reason: String) -> void:
	if who != _who or not _waiting:
		return
	_waiting = false
	_drop_waiting()
	if _mind != null:
		_mind.last_error = reason
	# the written answer, so a model that is slow or missing never costs you the line
	_push("[i]Local voice unavailable. Using built-in local dialogue.[/i]")
	_offline_reply()

func _offline_reply() -> void:
	if _pending.has("action_result"):
		_finish(str(_pending.action_result), _pending.written)
		return
	var said := str(_pending.said).to_lower()
	var available: Dictionary = _pending.commitments
	var key := ""
	if ("help" in said or "spare" in said) and ("house" in said or "timber" in said or "stone" in said):
		for material: String in ["stone", "timber"]:
			if available.has("help_" + material) and (material in said or "house" in said):
				key = "help_" + material
				break
	if "show me" in said or "take me" in said or "lead me" in said or "travel" in said or "walk with" in said:
		if ("job" in said or "shift" in said) and available.has("guide_job"):
			key = "guide_job"
		elif "market" in said:
			key = "guide_market"
		elif "tavern" in said or "inn" in said:
			key = "guide_tavern"
		elif "work" in said:
			key = "guide_worksite"
		for option: String in available:
			if option.begins_with("guide_town_") and str(available[option].venue).to_lower() in said:
				key = option
				break
	elif "job" in said or "looking for work" in said:
		key = "job"
	if available.has(key) and not _pending.leave:
		var line := "Come with me. I'll show you the %s." % available[key].get("venue", "") if key != "job" else str(available[key].label)
		if key.begins_with("guide_town_"):
			line = "I'm going to %s. Come along with me." % available[key].venue
		if key.begins_with("help_"):
			line = "I can bring a load of %s to your lot." % available[key].material
		_finish(line, _pending.written)
		_show_commitment(key)
	else:
		_finish(str(_pending.written.text), _pending.written)
	if not _accept.visible:
		_restore_offer()

func _drop_waiting() -> void:
	if not _lines.is_empty() and _lines[_lines.size() - 1].contains("…"):
		_lines.remove_at(_lines.size() - 1)

func _finish(text: String, effects: Dictionary) -> void:
	_world.people.remember_exchange(_who, _world.people.given_name[_world.player], _world.day, str(_pending["said"]), text)
	_world.player_apply(_who, effects, _pending.get("utt", {}))
	_say(text)
	_refresh_topics()
	if bool(effects.get("leave", false)):
		_ended = true
		_world.player_leave(_who)
		_entry.editable = false
		_topics.hide()
		_push("[color=#8C8372]They turn away.[/color]")
	# The caret stays in the field. _submit grabs focus on the way in, but a reply that
	# arrives a moment later lands outside that call, so it is taken again here —
	# deferred, because the log is still being rebuilt at this point.
	_focus.call_deferred()

func holding_attention() -> bool:
	return not _ended

func check_availability() -> void:
	if _ended:
		return
	var p := _world.people
	var hour := float(_world.tick % SimDef.TICKS_PER_DAY) * 24 / SimDef.TICKS_PER_DAY
	var reason := ""
	var record := p.talk_of(_who, p.given_name[_world.player])
	if not p.is_alive(_who) or not p.is_alive(_world.player):
		reason = "The conversation ends."
	elif p.need_of(_who, SimDef.ND_REST) >= 0.75 or (hour < 5 or hour >= 22) and p.task[_who] == SimWorld.T_SLEEP:
		reason = "I need some sleep. Let's talk later."
	elif p.need_of(_who, SimDef.ND_HUNGER) >= 0.7:
		reason = "I need to find something to eat."
	elif _world.tick < int(record.get("busy_until", 0)):
		reason = "Give me a little time. I've something to see to."
	elif _world.tick - _started >= 12:
		record["busy_until"] = _world.tick + 8
		reason = "I'd better get back to my day. See you around."
	if reason.is_empty():
		return
	_ended = true
	if _waiting:
		_drop_waiting()
		_waiting = false
	_accept.hide()
	_entry.editable = false
	_topics.hide()
	_world.player_leave(_who)
	_say(reason)

func _say(reply: String) -> void:
	if reply == "":
		reply = "..."
	_push("[color=#2B2620][b]%s[/b] —[/color] %s" % [_world.people.given_name[_who], reply.replace("[", "[lb]")])
	_detail.text = _describe(_who)

func _push(line: String) -> void:
	if _docked:
		line = line.replace("[color=#5E564A]", "[color=#ffc781]")
		line = line.replace("[color=#8E2B20]", "[color=#ffc781]")
		line = line.replace("[color=#8C8372]", "[color=#a7bac6]")
		line = line.replace("[color=#2B2620]", "[color=#65e7cf]")
	_lines.append(line)
	while _lines.size() > HISTORY:
		_lines.remove_at(0)
	_log.text = "\n\n".join(_lines)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed \
		and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
