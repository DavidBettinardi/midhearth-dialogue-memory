extends RefCounted

## Stable voice differences come from the same identity on every load. Current
## feelings and the listener's history change the reading of an individual turn.
static func voice_axis(seed_text: String, id: int, axis: String) -> float:
	return float(("%s/%d/%s" % [seed_text, id, axis]).sha256_text().left(6).hex_to_int()) / 16777215.0

# Mixed feelings require both ingredients. Only the strongest salient reading
# enters a turn, so a quiet morning need not acquire an emotional explanation.
static func appraisal(felt: PackedFloat32Array, trust: float) -> String:
	var fear := felt[SimDef.EM_FEAR]
	var anger := felt[SimDef.EM_ANGER]
	var grief := felt[SimDef.EM_GRIEF]
	var shame := felt[SimDef.EM_SHAME]
	var joy := felt[SimDef.EM_JOY]
	var lonely := felt[SimDef.EM_LONELY]
	var readings := {
		"resentment": minf(anger, -trust),
		"embarrassment": minf(shame, fear),
		"remorse": minf(shame, grief),
		"longing": minf(grief, lonely),
		"bittersweet affection": minf(joy, grief),
		"tenderness": minf(joy, trust),
		"apprehension": minf(fear, -trust),
		"frustration": minf(anger, lonely),
		"vulnerability": minf(fear, trust),
		"eagerness for company": minf(joy, lonely),
	}
	var strongest := 0.18
	var result := ""
	for feeling: String in readings:
		if readings[feeling] > strongest:
			strongest = readings[feeling]
			result = feeling
	return result

static func interpret(world, id: int) -> String:
	var p: SimPeople = world.people
	var felt := p.felt_feel(id)
	var trust := p.aff(id, world.player) if world.player >= 0 else 0.0
	var curiosity := p.trait_of(id, SimDef.TR_CURIOSITY)
	var nerve := p.trait_of(id, SimDef.TR_NERVE)
	var aggression := p.trait_of(id, SimDef.TR_AGGRESSION)
	var warmth := 0.65 * p.disposition(id, SimPeople.EMPATHY) + 0.35 * p.trait_of(id, SimDef.TR_LOYALTY)
	var talk := p.disposition(id, SimPeople.TALK) + 0.18 * felt[SimDef.EM_LONELY] - 0.22 * felt[SimDef.EM_FEAR]
	var charm := p.disposition(id, SimPeople.CHARM) * 0.75 + nerve * 0.25
	var privacy := p.disposition(id, SimPeople.PRIVACY) + 0.32 * felt[SimDef.EM_SHAME] + 0.3 * felt[SimDef.EM_GRIEF] - trust * 0.45
	var cues := PackedStringArray()
	var mixed := appraisal(felt, trust)
	if not mixed.is_empty():
		cues.append("There is some %s in how you take this encounter. Let it color what you choose to say." % mixed)
	if talk < 0.30:
		cues.append("A few well-chosen words usually suffice. Leave room for silence.")
	elif talk > 0.72:
		cues.append("Once interested you run on, follow a side thought, then come back to the point.")
	else:
		cues.append("Talk easily and plainly, with ordinary conversational timing.")
	if felt[SimDef.EM_ANGER] > 0.45 or aggression > 0.63 and warmth < 0.54:
		cues.append("You hear a challenge readily. Push back directly when someone presses you.")
	elif warmth > 0.62:
		cues.append("Another person's trouble catches your attention. Show care through a particular observation or a practical kindness.")
	elif charm > 0.70:
		cues.append("You enjoy putting people at ease. A deft turn of phrase or gentle teasing comes easily.")
	elif warmth < 0.33:
		cues.append("You listen for what the other person wants from you. You seldom volunteer reassurance.")
	if world.player >= 0:
		var reputation := p.believed_rep(id, p.given_name[world.player])
		if reputation < -0.15 and felt[SimDef.EM_FEAR] + felt[SimDef.EM_ANGER] > 0.22:
			cues.append("What you have heard about this visitor makes their motives suspect.")
		elif reputation > 0.15 and felt[SimDef.EM_JOY] + felt[SimDef.EM_LONELY] > 0.22:
			cues.append("This visitor has earned a good name. You feel easier confiding in them.")
	if felt[SimDef.EM_ANGER] > 0.24 and p.disposition(id, SimPeople.COMPOSURE) > 0.6:
		cues.append("You feel irritated but can hear the visitor out before deciding.")
	var age := p.winters(id, world.day)
	if age < 18 or (world.player >= 0 and p.winters(world.player, world.day) < 18):
		cues.append("Keep the exchange nonflirtatious. Personal questions about courtship can feel awkward; family and friendship are familiar ground.")
	elif privacy > 0.70 or trust < -0.25:
		cues.append("Your intimate life is private. A stranger prying into your marriage feels intrusive. General talk about love is a different matter.")
	elif (p.affairs[id] > 0 or p.libido[id] > 0.58 and charm > 0.58) and felt[SimDef.EM_GRIEF] < 0.35:
		cues.append("You enjoy romantic attention, even when commitment complicates it. If the visitor actually invites flirtation, test the mood with playful ambiguity. Respect disinterest.")
	elif curiosity > 0.50 or felt[SimDef.EM_LONELY] > 0.4:
		cues.append("A personal question can feel like an opening. You wonder what brought it up and may share your own view.")
	else:
		cues.append("You can discuss love matter-of-factly. Let your experience and how well you know the visitor determine what you disclose.")
	return " ".join(cues)
