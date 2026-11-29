extends RefCounted

static func choices(w: SimWorld, who: int) -> Dictionary:
	var t := w.people.at[who]
	var out := {}
	if t < 0 or w.people.at[w.player] != t or w.people.dest[who] >= 0:
		return out
	var place := str(w.towns[t].name)
	var p := w.people
	if p.stage(who, w.day) != SimDef.STAGE_CHILD:
		out["hear_plot"] = {"immediate": true, "label": "React to an explicit invitation to conspire against a person. Only for an actual proposed killing, never ordinary politics, fiction, warnings or speculation."}
	var cottage: Dictionary = w.towns[t].get("cottage", {})
	if not cottage.is_empty() and not cottage.built and who not in cottage.helpers and p.aff(who, w.player) + p.disposition(who, SimPeople.EMPATHY) > 0.45:
		for material: String in ["timber", "stone"]:
			if cottage[material] < (6 if material == "timber" else 4):
				var stock := w.land.timber if material == "timber" else w.land.stone
				var tile := preload("res://sim/sim_cottage.gd").cell_at(w.person_position(who))
				if w.land.around(tile, 3, stock) >= 0.05:
					out["help_" + material] = {"material": material, "label": "Contribute one load of " + material + " to the visitor's house"}
	var heard := {}
	for belief in p.beliefs[w.player]:
		heard[int(belief.fact)] = true
	for i in range(p.beliefs[who].size() - 1, -1, -1):
		var belief: Dictionary = p.beliefs[who][i]
		if not heard.has(int(belief.fact)):
			out["tell_news"] = {"immediate": true, "fact": belief.fact, "text": belief.text, "hops": belief.hops,
				"label": "Tell the visitor this specific piece of local news: " + str(belief.text)}
			break
	var willing := p.grudge_on(who, w.player) <= 0.3 and p.aff(who, w.player) >= -0.4
	if p.rations[who] > 0:
		out["eat_now"] = {"immediate": true, "label": "Eat one ration from your own pack now."}
		out["share_now"] = {"immediate": true, "label": "Personally give the visitor one of your rations, freely."}
		if willing and w.cash(w.player) >= w.exchange_price(who, w.player):
			out["sell_one_ration"] = {"deal": "buy", "label": "Sell the visitor one ration for %d copper" % roundi(w.exchange_price(who, w.player) * 100)}
	if willing and p.rations[w.player] > 0 and w.cash(who) >= w.exchange_price(w.player, who):
		out["buy_one_ration"] = {"deal": "sell", "label": "Buy one ration from the visitor for %d copper" % roundi(w.exchange_price(w.player, who) * 100)}
	if p.job[who] == SimJob.J_GUARD and p.job[w.player] != SimJob.J_GUARD and w.head_of(t) >= 0 and p.grudge_on(who, w.player) <= 0.2 and p.believed_rep(who, p.given_name[w.player]) >= -0.2:
		out["oath"] = {"deal": "enlist", "label": "Invite the visitor to join the watch of " + place}
	var stall: Dictionary = w.towns[t].get("stall", {})
	if stall.get("owner", -1) == w.player and not p.is_alive(int(stall.get("worker", -1))) and w.cash(w.player) >= 0.08 and p.stage(who, w.day) != SimDef.STAGE_CHILD and p.grudge_on(who, w.player) <= 0.2 and p.aff(who, w.player) >= 0.1:
		out["employment"] = {"deal": "hire", "label": "Offer to provision the visitor's stall for an advance of 8 copper"}
	for pact in SimPact.book_for(w, w.player):
		if pact.from == who and pact.to == w.player and pact.state == SimPact.TAKEN and pact.kind == "bread":
			out["handover"] = {"pact": pact.id, "label": "Accept delivery of the promised rations from the visitor"}
			break
	if w.guide.is_empty():
		for destination in w.towns.size():
			if destination == t or w.dist[t * w.towns.size() + destination] >= 9999:
				continue
			var name := str(w.towns[destination].name)
			out["guide_town_%d" % destination] = {"who": who, "town": t, "destination": destination,
				"venue": name, "goal": w.town_center(destination) + SimWorld.MARKET_OFFSET + Vector2(0, 3.7),
				"label": "Travel with %s to %s" % [w.people.given_name[who], name]}
		if w.people.work_day[who] != SimDef.NONE and w.people.job[who] != SimJob.NONE:
			var site := Vector2(w.people.wx[who], w.people.wz[who])
			if site.distance_to(w.town_center(t)) < 110 and site.distance_to(w.person_position(who)) > 4:
				out["guide_worksite"] = {"label": "Follow %s to their workplace near %s" % [w.people.given_name[who], place],
					"who": who, "town": t, "goal": site, "venue": "workplace"}
		for venue: String in ["market", "tavern"]:
			var offset := SimWorld.MARKET_OFFSET if venue == "market" else SimWorld.TAVERN_OFFSET
			var goal := w.town_center(t) + offset + Vector2(0, 3.7)
			if w.person_position(who).distance_to(goal) > 4:
				out["guide_" + venue] = {"label": "Follow %s to the %s in %s" % [w.people.given_name[who], venue, place],
					"who": who, "town": t, "goal": goal, "venue": venue}
		var job_venue := ""
		if w.shift_referral.get("issuer", -1) == who and w.shift_referral.get("town", -1) == t:
			job_venue = "market"
		for pact in SimPact.book_for(w, w.player):
			if pact.from == who and pact.to == w.player and pact.state == SimPact.TAKEN and pact.town == t:
				job_venue = "tavern" if pact.kind == "hand" else "market"
				break
		if out.has("guide_" + job_venue):
			var escort: Dictionary = out["guide_" + job_venue].duplicate()
			escort.label = "Follow %s to the %s for your accepted job in %s" % [p.given_name[who], job_venue, place]
			out["guide_job"] = escort
	for pact in SimPact.offers_for(w, w.player):
		if pact.from != who:
			continue
		var task := "Bring %d rations to %s" % [pact.qty, w.people.given_name[who]] if pact.kind == "bread" else "Tend the mash tun at the tavern"
		out["job"] = {"id": pact.id, "label": "%s in %s by day %d for %d copper" % [task, place, pact.due, roundi(pact.pay * 100)]}
		break
	if not out.has("job") and w.shift_referral.is_empty() and float(w.towns[t].coffer) >= 0.04:
		out["job"] = {"shift": true, "town": t, "issuer": who, "label": "Work a three-hour market shift in %s for 4 copper" % place}
	return out

static func accept(w: SimWorld, who: int, key: String, original: Dictionary) -> String:
	if not w.people.is_alive(who) or w.people.gap(w.player, who) > 3.0:
		return "They are no longer within speaking distance."
	var current: Dictionary = choices(w, who).get(key, {})
	if current.is_empty() or current != original:
		return "That offer is no longer available."
	if key == "hear_plot":
		return "No proposal was put to them."
	if current.has("deal"):
		return w.player_deal(who, current.deal)
	if current.has("pact"):
		return SimPact.deliver(w, int(current.pact), w.player)
	if current.has("material"):
		return preload("res://sim/sim_cottage.gd").supply(w, w.people.at[who], current.material, "help", who)
	if key == "tell_news":
		w.lore.give(w.people, w.player, int(current.fact), str(current.text), int(current.hops) + 1, w.day, w.tick, who)
		w.lore.retellings += 1
		return "You heard this from %s: %s" % [w.people.given_name[who], current.text]
	if key == "eat_now":
		w.eat_ration(who)
		return "%s ate one ration." % w.people.given_name[who]
	if key == "share_now":
		w.people.rations[who] -= 1
		w.people.rations[w.player] += 1
		w._record_deed(who, w.player, "fed", 1.0)
		return "%s gave you one ration." % w.people.given_name[who]
	if key == "job":
		if current.has("shift"):
			w.shift_referral = current.duplicate()
			return "Agreed. Go to the market in %s and choose Work a market shift in your journal." % w.towns[int(current.town)].name
		return SimPact.accept(w, current.id, w.player)
	if current.has("destination"):
		var route := land_route(w, w.person_position(who), int(current.destination))
		if route.is_empty():
			return "I can't find an overland crossing from here."
		current["route"] = route
		current["leg"] = 0
		w.people.dest[who] = int(current.destination)
		w.people.at[who] = SimDef.NONE
		w.people.travelled[who] += 1
		w.journeys += 1
	w.guide = current.duplicate()
	w.guide_note = ""
	w.guide["until"] = w.tick + SimDef.TICKS_PER_DAY
	if current.has("route"):
		w.guide.until += current.route.size() * 90
	w.people.attend[who] = 0
	return str(current.label)

static func land_route(w: SimWorld, start: Vector2, destination: int) -> PackedVector2Array:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, SimLand.W, SimLand.H)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for z in SimLand.H:
		for x in SimLand.W:
			var cell := SimLand.idx(x, z)
			var tile := Vector2i(x, z)
			if w.land.land(cell):
				grid.set_point_weight_scale(tile, maxf(1.0, w.land.cell_cost(cell)))
			else:
				grid.set_point_solid(tile)
	var origin := Vector2(SimLand.W, SimLand.H) * 0.5
	var first := Vector2i((start / SimLand.CELL + origin).round())
	var last := Vector2i((w.town_center(destination) / SimLand.CELL + origin).round())
	var points := PackedVector2Array()
	if not grid.is_in_boundsv(first) or not grid.is_in_boundsv(last):
		return points
	for tile in grid.get_id_path(first, last):
		points.append((Vector2(tile) - origin) * SimLand.CELL)
	return points

static func release(w: SimWorld) -> void:
	var g := w.guide
	if g.has("destination") and w.people.is_alive(int(g.who)):
		var pos := w.town_center(int(g.destination))
		w.people.tx[int(g.who)] = pos.x
		w.people.tz[int(g.who)] = pos.y
	w.guide = {}

static func advance(w: SimWorld) -> void:
	if w.guide.is_empty():
		return
	var g := w.guide
	var who := int(g.who)
	if not w.people.is_alive(who) or not w.people.is_alive(w.player) or w.tick >= g.until or (not g.has("route") and w.people.at[who] != g.town):
		release(w)
		return
	var pos := w.person_position(who)
	var goal: Vector2 = g.goal
	var gap := w.people.gap(w.player, who)
	var on_leg := false
	if g.has("route"):
		while g.leg < g.route.size() and pos.distance_to(g.route[g.leg]) < 2.4:
			g.leg += 1
		if g.leg < g.route.size():
			goal = g.route[g.leg]
			on_leg = true
	if not on_leg and pos.distance_to(goal) <= 2.2 and gap <= 5.0:
		w.guide_note = "%s showed you the %s in %s." % [w.people.given_name[who], g.venue, w.towns[int(g.town)].name]
		if g.has("destination"):
			w.people.at[who] = int(g.destination)
			w.people.dest[who] = SimDef.NONE
			w.arrivals += 1
			w.people.add_need(who, SimDef.ND_REST, 0.18)
			w.guide_note = "%s brought you to the market in %s." % [w.people.given_name[who], g.venue]
		w.people.remember_exchange(who, w.people.given_name[w.player], w.day, "I followed you.", w.guide_note)
		w.guide = {}
		return
	var target := pos if gap > 8.0 else goal
	w.people.tx[who] = target.x
	w.people.tz[who] = target.y
