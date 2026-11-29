# Extracts from Midhearth's SimWorld. These methods depend on the full world.

func player_say_to(target: int, text: String) -> String:
	if player == DEF.NONE or not people.is_alive(target):
		return ""
	var me: String = people.given_name[player]
	var utt: Dictionary = SimSpeech.parse(self, text, me, target)
	# What they remember of being asked, before they answer: the record is what makes a
	# second asking a different event. A gap of two minutes of world time counts as
	# having walked away and come back.
	var rec: Dictionary = people.talk_turn(target, me, tick, int(utt["topic"]), 120, text)
	utt["rec"] = rec
	utt["patience"] = people.patience(target, me)
	var r: Dictionary = SimSpeech.reply(self, target, utt, me)
	_apply_reply(target, r)
	# And you come away holding whatever they just passed on.
	_hear(player, r)
	# They stand still and face you while this is going on
	player_attend(target)
	if bool(r.get("leave", false)):
		people.attend[target] = 0      # they have walked off, and meant it
	_learn_from_player(target, utt, r)
	people.remember_exchange(target, me, day, text, str(r["text"]))
	return str(r["text"])

## Everything the voice layer needs for one utterance, and everything the simulation
## has already decided about it. Called instead of `player_say_to` when a model is
## answering: the record of the turn, the patience, the walking-off and the written
## fallback all happen here, so the model is never the thing that decides a
## consequence. It only finds the words.
func player_prepare(target: int, text: String) -> Dictionary:
	if player == DEF.NONE or not people.is_alive(target):
		return {}
	var me: String = people.given_name[player]
	var utt: Dictionary = SimSpeech.parse(self, text, me, target)
	var rec: Dictionary = people.talk_turn(target, me, tick, int(utt["topic"]), 120, text)
	utt["rec"] = rec
	utt["patience"] = people.patience(target, me)
	player_attend(target)
	# The written answer is produced either way: it is what gets used if the model is
	# not there, and it is the measure of what the model is replacing.
	var written: Dictionary = SimSpeech.reply(self, target, utt, me)
	# Carried on the utterance so `player_apply` can decide whether the model voiced it.
	utt["told"] = written.get("told", null)
	var dossier := SimSpeech.dossier(self, target, me)
	var available := preload("res://sim/sim_commitment.gd").choices(self, target)
	var standing: Dictionary = rec.get("standing_offer", {})
	if not standing.is_empty() and available.get(standing.key, {}) == standing.terms:
		dossier["your_outstanding_offer"] = standing.terms.label
		for key in available.keys():
			if key != standing.key and not available[key].get("immediate", false):
				available.erase(key)
	var terms := {}
	for key in available:
		terms[key] = available[key].label
	dossier["available_commitments"] = terms
	dossier["last_world_outcome_with_visitor"] = rec.get("last_result", "")
	var local := people.at[target]
	if local >= 0:
		var prior := []
		for plot in towns[local].get("plots", {}).values():
			if plot.who == target:
				prior.append(plot.account)
		if not prior.is_empty():
			dossier["my_private_allegiances"] = prior
	dossier["conversation_voice"] = preload("res://sim/sim_conversation.gd").interpret(self, target)
	dossier["my_conversations_with_this_person"] = people.recall_exchanges(target, me, text)
	return {
		"commitments": available,
		"said": text,
		"utt": utt,
		"dossier": dossier,
		# what is true of them this turn, stated outright rather than left to be
		# noticed in the dossier
		"direction": SimSpeech.direction(self, target, utt, me),
		"written": written,
		"again": int(rec.get("again", 0)),
		"patience": float(utt["patience"]),
		# pushed past what they will take: the simulation ends the conversation, not
		# the model, and not the words
		"leave": bool(written.get("leave", false)),
	}

## Apply what an utterance did, whoever found the words for it. The effects go through
## the same layers as every other reply, so a conversation still moves opinions, feeds
## the gossip and can be walked away from.
func player_apply(target: int, r: Dictionary, utt: Dictionary) -> void:
	if player == DEF.NONE or not people.is_alive(target):
		return
	var e: Dictionary = r.duplicate()
	# The model names a feeling; the amount is not its business. One sentence stirs a
	# little and the existing decay takes it from there.
	var feel: String = str(e.get("feel", "none"))
	e.erase("feel")
	if feel != "none":
		var k: int = DEF.EMOS.find(feel)
		if k >= 0:
			people.stir(target, k, 0.22)
	_apply_reply(target, e)
	# What the model voiced, if it voiced the thing the dossier gave it: `_hear` tests
	# the sentence against the belief, so a model that changed the subject teaches you
	# nothing and the written answer, which quotes it whole, always does.
	var carry: Dictionary = {"text": str(r.get("text", "")),
		"told": utt.get("told", null)}
	_hear(player, carry)
	if bool(r.get("leave", false)):
		people.attend[target] = 0
	_learn_from_player(target, utt, r)

## Hold someone in a conversation: they stop walking their task out from under it and
## they turn to face whoever is speaking.
func player_attend(id: int) -> void:
	if player == DEF.NONE or not people.is_alive(id):
		return
	people.attend[id] = tick + 25
	people.tx[id] = people.px[id]
	people.tz[id] = people.pz[id]
	people.facing[id] = atan2(people.px[player] - people.px[id],
		people.pz[player] - people.pz[id])

## The player stepped away. They go back to whatever they were doing.
func player_leave(id: int) -> void:
	if id >= 0 and id < people.count:
		people.attend[id] = 0

## What you say to someone changes what they hold. Telling a person that somebody is a
## thief moves their opinion of that somebody — by how far they trust YOU, which is
## already in their ledger — and the claim becomes a thing they can repeat, so it
## enters the gossip layer and travels like anything else. This is the whole of
## "learning from the player": no new store, the existing ones.
func _learn_from_player(id: int, utt: Dictionary, r: Dictionary) -> void:
	if bool(utt.get("q", false)) or int(utt["topic"]) != SimSpeech.TOPIC_PERSON:
		return
	var stance: int = int(utt["stance"])
	if stance != SimSpeech.ST_HOSTILE and stance != SimSpeech.ST_WARM:
		return
	var about: String = str(utt["subject"])
	var me: String = people.given_name[player]
	if about == "" or about == me or about == people.given_name[id]:
		return
	# how much your word is worth to them
	var trust: float = 0.25
	var o: Variant = people.op_get(id, me)
	if o != null:
		trust = clampf(0.25 + float(o["v"]) * 0.35, 0.0, 0.8)
	var dv: float = (-0.5 if stance == SimSpeech.ST_HOSTILE else 0.4) * trust
	if absf(dv) < 0.04:
		return
	people.op_set(id, about, dv, 0, 0.2 * trust, day)
	# and it is now something they heard, which means it can be passed on
	var said: String = "%s says %s is %s" % [me, about,
		"not to be trusted" if stance == SimSpeech.ST_HOSTILE else "a good sort"]
	var fid: int = lore.add_fact(said + ".", 0.5, _town_name(people.at[id]), day)
	# one hop, because they have it from you and not from seeing it
	if lore.give(people, id, fid, said + ".", 1, day, tick):
		told += 1

## Say something to whoever is standing near you.

func _hear(listener: int, r: Dictionary) -> void:
	if listener < 0 or not people.is_alive(listener):
		return
	var t: Variant = r.get("told", null)
	if t == null:
		return
	var told: Dictionary = t
	var fid: int = int(told.get("fact", -1))
	if fid < 0:
		return
	# Only if it was actually said. The written answers quote the belief whole, so
	# this is free for them; a model answering from the dossier may have changed the
	# subject instead, and a thing nobody voiced is not a thing you were told.
	var said: String = str(r.get("text", "")).to_lower()
	if said != "":
		var carried: bool = false
		for word in str(told["text"]).to_lower().split(" ", false):
			if word.length() >= 4 and said.contains(word):
				carried = true
				break
		if not carried:
			return
	if lore.give(people, listener, fid, str(told["text"]),
		int(told.get("hops", 0)) + 1, day, tick):
		told_player += 1

func _apply_reply(id: int, r: Dictionary, speaker := -1) -> void:
	var actor := player if speaker < 0 else speaker
	if not people.is_alive(actor):
		return
	var me: String = people.given_name[actor]
	var dv: float = float(r.get("dv", 0.0))
	var tag: int = int(r.get("tag", 0))
	if dv != 0.0 or tag != 0:
		people.op_set(id, me, dv, tag, 0.3, day)
	people.add_aff(id, actor, dv * 0.3)
	if r.has("fear"):
		people.add_need(id, DEF.ND_FEAR, float(r["fear"]))
	if r.has("anger"):
		people.stir(id, DEF.EM_ANGER, float(r["anger"]))
	if r.has("joy"):
		people.stir(id, DEF.EM_JOY, float(r["joy"]))
	people.cool[id] = tick + 30
