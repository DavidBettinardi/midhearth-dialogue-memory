extends SceneTree

func _initialize() -> void:
	var people := SimPeople.new()
	var lore := SimFacts.new()
	var id := lore.add_fact("The bridge lost two boards.", 0, "ford", 1)
	lore.give(people, 0, id, "The bridge lost two boards.", 0, 1, 10)
	assert(lore.recall(people, 0, "bridge", 4, 11).size() == 1)
	assert(lore.recall(people, 1, "bridge", 4, 11).is_empty())
	people.remember_exchange(0, "Visitor", 1, "Was the bridge damaged?", "I saw two boards missing.")
	people.talks = bytes_to_var(var_to_bytes(people.talks))
	assert(people.recall_exchanges(0, "Visitor", "bridge")[0].i_replied == "I saw two boards missing.")
	assert(people.recall_exchanges(0, "Another visitor", "bridge").is_empty())
	assert(people.recall_exchanges(1, "Visitor", "bridge").is_empty())
	print("PASS private beliefs, per-visitor exchange recall, and persistence")
	quit()
