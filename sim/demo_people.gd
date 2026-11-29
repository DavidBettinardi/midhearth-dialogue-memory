class_name SimPeople
extends RefCounted

# Minimal adapter for the demo. The ledger methods below come from Midhearth.
var beliefs := [[], []]
var grudges := [[], []]
var op := [{}, {}]
var talks := [{}, {}]
var given_name := PackedStringArray(["Mara", "Tobin"])
var count := 2
var alive := PackedByteArray([1, 1])

func op_get(id: int, nm: String) -> Variant:
	return op[id].get(nm, null)

## Reputation as this one person believes it, which is the only reputation that ever
## drives a decision.
func believed_rep(id: int, nm: String) -> float:
	var o: Variant = op[id].get(nm, null)
	return 0.0 if o == null else clampf(float(o["v"]), -3.0, 3.0)

func op_set(id: int, nm: String, dv: float, tags: int, conf: float, today: int) -> void:
	if nm == given_name[id] or nm == "":
		return
	var d: Dictionary = op[id]
	var o: Variant = d.get(nm, null)
	if o == null:
		# Room is made BEFORE the new entry goes in, and the order is the whole bug.
		#
		# This used to insert first and trim afterwards. A fresh entry is
		# {v: 0, c: 0, d: today}, so it scores |v| * 2 + c - age * 0.02 = exactly
		# 0.0 — the lowest score any entry holding an actual opinion can reach. A
		# person whose table was already full therefore inserted the new opinion
		# and erased it again on the same call, and went on silently not having
		# one. Measured: a pact probe check for "going back on your word costs you
		# their regard" failed with the opinion still null immediately after
		# op_set, with the table at 12 of 12.
		#
		# A full table should cost the faintest, stalest thing in it. Never the
		# thing just learned, which is the one item in there that is certainly
		# still true.
		_op_trim(id, today, 1)
		o = {"v": 0.0, "c": 0.0, "t": 0, "d": today}
		d[nm] = o
	o["v"] = clampf(float(o["v"]) + dv, -3.0, 3.0)
	o["c"] = clampf(float(o["c"]) + conf, 0.0, 1.0)
	o["t"] = int(o["t"]) | tags
	o["d"] = today

func talk_of(id: int, nm: String) -> Dictionary:
	var d: Dictionary = talks[id]
	var r: Variant = d.get(nm, null)
	if r == null:
		r = {"n": 0, "t": -99999, "asked": {}, "vex": 0.0, "met": 0}
		d[nm] = r
		# only a few people ever get this far with one person; the oldest goes
		if d.size() > 6:
			var oldest: String = ""
			var ot: int = 1 << 60
			for k in d.keys():
				if int(d[k]["t"]) < ot:
					ot = int(d[k]["t"])
					oldest = str(k)
			if oldest != "" and oldest != nm:
				d.erase(oldest)
	return r

## A fresh exchange, or the same one continuing? A gap long enough to have walked away
## and come back resets how tired of you they are, but not what they remember being
## asked — that is the point of it.
func talk_turn(id: int, nm: String, now: int, topic: int, lapse: int, line := "") -> Dictionary:
	var r: Dictionary = talk_of(id, nm)
	var fresh: bool = now - int(r["t"]) > lapse
	if fresh:
		r["vex"] = 0.0
	r["n"] = int(r["n"]) + 1
	r["t"] = now
	r["met"] = int(r["met"]) + (1 if fresh else 0)
	var asked: Dictionary = r["asked"]
	var key: Variant = line.strip_edges().to_lower().trim_suffix("?").trim_suffix(".") if line != "" else topic
	var before: int = int(asked.get(key, 0)) if not fresh else 0
	if asked.size() >= 64 and not asked.has(key):
		asked.erase(asked.keys()[0])
	asked[key] = before + 1
	r["asked"] = asked
	# how many times they have already answered THIS, which is what decides the tone
	r["again"] = before
	r["fresh"] = fresh
	return r

func remember_exchange(id: int, nm: String, day: int, said: String, answer: String) -> void:
	var record := talk_of(id, nm)
	var exchanges: Array = record.get("exchanges", [])
	exchanges.append({"day": day, "they_said": said.left(800), "i_replied": answer.left(800)})
	if exchanges.size() > 64:
		exchanges.pop_front()
	record["exchanges"] = exchanges

func recall_exchanges(id: int, nm: String, query: String) -> Array:
	var exchanges: Array = talk_of(id, nm).get("exchanges", [])
	var recent := maxi(0, exchanges.size() - 4)
	var matches := []
	for i in recent:
		var score := 0
		var words := str(exchanges[i]["they_said"]).to_lower().split(" ", false)
		for term in query.to_lower().replace("?", "").split(" ", false):
			if term.length() >= 4 and term in words:
				score += 1
		if score > 0:
			matches.append([score, i])
	matches.sort()
	var selected := []
	for i in mini(4, matches.size()):
		selected.append(matches[-1-i][1])
	selected.sort()
	var result := []
	for i in selected:
		result.append(exchanges[i])
	result.append_array(exchanges.slice(recent))
	return result

func _op_trim(id: int, today: int, room: int = 0) -> void:
	var d: Dictionary = op[id]
	if d.size() + room <= SimTag.OPMAX:
		return
	# Nobody forgets what they think of a man they are holding something against. The
	# grudge book is consulted by name, so an opinion about somebody you have a
	# grievance with is weighted to survive the trim.
	#
	# This was found by the week probe going red on "and thinks less of you than they
	# did" while "the person let down holds it against you" still passed: the grudge
	# was there and the opinion had been trimmed out from under it. The cause was
	# meetings roughly doubling, which doubled how fast anybody's twelve slots churn —
	# so a person could hold a grudge about a broken promise and have no opinion of the
	# man who broke it, which is not a thing a person does.
	var weight: Dictionary = {}
	for g in grudges[id]:
		var nm: String = str(g["name"])
		if nm != "":
			weight[nm] = maxf(float(weight.get(nm, 0.0)), float(g["w"]))
	var worst: String = ""
	var ws: float = 1e9
	for k in d:
		var o: Dictionary = d[k]
		var s: float = absf(float(o["v"])) * 2.0 + float(o["c"]) - float(today - int(o["d"])) * 0.02
		s += float(weight.get(k, 0.0)) * 2.0
		# And the positive half of the same rule. An opinion that came out of a
		# dealing between the two of you is first hand; one that came out of what
		# somebody said about a name is not, and the first should outlast the second.
		# See `SimTag.DEALT` for what this is worth and why it is not simply
		# "anybody you have feelings about".
		# Eight, and the size is the rule rather than a dial. `absf(v) * 2 + c` tops
		# out at seven, so this cannot be outweighed by any opinion however strong:
		# hearsay is forgotten before first-hand dealings, and among first-hand
		# dealings the faintest and stalest still goes.
		#
		# It was 1.5 first, which was not enough and measured so. A man who takes an
		# errand and does not come gets an opinion of -0.4 with a grudge behind it —
		# and `_op_trim` dropped it **at a score of 3.600**, because it was the
		# weakest of eighteen opinions an old resident holds about people he has known
		# all his life. Then a later part-delivery wrote a FRESH +0.05 entry, so the
		# man who had been let down ended the week thinking BETTER of the player than
		# before he was let down.
		#
		# Which is the warning this file already wrote down from the other side: the
		# stranger is the cheapest entry in every full table, and he is the one person
		# the whole game is about. A nudge does not answer that. The claim has to be
		# absolute — what happened between the two of you is not in competition with
		# what you have heard about anybody.
		if int(o["t"]) & SimTag.DEALT != 0:
			s += 8.0
		if s < ws:
			ws = s
			worst = k
	if worst != "":
		d.erase(worst)
