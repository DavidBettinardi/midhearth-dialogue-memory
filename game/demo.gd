extends MarginContainer

const SAVE := "user://memory.cfg"
const VISITOR := "Visitor"

var people := SimPeople.new()
var lore := SimFacts.new()
var tick := 1
var resident := 0
var pending := ""
var history: Array = []
var output := RichTextLabel.new()
var input := LineEdit.new()
var status := Label.new()
var roster := OptionButton.new()

func _ready() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var title := Label.new()
	title.text = "Midhearth dialogue lab"
	title.add_theme_font_size_override("font_size", 29)
	column.add_child(title)
	for name_text in people.given_name:
		roster.add_item(name_text)
	column.add_child(roster)
	roster.item_selected.connect(_select)
	column.add_child(status)
	output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	output.scroll_following = true
	column.add_child(output)
	input.placeholder_text = "Ask what happened to the bridge…"
	input.text_submitted.connect(_submit)
	column.add_child(input)
	Mind.spoke.connect(_model_answer)
	Mind.failed.connect(_model_failed)
	_seed_demo()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		people.talks = cfg.get_value("memory", "talks", people.talks)
		tick = cfg.get_value("memory", "tick", tick)
	_select(0)
	input.grab_focus()
	Mind.probe()

func _process(_delta: float) -> void:
	status.text = Mind.setup_text + ("   Waiting for a reply…" if not pending.is_empty() else "")

func _seed_demo() -> void:
	lore.all_names = people.given_name.duplicate()
	var flood := "The north bridge lost two boards in the flood. The south track is passable."
	var repair := "The mill's wheel needs a new pin."
	var flood_id := lore.add_fact(flood, 0, "ford", 1)
	var repair_id := lore.add_fact(repair, 0, "mill", 1)
	lore.give(people, 0, flood_id, flood, 0, 1, tick)
	lore.give(people, 1, repair_id, repair, 1, 1, tick)

func _select(id: int) -> void:
	resident = id
	history.clear()
	output.text = "Speak with %s. Each resident has their own knowledge and conversation history.\n\n" % people.given_name[id]

func _submit(words: String) -> void:
	if words.strip_edges().is_empty() or not pending.is_empty():
		return
	pending = words.strip_edges()
	tick += 1
	input.clear()
	roster.disabled = true
	output.add_text("You: " + pending + "\n")
	var facts := lore.recall(people, resident, pending, 4, tick)
	var known: Array = []
	for record in facts:
		known.append({"text": record.text, "source": "witnessed" if record.hops == 0 else "heard"})
	var dossier := {"name": people.given_name[resident], "known_events": known,
		"conversation_voice": "Brief, direct and sparing with reassurance." if resident == 0 else "Friendly, curious and slow to assert a rumor.",
		"my_conversations_with_this_person": people.recall_exchanges(resident, VISITOR, words)}
	if not Mind.say_to(resident, dossier, pending, history):
		_fallback()

func _model_answer(who: int, reply: String, _effects: Dictionary) -> void:
	if who != resident or pending.is_empty():
		return
	if reply.is_empty():
		_fallback()
	else:
		_finish(reply, "local model")

func _model_failed(who: int, _reason: String) -> void:
	if who == resident and not pending.is_empty():
		_fallback()

func _fallback() -> void:
	var words := pending.to_lower()
	if resident == 0 and ("bridge" in words or "flood" in words):
		_finish("I saw two boards missing from the north bridge after the flood. The south track was passable.", "built-in")
	elif resident == 1 and ("mill" in words or "wheel" in words):
		_finish("I heard the wheel needs a new pin. I haven't seen it myself.", "built-in")
	else:
		_finish("I couldn't tell you that.", "built-in")

func _finish(words: String, source: String) -> void:
	output.add_text("%s (%s): %s\n\n" % [people.given_name[resident], source, words])
	people.remember_exchange(resident, VISITOR, 1, pending, words)
	history.append({"role": "user", "content": pending})
	history.append({"role": "assistant", "content": words})
	if history.size() > 12:
		history = history.slice(-12)
	var cfg := ConfigFile.new()
	cfg.set_value("memory", "talks", people.talks)
	cfg.set_value("memory", "tick", tick)
	cfg.save(SAVE)
	pending = ""
	roster.disabled = false
	input.grab_focus()
