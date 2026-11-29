class_name SimFacts
extends RefCounted

## What happened, and what people think happened.
##
## A fact is a sentence that is true. A belief is one person's copy of it, which is
## only as true as the chain it arrived down. Every retelling runs through corrupt(),
## which swaps a name or a place with a probability that rises with the number of hops
## and falls with the honesty of whoever is speaking. Nobody ever checks, and the
## opinion ledger keys on the NAME in the sentence — so a drifted rumour hangs a
## killing on a man who was nowhere near it, and the island treats him accordingly.
##
## This is the one part of the simulation where the text is load-bearing rather than
## decorative, which is why facts are stored as strings and not as structured events.

const DEF := preload("res://sim/sim_def.gd")

## One entry per thing that actually happened.
var facts: Array = []
## Every name and town currently on the island, so a rumour has somewhere wrong to go.
var all_names: PackedStringArray = PackedStringArray()
var all_towns: PackedStringArray = PackedStringArray()

## How many beliefs one head holds. Kept by importance, not recency, so a killing is
## not pushed out by a week of weather.
const BELIEF_MAX: int = 14
## After this many retellings a story stops travelling.
const MAX_HOPS: int = 5

var retellings: int = 0
var corruptions: int = 0

func add_fact(truth: String, valence: float, place: String, today: int) -> int:
	var id: int = facts.size()
	facts.append({
		"id": id, "truth": truth, "valence": valence, "place": place,
		"at": today, "imp": SimTag.importance(truth, valence),
	})
	return id

func fact(i: int) -> Dictionary:
	return facts[i]

## A retelling. Each hop can move the place, move a name, or soften the verb; a liar
## moves things sooner. The result is still a sentence somebody believes.
func corrupt(rng: SimRng, text: String, hops: int, honesty: float) -> String:
	# 86% of retellings mutated at the first setting, so no story survived a single
	# mouth intact. A rumour should be able to travel one hop and still be true.
	var p: float = clampf(0.10 + float(hops) * 0.10 + (1.0 - honesty) * 0.22, 0.0, 0.7)
	var out: String = text
	var did: bool = false

	if rng.f() < p * 1.2 and all_towns.size() > 2:
		for i in all_towns.size():
			if out.contains(all_towns[i]):
				var other: String = all_towns[rng.i(all_towns.size())]
				if other != all_towns[i]:
					out = out.replace(all_towns[i], other)
					did = true
				break

	if rng.f() < p * 1.3 and all_names.size() > 2:
		for i in all_names.size():
			if out.contains(all_names[i]):
				var other2: String = all_names[rng.i(all_names.size())]
				if other2 != all_names[i]:
					out = out.replace(all_names[i], other2)
					did = true
				break

	# the deed itself grows or shrinks in the telling
	if rng.f() < p * 0.5:
		if out.contains(" struck "):
			out = out.replace(" struck ", " near killed ")
			did = true
		elif out.contains(" threatened "):
			out = out.replace(" threatened ", " drew on ")
			did = true
		elif out.contains(" robbed "):
			out = out.replace(" robbed ", " stripped ")
			did = true

	if did:
		corruptions += 1
	return out

## Put a belief in a head. Returns true if it was new to them.
func give(people: SimPeople, id: int, fact_id: int, text: String, hops: int, today: int, tick: int, source: int = -1) -> bool:
	var bl: Array = people.beliefs[id]
	for b in bl:
		if int(b["fact"]) == fact_id:
			# a shorter chain overwrites a longer one: hearing it from the horse's
			# mouth corrects what you heard third-hand
			if hops < int(b["hops"]):
				b["text"] = text
				b["hops"] = hops
				b["source"] = source
			return false
	var imp: int = int(facts[fact_id]["imp"]) if fact_id >= 0 and fact_id < facts.size() else 3
	bl.append({"fact": fact_id, "text": text, "hops": hops, "day": today, "imp": imp, "last": tick, "source": source})
	if bl.size() > BELIEF_MAX:
		var worst: int = 0
		var ws: float = 1e9
		for j in bl.size():
			var b2: Dictionary = bl[j]
			var s: float = float(int(b2["imp"])) * 2.0 - float(tick - int(b2["last"])) * 0.05
			if s < ws:
				ws = s
				worst = j
		bl.remove_at(worst)
	# the news lands as an opinion at once — this is what makes reputation O(1) rather
	# than a scan of every rumour on the island
	_appraise_into(people, id, text, hops, today)
	return true

## Turn a sentence into an opinion about whoever the sentence blames.
func _appraise_into(people: SimPeople, id: int, text: String, hops: int, today: int) -> void:
	var r: Array = SimTag.appraise(text)
	var dv: float = float(r[0])
	var tags: int = int(r[1])
	if dv == 0.0 and tags == 0:
		return
	var who: String = actor_in(text)
	if who == "":
		return
	# a story loses force with every mouth it has been through
	var fade: float = 1.0 / (1.0 + float(hops) * 0.5)
	people.op_set(id, who, dv * fade, tags, 0.25 * fade, today)

## Deeds read "<actor> did something to <other> at <place>", so the first name in the
## sentence is the one blamed or credited. Being robbed must not ruin the victim's
## name — but a corrupted name in the actor slot still gets the blame, which is the
## whole point of letting rumour drift.
func actor_in(text: String) -> String:
	var best: String = ""
	var bi: int = 1 << 30
	for nm in all_names:
		var i: int = text.find(nm)
		if i >= 0 and i < bi:
			bi = i
			best = nm
	return best

## What comes to mind: recent, important, and relevant to what is being talked about.
## People retell what retrieval surfaces, not a memory picked at random.
func recall(people: SimPeople, id: int, query: String, k: int, tick: int) -> Array:
	var bl: Array = people.beliefs[id]
	if bl.is_empty():
		return []
	var qw: PackedStringArray = query.to_lower().split(" ", false)
	var scored: Array = []
	for b in bl:
		var rec: float = pow(0.995, float(tick - int(b["last"])) / float(DEF.TICKS_PER_DAY))
		var imp: float = float(int(b["imp"])) / 10.0
		var rel: float = 0.0
		if not qw.is_empty():
			var low: String = str(b["text"]).to_lower()
			var hit: int = 0
			for w in qw:
				if w.length() > 2 and low.contains(w):
					hit += 1
			rel = float(hit) / float(qw.size())
		scored.append({"b": b, "s": rec + imp + rel})
	scored.sort_custom(func(x, y): return float(x["s"]) > float(y["s"]))
	var out: Array = []
	for i in mini(k, scored.size()):
		var b3: Dictionary = scored[i]["b"]
		b3["last"] = tick
		out.append(b3)
	return out

## How the island as a whole reads a name, and what it has hung on it. Read off the
## opinion ledgers rather than re-derived from every rumour in the world.
func standing_of(people: SimPeople, nm: String) -> Dictionary:
	var s: float = 0.0
	var carriers: int = 0
	var tags: int = 0
	for id in people.count:
		if people.alive[id] == 0:
			continue
		var o: Variant = people.op[id].get(nm, null)
		if o == null:
			continue
		carriers += 1
		s += float(o["v"])
		tags |= int(o["t"])
	return {
		"score": 0.0 if carriers == 0 else clampf(s / float(carriers), -3.0, 3.0),
		"carriers": carriers,
		"tags": SimTag.tag_list(tags),
	}
