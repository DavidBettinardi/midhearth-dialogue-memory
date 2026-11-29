class_name SimSpeech
extends RefCounted

## Talking to people.
##
## There is no dialogue tree and there are no written lines of character dialogue. A
## reply is assembled out of what this particular person actually holds: their opinion
## ledger, the beliefs in their head, what they can feel of themselves, and the words
## their culture gave them. Ask two people about the same man and you get two answers,
## because they have heard different things about him — and one of them may be wrong,
## because the rumour drifted on the way.
##
## The parser is deliberately shallow. It finds what you are asking ABOUT and how you
## are saying it, and hands both to the person, who answers from their own state. Most
## of the apparent depth is the simulation, not the language.

const DEF := preload("res://sim/sim_def.gd")

const TOPIC_NONE: int = 0
const TOPIC_TOWN: int = 1
const TOPIC_PERSON: int = 2
const TOPIC_GOOD: int = 3
const TOPIC_SELF: int = 4
const TOPIC_NEWS: int = 5
const TOPIC_WORK: int = 6
# Questions a person standing in a village can actually answer, each one out of state
# the simulation already keeps. There is no catch-all here on purpose: the old default
# was to recite a rumour, so "where are we?" was answered "I saw it myself..." and the
# whole system read as witless.
const TOPIC_HERE: int = 7     ## where are we, what is this place
const TOPIC_RULER: int = 8    ## who holds this town
const TOPIC_NAME: int = 9     ## who are you
const TOPIC_FAITH: int = 10   ## what do you hold to
const TOPIC_KIN: int = 11     ## wife, husband, children
const TOPIC_AGE: int = 12     ## how old are you
const TOPIC_WAY: int = 13     ## how far, which way to a named town
const TOPIC_NEED: int = 14    ## where can I eat, drink, sleep
const TOPIC_TIME: int = 15    ## what day, what season
const TOPIC_ASKABLE: int = 16 ## what can I ask you
const TOPIC_TAX: int = 17     ## what do you pay, and to whom
const TOPIC_SAID: int = 18    ## a word out of something they themselves said
const TOPIC_PACT: int = 19    ## the promise standing between us, out of the ledger
## What this person saw or heard YESTERDAY, as against TOPIC_NEWS, which is whatever is
## loudest in them whenever it happened. Astra's assessment calls this the most
## revealing dialogue test there is: ask three people what happened yesterday and each
## should answer from what they saw, what they heard and what they stood to lose — and
## somebody who was not told anything should be able to say so.
const TOPIC_YESTERDAY: int = 20

const ST_NEUTRAL: int = 0
const ST_HOSTILE: int = 1
const ST_WARM: int = 2
const ST_BOAST: int = 3
const ST_GREET: int = 4

const HOSTILE_WORDS: PackedStringArray = ["kill", "die", "burn", "hang", "stab", "cut",
	"threat", "coward", "filth", "scum", "dog", "rot"]
const WARM_WORDS: PackedStringArray = ["bless", "kind", "help", "honoured",
	"honored", "grateful", "thank"]
## Matched against whole words, not as substrings: "hi" inside "this" and "him" is not
## a greeting, and a parser that thought it was would read half the island's sentences
## as hellos.
const GREET_TOKENS: PackedStringArray = ["hello", "hallo", "hullo", "hi", "hey",
	"greetings", "morrow", "salutations", "yo"]
## These need more than one word, so they are looked for in the text as written.
const GREET_PHRASES: PackedStringArray = ["well met", "good day", "good morrow",
	"good morning", "good evening", "good even", "god save", "god keep"]
const BOAST_WORDS: PackedStringArray = ["mightiest", "greatest", "richest", "strongest", "bow to"]
const NEWS_WORDS: PackedStringArray = ["news", "word", "heard", "happening", "rumour",
	"rumor", "talk", "gossip"]
## "you" alone was the whole self-net, so "do you like turnips on tuesdays" was
## answered with an account of the man's soul. It takes a phrase that is actually about
## him now.
const SELF_WORDS: PackedStringArray = ["are you", "wrong with you", "about you",
	"yourself", "feel", "feeling", "your mood", "your health"]
const WORK_WORDS: PackedStringArray = ["work", "trade", "craft", "living", "job",
	"what do you do", "do for a living"]

## The words for the labour itself, as against the word "work". The topic chips in
## game/talk.gd ask a man about his own trade in the terms that trade actually uses,
## and measured, five of the eleven came back "I do not take your meaning" while two
## more were heard as something else entirely: "what are you mining?" matched the
## "what are you" in NAME_WORDS and was answered with his name, and "what glassware
## do you make?" matched the substring "glass" in GOODS and was answered with the
## price of glass. A mis-hearing is worse than a refusal, because the player cannot
## tell it is one.
##
## So these are tested before NAME and before GOODS, which is why they sit at the top
## of the cascade rather than beside WORK_WORDS. Bare good names are deliberately
## absent — "grain", "salt", "resin" belong to TOPIC_GOOD and the price question has
## to keep working. "herd" is safe next to NEWS_WORDS' "heard" because the prefix rule
## compares letters and herd is not a prefix of heard.
const CRAFT_WORDS: PackedStringArray = ["harvest", "herd", "flock", "mining",
	"glassware", "tapping", "haul", "watch", "brew", "catch", "caught"]

## Asking a man whether he wants something done, which is not the same question as
## asking what he does for a living and was not being heard at all.
##
## These are phrases rather than words on purpose. "need" belongs to TOPIC_NEED —
## where can I eat, drink, sleep — and "anything" belongs to the news. It is only the
## pairing that asks for work: measured, "do you need anything?" and "can i do
## anything for you?" both came back "I do not take your meaning."
const HIRE_PHRASES: PackedStringArray = ["any work", "need anything", "anything for you",
	"anything i can do", "looking for work", "need a hand", "want a hand", "hire me",
	"need help", "want anything done", "errand for me", "something done",
	"work going", "need doing"]

const QUESTION_TOKENS: PackedStringArray = ["where", "who", "what", "how", "when",
	"why", "which", "whose"]
## A question does not have to start with a question word or end in a mark. Without
## these, "do you like turnips on tuesdays" was taken for a statement and answered
## "Mm." rather than admitted to.
const ASK_FORMS: PackedStringArray = ["do you", "are you", "is there", "have you",
	"can you", "will you", "did you", "would you", "could you", "any chance"]
## "we" and "us" are two letters and the tokeniser drops them, so these are looked for
## in the text as written.
const HERE_PHRASES: PackedStringArray = ["are we", "am i", "this place", "this town",
	"this village", "this country", "this island", "where is this", "what is here",
	"town is this", "place is this", "village is this", "called here"]
const RULE_WORDS: PackedStringArray = ["rule", "ruler", "charge", "head",
	"lord", "master", "chief", "leader", "mayor", "reeve", "command", "obey"]
## Tax is its own question, and used to be read as "who rules here" — so a man asked
## what he paid answered with his head's name and nothing about the money.
const TAX_WORDS: PackedStringArray = ["tax", "tithe", "levy", "due", "dues", "toll",
	"coffer", "rent"]
const NAME_WORDS: PackedStringArray = ["your name", "who are you", "what are you",
	"called", "name is"]
const FAITH_WORDS: PackedStringArray = ["believe", "belief", "god", "gods", "creed",
	"faith", "church", "shrine", "priest", "pray", "holy", "soul", "sin"]
const KIN_WORDS: PackedStringArray = ["wife", "husband", "married", "marry", "children",
	"child", "kids", "son", "daughter", "family", "father", "mother",
	"brother", "sister", "widow"]
const AGE_WORDS: PackedStringArray = ["how old", "your age", "winters", "how many years"]
const NEED_WORDS: PackedStringArray = ["eat", "food", "drink", "ale", "sleep", "bed",
	"stay", "lodge", "inn", "tavern", "market", "buy", "hungry", "thirsty", "rest"]
const WAY_WORDS: PackedStringArray = ["how far", "which way", "the way", "road to",
	"get to", "walk to", "far is", "far to", "direction"]
const TIME_WORDS: PackedStringArray = ["what day", "what season", "what year",
	"what time", "what hour", "how late", "time of day"]
## Tested BEFORE the time net, which owns "what day" and would otherwise answer "what
## happened yesterday" with the date.
const YESTERDAY_WORDS: PackedStringArray = ["yesterday", "last night", "day before",
	"happened lately", "happened here", "happen yesterday"]
const ASKABLE_WORDS: PackedStringArray = ["can i ask", "do you know", "what do you know",
	"tell me about", "help me", "what can you"]
## A promise is the one thing in the game the player and an NPC hold jointly, and the
## written answers could not be asked about it: "where is my bread" went to the food
## net and came back with the price of a ration. The ledger knows exactly what was
## agreed, by when, and what arrived, so the answer is read off it.
const PACT_WORDS: PackedStringArray = ["promise", "promised", "agreement",
	"bargain", "errand"]
const PACT_PHRASES: PackedStringArray = ["you owe", "i owe", "owe me", "owe you",
	"your word to", "keep your word", "broke your word", "did you bring",
	"my bread", "our bread", "the bread you", "my larder", "went back on"]

## What was said, reduced to a topic, a stance, and how strange the words were.
static func parse(world, raw: String, asker: String = "", listener: int = -1) -> Dictionary:
	var text: String = raw.to_lower()
	# Only , . and ? used to be stripped, so "hello!" was never the word "hello" and
	# could not be recognised however much vocabulary it was given. Every unstripped
	# mark turned its word into noise and pushed the utterance toward gibberish.
	var words: PackedStringArray = _tokens(text)
	var topic: int = TOPIC_NONE
	var subject: String = ""

	# A named town is either somewhere you are asking the road to or somewhere you are
	# asking about, and the question word is what tells them apart.
	var town: String = _match_name(words, text, world.lore.all_towns, "")
	if town != "":
		topic = TOPIC_WAY if _has_any(text, WAY_WORDS) else TOPIC_TOWN
		subject = town

	# The specific questions come before the broad nets below, because "what is your
	# trade" and "who rules here" are both swallowed by a word list wide enough to
	# catch "work" or a person's name.
	# Before NAME and before the goods net further down, for the reasons recorded on
	# CRAFT_WORDS. A question about a man's labour is TOPIC_WORK, which is the branch
	# that already answers out of his trade and whatever errand he has standing.
	if topic == TOPIC_NONE and _has_word(words, text, CRAFT_WORDS):
		topic = TOPIC_WORK
	if topic == TOPIC_NONE and _has_any(text, NAME_WORDS):
		topic = TOPIC_NAME
	if topic == TOPIC_NONE and _has_any(text, AGE_WORDS):
		topic = TOPIC_AGE
	# Before TIME, which owns "what day", and before the news net further up would have
	# had it as whatever is loudest regardless of when it happened.
	if topic == TOPIC_NONE and _has_any(text, YESTERDAY_WORDS):
		topic = TOPIC_YESTERDAY
	if topic == TOPIC_NONE and _has_any(text, TIME_WORDS):
		topic = TOPIC_TIME
	if topic == TOPIC_NONE and _has_word(words, text, KIN_WORDS):
		topic = TOPIC_KIN
	if topic == TOPIC_NONE and _has_word(words, text, FAITH_WORDS):
		topic = TOPIC_FAITH
		# whether they are being asked about the building or about themselves
		if _has_word(words, text, PackedStringArray(["church", "shrine", "temple"])) \
			and not _has_any(text, SELF_WORDS):
			subject = "place"
	# Before tax, which owns "due" and "rent" and would otherwise answer a question
	# about a promise with the price of the levy.
	if topic == TOPIC_NONE and (_has_any(text, PACT_PHRASES) \
		or _has_word(words, text, PACT_WORDS)):
		topic = TOPIC_PACT
	if topic == TOPIC_NONE and _has_word(words, text, TAX_WORDS):
		topic = TOPIC_TAX
	if topic == TOPIC_NONE and _has_word(words, text, RULE_WORDS):
		topic = TOPIC_RULER
	if topic == TOPIC_NONE:
		# which need was asked about decides the answer: a man asked where to sleep
		# should not recite the price of bread
		var need: String = _which_word(words, text, NEED_WORDS)
		if need != "":
			topic = TOPIC_NEED
			subject = _need_kind(need)
	if topic == TOPIC_NONE and _has_any(text, HERE_PHRASES):
		topic = TOPIC_HERE
	if topic == TOPIC_NONE and _has_any(text, ASKABLE_WORDS):
		topic = TOPIC_ASKABLE
	if topic == TOPIC_NONE:
		# The asker's own name is skipped. A player called "You" otherwise turned the
		# commonest word in the language into a person being asked about, so "how are
		# you?" was answered "I have never heard of them."
		var who: String = _match_name(words, text, world.lore.all_names, asker)
		if who != "":
			topic = TOPIC_PERSON
			subject = who
	if topic == TOPIC_NONE:
		for g in SimJob.GOODS:
			if text.contains(g):
				topic = TOPIC_GOOD
				subject = g
				break
	# Before the plain work words, because "do you have any work?" contains "work" and
	# would otherwise be answered with the man's trade when it is plainly asking for
	# a job. Both land on TOPIC_WORK; the reply tells them apart by whether he has an
	# errand standing.
	if topic == TOPIC_NONE and _has_any(text, HIRE_PHRASES):
		topic = TOPIC_WORK
	if topic == TOPIC_NONE and _has_word(words, text, WORK_WORDS):
		topic = TOPIC_WORK
	# News before self: "have you heard anything" is a question about the world even
	# though it has "you" in it.
	if topic == TOPIC_NONE and _has_word(words, text, NEWS_WORDS):
		topic = TOPIC_NEWS
	if topic == TOPIC_NONE and _has_any(text, SELF_WORDS):
		topic = TOPIC_SELF

	# Last of all: are they asking about something this person actually said or holds?
	# This is the case that exposed the whole design — a woman said "the vents are
	# warm", the player asked "what are the vents", and she did not understand her own
	# sentence, because the parser's vocabulary is hand-written while her words are
	# generated. Matching against her own beliefs is the only honest link between the
	# two, and it goes last so it rescues what would otherwise be nothing at all.
	if topic == TOPIC_NONE and listener >= 0:
		var hit: int = _belief_match(world, listener, words)
		if hit >= 0:
			topic = TOPIC_SAID
			subject = str(hit)

	# A greeting is the last thing checked, so "hello, I will kill you" is a threat.
	var stance: int = ST_NEUTRAL
	if _has_any(text, HOSTILE_WORDS):
		stance = ST_HOSTILE
	elif _has_any(text, WARM_WORDS):
		stance = ST_WARM
	elif _has_any(text, BOAST_WORDS):
		stance = ST_BOAST
	elif _has_any(text, GREET_PHRASES) or _has_token(words, GREET_TOKENS):
		stance = ST_GREET

	# How much of this did they recognise? Words that are not a name, a place, a good
	# or ordinary speech are simply noise to a person who has never left this island.
	# Strangeness is relative to the person you are talking to, not to a global word
	# list. A word they have heard — because it is in a rumour they hold or a creed
	# they keep — is a word they can be asked about; the same word is genuinely
	# strange to someone it never reached. This is also the only reason a person can be
	# asked about something they themselves just said.
	var odd: int = 0
	for w in words:
		if not _known(world, w) and not _in_own_words(world, listener, w):
			odd += 1
	var strange: float = 0.5 if words.is_empty() else float(odd) / float(words.size())
	# Recognition has to beat the noise count, or the gate eats the very sentences the
	# parser understood best. "I will kill you" scored 0.67 strange on two words that
	# are not in a villager's word list, so threatening someone produced "I do not
	# know those words" instead of a threat — and so did every hello.
	if topic != TOPIC_NONE or stance != ST_NEUTRAL:
		strange = minf(strange, 0.3)
	elif topic == TOPIC_NONE:
		strange = maxf(strange, 0.45)
	return {"topic": topic, "subject": subject, "stance": stance,
		"strange": clampf(strange, 0.0, 1.0), "n": words.size(),
		# whether they were asked something, which decides whether not understanding
		# should be admitted or simply acknowledged
		"q": _has_token(words, QUESTION_TOKENS) or text.ends_with("?") \
			or _has_any(text, ASK_FORMS)}

## Words, with the punctuation taken off and the one- and two-letter words dropped —
## except the greetings, which are mostly short and are the whole point.
static func _tokens(text: String) -> PackedStringArray:
	var flat: String = text
	for ch in [",", ".", "?", "!", ";", ":", "\"", "'", "(", ")", "-", "—", "–", "/"]:
		flat = flat.replace(ch, " ")
	var out: PackedStringArray = []
	for w in flat.split(" ", false):
		if w.length() > 2 or GREET_TOKENS.has(w):
			out.append(w)
	return out

## A name matches a whole word, not a run of letters inside one. Substring matching
## meant a woman called Ana was being discussed whenever anyone said "banana", and
## every name of three letters was a landmine in ordinary speech. Names of more than
## one word are still looked for in the text as written, since they have no single
## token to match.
static func _match_name(words: PackedStringArray, text: String,
		list, skip: String) -> String:
	for nm in list:
		if nm == skip or nm.length() < 3:
			continue
		var low: String = nm.to_lower()
		if low.contains(" "):
			if text.contains(low):
				return nm
		elif words.has(low):
			return nm
	return ""

## The matching rule for every topic list. An entry with a space is looked for in the
## text; a single word matches a whole word that STARTS with it, so "kill" still finds
## "killed" and "child" finds "children" — but "eat" no longer finds "weather" and
## "son" no longer finds "season". Both of those shipped: a remark about the weather
## was answered with the price of bread, and "what season is it" was answered with a
## man's account of his children.
## Is this word one this particular person has in their head — from a rumour they
## carry or a saying they keep? Their own words, in other words.
static func _in_own_words(world, listener: int, w: String) -> bool:
	if listener < 0:
		return false
	var people: SimPeople = world.people
	for b in people.beliefs[listener]:
		if str(b["text"]).to_lower().contains(w):
			return true
	var f: Variant = people.faith[listener]
	if f != null and str(f["text"]).to_lower().contains(w):
		return true
	return false

## Which belief of theirs the player is asking about: the one sharing the most words
## that are NOT ordinary speech. "What are the vents" carries one distinctive word, and
## that is enough to find the rumour it came out of.
static func _belief_match(world, listener: int, words: PackedStringArray) -> int:
	var people: SimPeople = world.people
	var odd: PackedStringArray = PackedStringArray()
	for w in words:
		if not _known(world, w):
			odd.append(w)
	if odd.is_empty():
		return -1
	var best: int = -1
	var score: int = 0
	var bl: Array = people.beliefs[listener]
	for k in bl.size():
		var t: String = str(bl[k]["text"]).to_lower()
		var s: int = 0
		for w in odd:
			if t.contains(w):
				s += 1
		# the newest telling wins a tie, because that is the one just out of her mouth
		if s > score or (s == score and s > 0 and k > best):
			score = s
			best = k
	return best if score > 0 else -1

static func _has_word(words: PackedStringArray, text: String,
		list: PackedStringArray) -> bool:
	for e in list:
		if e.contains(" "):
			if text.contains(e):
				return true
		else:
			for w in words:
				if w.begins_with(e):
					return true
	return false

## Which entry matched, for lists where the answer depends on it.
static func _which_word(words: PackedStringArray, text: String,
		list: PackedStringArray) -> String:
	for e in list:
		if e.contains(" "):
			if text.contains(e):
				return e
		else:
			for w in words:
				if w.begins_with(e):
					return e
	return ""

static func _has_token(words: PackedStringArray, list: PackedStringArray) -> bool:
	for w in words:
		if list.has(w):
			return true
	return false

# ------------------------------------------------------------------ the dossier
#
# Everything this one person holds, as data. This is what a language model is given so
# that it can speak for them, and it is the whole of what it is allowed to say: the
# ledger is the mind and the model is only the mouth. Nothing here is invented for the
# sentence — it is the same opinions, beliefs, feelings and household that every other
# part of the simulation reads.
#
# Note that the beliefs are THEIR versions, drift included, with how many hands the
# story passed through. A model given this will tell you a thing that is not true,
# because the person believes it. That is correct.

static func dossier(world, id: int, asker: String) -> Dictionary:
	var people: SimPeople = world.people
	var t: int = people.at[id]
	var d: Dictionary = {}
	d["rations_in_my_pack"] = people.rations[id]
	if world.player >= 0:
		d["my_asking_price_in_copper"] = roundi(world.exchange_price(id, world.player) * 100)
		d["cost_to_buy_from_player_in_copper"] = roundi(world.exchange_price(world.player, id) * 100)
	d["what_i_am_doing"] = SimWorld.TASK_NAMES[people.task[id]]
	d["name"] = people.given_name[id]
	d["winters"] = people.winters(id, world.day)
	d["woman"] = people.female[id] == 1
	d["trade"] = SimJob.label_of(people.job[id]) if people.job[id] != 255 else "no trade"
	d["standing"] = DEF.CLS_NAMES[people.cls[id]]
	d["season"] = DEF.season_of(world.day)
	d["hour"] = int(float(world.tick % DEF.TICKS_PER_DAY) / float(DEF.TICKS_PER_DAY) * 24.0)

	if t >= 0:
		var tw: Dictionary = world.towns[t]
		d["town"] = str(tw["name"])
		d["ground"] = str(tw["biome"])
		d["coast"] = bool(tw["coast"])
		d["souls"] = int(tw["pop"])
		d["hungry_town"] = int(tw["famine"]) > 0
		var head: int = int(tw["head"])
		if head != DEF.NONE and people.is_alive(head):
			d["held_by"] = people.given_name[head] if head != id else "me"
			d["held_how"] = str(tw["head_how"])
		else:
			d["held_by"] = ""
		d["creed_here"] = world.creed_name_of(int(tw["creed"]))
	else:
		d["town"] = ""
		d["travelling"] = true

	# household
	var sp: int = people.spouse[id]
	var hh: Variant = world.home_of(id)
	var kin: Dictionary = {}
	if sp >= 0:
		kin["spouse"] = people.given_name[sp]
		kin["spouse_alive"] = people.is_alive(sp)
	if hh != null:
		var living: PackedStringArray = PackedStringArray()
		var buried: int = 0
		for k in (hh["kids"] as PackedInt32Array):
			if people.is_alive(k):
				living.append(people.given_name[k])
			else:
				buried += 1
		kin["children"] = living
		kin["children_buried"] = buried
	d["household"] = kin

	# what they hold to, in their words
	var f: Variant = people.faith[id]
	if f != null:
		d["creed"] = {"saying": str(f["text"]), "fervour": roundf(float(f["fervor"]) * 100.0) / 100.0,
			"keeps_shrine": bool(f.get("clergy", false))}

	# what they believe happened, their version, with how far it travelled to them
	# Named for what it is, so the model does not have to guess which part of the
	# dossier counts as news.
	var heard: Array = []
	var bl: Array = people.beliefs[id]
	var from_i: int = maxi(0, bl.size() - 8)
	for k in range(from_i, bl.size()):
		var b: Dictionary = bl[k]
		var memory := {"says": str(b["text"]), "hands": int(b["hops"]),
			"days_ago": world.day - int(b["day"])}
		if b.has("reaction"):
			memory["what_i_decided"] = b["reaction"]
		heard.append(memory)
	d["the_news_i_have"] = heard

	# who they have an opinion of, and how sure they are of it
	var views: Array = []
	for nm in (people.op[id] as Dictionary).keys():
		var o: Dictionary = people.op[id][nm]
		views.append({"who": str(nm), "regard": roundf(float(o["v"]) * 100.0) / 100.0,
			"sure": roundf(float(o["c"]) * 100.0) / 100.0,
			"said_of_them": SimTag.tag_list(int(o["t"]))})
		if views.size() >= 10:
			break
	d["views"] = views

	# L2, not L1: what they can feel of themselves, which is not always what is there
	var ff: PackedFloat32Array = people.felt_feel(id)
	var feels: Dictionary = {}
	for e in DEF.NEMO:
		if ff[e] > 0.12:
			feels[DEF.EMOS[e]] = roundf(ff[e] * 100.0) / 100.0
	d["feels"] = feels
	d["own_account"] = people.conscious_report(id)
	# In words, not as numbers. Handed the raw need floats, the model read them as
	# things worth saying and answered "what is the news?" with "the coin is low and
	# the hunger is light" — it was narrating the simulation's internals.
	var hun: float = people.needs[id * DEF.NNEED + DEF.ND_HUNGER]
	d["my_belly"] = "starving" if hun > 0.8 else ("hungry" if hun > 0.5 \
		else ("peckish" if hun > 0.25 else "fed"))
	var coin: float = people.needs[id * DEF.NNEED + DEF.ND_COIN]
	d["my_purse"] = "empty" if coin < 0.15 else ("thin" if coin < 0.5 \
		else ("enough" if coin < 1.5 else "heavy"))

	# temperament, which is what makes one of them curt and another talkative
	var temper: Dictionary = {}
	for k in DEF.NTRAIT:
		temper[DEF.TRAIT_NAMES[k]] = roundf(people.trait_of(id, k) * 100.0) / 100.0
	d["temper"] = temper

	# and this conversation: who you are to them and what you have already asked
	var rec: Dictionary = people.talk_of(id, asker)
	var mine: Variant = people.op_get(id, asker)
	d["about_you"] = {
		"name": asker,
		"regard": roundf(float(mine["v"]) * 100.0) / 100.0 if mine != null else 0.0,
		"we_have_met_before": mine != null,
		"times_met": int(rec["met"]),
		"lines_this_time": int(rec["n"]),
		"patience_left": roundf(people.patience(id, asker) * 100.0) / 100.0,
		# The simulation counted this; the model was repeating itself word for word
		# because nothing told it the question had already been put.
		"has_asked_this_before": int(rec.get("again", 0)),
	}

	# What is owed between the two of you. The model used to have no way of knowing
	# that the person in front of it had promised to fill its larder, so a man could
	# be asked about his own errand and know nothing of it.
	var book: Array = []
	if world.player >= 0:
		for p in SimPact.book_for(world, id):
			if int(p["from"]) != id or int(p["to"]) != world.player:
				continue
			book.append({
				"they_are_to_bring_me": "%d %s" % [int(p["qty"]), str(p["kind"])],
				"by_day": int(p["due"]),
				"today_is_day": world.day,
				"i_would_pay_copper": roundi(float(p["pay"]) * 100.0),
				"how_it_stands": SimPact.STATE_NAMES[int(p["state"])],
				"what_arrived": str(p["evidence"]),
			})
			if book.size() >= 3:
				break
	d["promises_between_us"] = book

	# What this person wants done and has not found anybody for.
	#
	# `promises_between_us` only ever held pacts already addressed to the player, so
	# the model was as blind as the written answers were: a man with four bread wanted
	# by Thursday and the coin to pay for it could be asked for work and had nothing to
	# offer, because nothing in sixty lines of JSON mentioned his own errand. It is the
	# single most useful thing he knows about himself when a stranger walks up.
	var unclaimed: Variant = _own_offer(world, id)
	if unclaimed != null:
		var u: Dictionary = unclaimed
		d["i_want_this_done_and_nobody_has_taken_it"] = {
			"what": "%d %s" % [int(u["qty"]), str(u["kind"])],
			"carried_to": str(world.towns[int(u["dest"])]["name"]),
			"by_day": int(u["due"]),
			"today_is_day": world.day,
			"i_would_pay_copper": roundi(float(u["pay"]) * 100.0),
			"why": str(u["text"]),
		}
	return d

## What is true of this person at this moment, as a direct instruction rather than a
## field in a document. Measured: with the repetition count sitting in the dossier as
## `has_asked_this_before: 2`, the model repeated itself word for word three times
## running — a number buried in sixty lines of JSON is not salient enough to act on.
## The same fact as the last line it reads changes the answer.
##
## The simulation decides all of this. The model only finds the words for it, which is
## the division this whole layer rests on.
static func direction(world, id: int, utt: Dictionary, asker: String) -> String:
	var people: SimPeople = world.people
	var out: PackedStringArray = PackedStringArray()
	var rec: Dictionary = utt.get("rec", {})
	var again: int = int(rec.get("again", 0))
	var tol: float = float(utt.get("patience", 1.0))

	if again == 1:
		out.append("They have asked you this once already and you answered it. Tell them so and keep it short. Do not go through it again.")
	elif again >= 2:
		out.append("They have now asked you this %d times. You have answered it every time. You are sick of it — say so plainly and do not answer it again." % again)
	if again > 0 and float(again) - tol >= 2.0:
		out.append("You have had enough of this and you are walking away. Say the last thing you will say to them.")

	if rec.get("exchanges", []).is_empty() and int(rec.get("met", 0)) <= 1 and int(rec.get("n", 1)) <= 1:
		out.append("You have never seen this person before.")

	# They have asked for work and you have some. A stage direction rather than a
	# dossier field, for the reason the repetition count already taught: the number
	# was in the JSON and the model acted as though it were not. A man who wants four
	# bread by Thursday and is asked for work should lead with it.
	if int(utt.get("topic", TOPIC_NONE)) == TOPIC_WORK:
		var standing: Variant = _own_offer(world, id)
		if standing != null:
			var s: Dictionary = standing
			out.append(("They are asking you for work, and you have some: %s you would "
				+ "pay %d copper. Say so, and say what it is worth to you.") % [
				_errand_words(world, s), roundi(float(s["pay"]) * 100.0)])

	# the loudest thing they can feel, which is L2 and so may not be what is really
	# there — a man whose grief reads to him as anger is short with you and would tell
	# you it was temper
	var top: int = people.top_felt(id)
	if top >= 0:
		out.append("What is strongest in you right now is %s, and it is in your voice whether you mean it to be or not." % DEF.EMOS[top])
	if tol < 0.4:
		out.append("You have little patience left for this conversation.")
	var hun: float = people.needs[id * DEF.NNEED + DEF.ND_HUNGER]
	if hun > 0.6:
		out.append("You are hungry and would rather be eating.")
	# A promise is the loudest thing that can stand between two people, and a field in
	# sixty lines of JSON is not where the model will find it — the same lesson the
	# repetition count taught.
	if world.player >= 0:
		# Newest first: the last thing that happened between two people is what either
		# of them means by "the promise".
		for p in SimPact.book_for(world, id):
			if int(p["from"]) != id or int(p["to"]) != world.player:
				continue
			var what: String = "%d %s" % [int(p["qty"]), str(p["kind"])]
			if int(p["state"]) == SimPact.TAKEN:
				out.append("This person agreed to bring you %s by day %d and it is day %d. %s" % [
					what, int(p["due"]), world.day,
					"The day is past and nothing has come." if world.day > int(p["due"]) \
					else "You are waiting on it."])
			elif int(p["state"]) == SimPact.BROKEN:
				out.append("This person promised you %s and never came. You have not forgotten it." % what)
			elif int(p["state"]) == SimPact.KEPT:
				out.append("This person kept a promise to you: %s." % str(p["evidence"]))
			break
	if people.trait_of(id, DEF.TR_CURIOSITY) > 0.65 and int(rec.get("n", 1)) <= 3:
		out.append("You are a curious sort: ask them something back.")
	if out.is_empty():
		return ""
	return "NOW: " + " ".join(out)

# ------------------------------------------------------------------ the answers
#
# Every one of these reads the town record, the person's own row or the clock. None of
# them invents a detail to make a sentence scan: if the number is not held, the answer
# says so. That is the difference between a person who knows where he lives and a
# parser filling a gap.

## Where you are. The town's own record: its name, the ground it stands on, how many
## live there, and whether it is in trouble.
static func _here(world, id: int) -> Dictionary:
	var t: int = world.people.at[id]
	if t < 0:
		return {"text": "On the road. The nearest roof is a walk yet.", "dv": 0.05}
	var tw: Dictionary = world.towns[t]
	var pop: int = int(tw["pop"])
	var parts: PackedStringArray = ["This is %s" % str(tw["name"])]
	parts.append("%s country" % str(tw["biome"]).capitalize())
	if bool(tw["coast"]):
		parts.append("the sea at our door")
	# the scale rule, said out loud: a hamlet is not a town and knows it
	if pop < 6:
		parts.append("%d of us, no more" % pop)
	elif pop < 14:
		parts.append("%d souls" % pop)
	else:
		parts.append("%d souls, which is a crowd for this coast" % pop)
	if int(tw["famine"]) > 0:
		parts.append("and hungry with it")
	return {"text": ". ".join(parts) + ".", "dv": 0.05}

## Who holds the place. Read off the office field, not asserted — and below POP_HEAD
## the honest answer is that there is nobody, because there is nobody.
static func _ruler(world, id: int) -> Dictionary:
	var people: SimPeople = world.people
	var t: int = people.at[id]
	if t < 0:
		return {"text": "No one rules a road.", "dv": 0.0}
	var tw: Dictionary = world.towns[t]
	var head: int = int(tw["head"])
	if head == DEF.NONE or not people.is_alive(head):
		return {"text": "Nobody holds %s. We are too few to need one." % str(tw["name"]),
			"dv": 0.0}
	if head == id:
		return {"text": "I do, %s. It is work, not honour."
			% _how_held(str(tw["head_how"])), "dv": 0.1}
	var nm: String = people.given_name[head]
	var said: String = "%s holds %s" % [nm, str(tw["name"])]
	var how: String = _how_held(str(tw["head_how"]))
	if how != "":
		said += ", %s" % how
	# what they think of him is their own ledger, so two men name the same head and
	# disagree about him entirely
	var op: Variant = people.op_get(id, nm)
	if op != null:
		var v: float = float(op["v"])
		if v < -0.4:
			said += ". I would not have chosen him"
		elif v > 0.4:
			said += ". We could do worse"
	var years: int = int(float(world.day - int(tw["head_since"])) / float(DEF.YEAR_DAYS))
	if years >= 1:
		said += ". %d year%s now" % [years, "" if years == 1 else "s"]
	return {"text": said + ".", "dv": 0.05}

## `head_how` is a bare noun in the town record — "acclaim", "force" — which read as
## "Zureth holds Ashvar, acclaim." The record stays as it is; the sentence is built
## here.
static func _how_held(how: String) -> String:
	match how:
		"acclaim": return "by acclaim"
		"force": return "by force, and everyone knows it"
		"wealth": return "because he could pay for it"
		"creed": return "because the creed here is his"
	return ""

## Their own name, trade and standing — and a cold one gives you the name only.
static func _who_are_you(world, id: int, cold: bool) -> Dictionary:
	var people: SimPeople = world.people
	var nm: String = people.given_name[id]
	if cold:
		return {"text": "%s. That is all you need of me." % nm, "dv": -0.05}
	var said: String = "I am %s" % nm
	if people.job[id] != 255:
		said += ", %s" % SimJob.label_of(people.job[id])
	var t: int = people.at[id]
	if t >= 0:
		said += " of %s" % str(world.towns[t]["name"])
	if people.office[id] == t and t >= 0:
		said += ", and I hold this place"
	return {"text": said + ".", "dv": 0.1}

## What they hold to. `faith.text` is THEIR version of the saying, which is why two
## people in one village can quote the same creed with the sense reversed.
static func _faith(world, id: int, cold: bool, place: bool = false) -> Dictionary:
	var people: SimPeople = world.people
	# "is there a church here" is a question about the town, not about his soul
	if place:
		var t: int = people.at[id]
		if t >= 0:
			var shrines: Dictionary = world.towns[t]["shrines"]
			if not shrines.is_empty():
				var creed: int = int(world.towns[t]["creed"])
				var nm: String = world.creed_name_of(creed) if creed != DEF.NONE else ""
				if nm != "":
					return {"text": "There is a shrine, and %s is kept here." % nm,
						"dv": 0.05}
				return {"text": "There is a shrine. Nobody agrees what it is for.",
					"dv": 0.05}
			return {"text": "No shrine. The nearest is a walk, if there is one at all.",
				"dv": 0.05}
	var f: Variant = people.faith[id]
	if f == null:
		return {"text": "I hold to nothing I could put words to.", "dv": 0.0}
	if cold:
		return {"text": "I do not discuss it with you.", "dv": -0.05}
	var said: String = "I hold that %s" % str(f["text"]).rstrip(".")
	var fervor: float = float(f["fervor"])
	if fervor > 0.7:
		said += ", and I would say it anywhere"
	elif fervor < 0.3:
		said += ", though I am a poor one for it"
	if bool(f.get("clergy", false)):
		said += ". I keep the shrine here"
	return {"text": said + ".", "dv": 0.05}

## Wife, husband, children — from the household record, including the dead, because a
## house that lost its children is a different answer from one that never had any.
static func _kin(world, id: int, cold: bool) -> Dictionary:
	var people: SimPeople = world.people
	if cold:
		return {"text": "My house is my own concern.", "dv": -0.05}
	var sp: int = people.spouse[id]
	var h: Variant = world.home_of(id)
	if sp < 0 and h == null:
		var w: int = people.winters(id, world.day)
		if w < 20:
			return {"text": "No one yet.", "dv": 0.05}
		return {"text": "No one. It did not fall that way for me.", "dv": 0.05}
	var said: String = ""
	if sp >= 0 and people.is_alive(sp):
		var rel: String = "wife" if people.female[sp] == 1 else "husband"
		said = "%s is my %s" % [people.given_name[sp], rel]
	elif sp >= 0:
		var gone: String = "She" if people.female[sp] == 1 else "He"
		said = "I was wed to %s. %s is gone" % [people.given_name[sp], gone]
	else:
		said = "I keep a house here"
	if h != null:
		var kids: PackedInt32Array = h["kids"]
		var living: int = 0
		for k in kids:
			if people.is_alive(k):
				living += 1
		var lost: int = kids.size() - living
		if living > 0:
			said += ", and we have %d" % living
			if lost > 0:
				said += " living of %d" % kids.size()
		elif lost > 0:
			said += ", and we buried %d" % lost
	return {"text": said + ".", "dv": 0.1}

## The road to a named town. Distance is what it costs to walk, which is already in the
## world's own table, so a town behind a ridge is correctly called far.
static func _way(world, id: int, town_name: String) -> Dictionary:
	var here: int = world.people.at[id]
	var there: int = -1
	for k in world.towns.size():
		if str(world.towns[k]["name"]) == town_name:
			there = k
			break
	if there < 0:
		return {"text": "I know no such place.", "dv": 0.0}
	if here < 0:
		return {"text": "I could not say from here.", "dv": 0.0}
	if here == there:
		return {"text": "You are standing in it.", "dv": 0.05}
	var nt: int = world.towns.size()
	var cost: float = world.dist[here * nt + there]
	if cost > 9000.0:
		return {"text": "There is no road from here to %s that I know." % town_name,
			"dv": 0.0}
	# the sim walks at WALK metres a tick and a day is TICKS_PER_DAY ticks, so this is
	# the same number the travellers themselves are spending
	var days: float = cost / (1.4 * float(DEF.TICKS_PER_DAY))
	var how: String = "a short walk"
	if days > 2.5:
		how = "%d days' walk" % int(round(days))
	elif days > 1.4:
		how = "two days' walk"
	elif days > 0.6:
		how = "a day's walk"
	elif days > 0.25:
		how = "half a day"
	var dx: float = float(world.towns[there]["x"]) - float(world.towns[here]["x"])
	var dy: float = float(world.towns[there]["y"]) - float(world.towns[here]["y"])
	return {"text": "%s, %s." % [_bearing(dx, dy), how], "dv": 0.1}

static func _bearing(dx: float, dy: float) -> String:
	var ns: String = "north" if dy < 0.0 else "south"
	var ew: String = "east" if dx > 0.0 else "west"
	if absf(dx) > absf(dy) * 2.2:
		return ew
	if absf(dy) > absf(dx) * 2.2:
		return ns
	return ns + "-" + ew

## Which of the needs was being asked about. Food, drink, a bed and a market are
## different questions with different answers, and one speech covering all four read as
## though the person had not listened.
static func _need_kind(word: String) -> String:
	if ["sleep", "bed", "stay", "lodge", "inn", "rest", "roof"].has(word):
		return "bed"
	if ["ale", "drink", "thirsty", "tavern"].has(word):
		return "drink"
	if ["market", "buy"].has(word):
		return "market"
	return "food"

## Food, drink and a bed, from this town's actual stores. A hungry town says so rather
## than directing you to a tavern it does not have.
static func _need(world, id: int, kind: String) -> Dictionary:
	var t: int = world.people.at[id]
	if t < 0:
		return {"text": "Nothing out here. Walk on.", "dv": 0.0}
	var tw: Dictionary = world.towns[t]
	match kind:
		"bed":
			var roofs: int = (tw["houses"] as Array).size()
			if roofs == 0:
				return {"text": "There is no roof here that is not someone's own.",
					"dv": 0.0}
			# the house count is roofs built, not households, so it is not quoted at
			# the player as though it were a number of families
			return {"text": "No inn. Ask at a house and you may get a floor.",
				"dv": 0.05}
		"drink":
			var ale: float = float(tw["ale"])
			if ale < 0.1:
				return {"text": "The ale ran out. It has been a poor season for it.",
					"dv": 0.05}
			if ale < 0.3:
				return {"text": "A little ale, and it is watered.", "dv": 0.05}
			return {"text": "Aye, there is ale, and it is good.", "dv": 0.1}
		"market":
			var trades: Array = tw["trades"]
			if trades.is_empty():
				return {"text": "No market worth the walk. What we make, we keep.",
					"dv": 0.0}
			return {"text": "Such market as we have. We deal in %s here."
				% _list(_trade_names(trades), "and"), "dv": 0.05}
	var grain: float = float(tw["grain"])
	if grain < 0.15:
		return {"text": "There is no bread to spare. The granary is near empty.",
			"dv": 0.05}
	if grain < 0.45:
		return {"text": "Bread, if you have coin, and it is dear this season.", "dv": 0.05}
	return {"text": "Bread enough, at a fair price.", "dv": 0.05}

static func _trade_names(trades: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for j in trades:
		var nm: String = SimJob.label_of(int(j))
		if not out.has(nm):
			out.append(nm)
		if out.size() >= 3:
			break
	return out

## What they pay and to whom, off the town's own rate. Below POP_LEVY a head has no
## right to take anything, and the answer says so instead of inventing a tax.
static func _tax(world, id: int) -> Dictionary:
	var people: SimPeople = world.people
	var t: int = people.at[id]
	if t < 0:
		return {"text": "Nobody taxes a road.", "dv": 0.0}
	var tw: Dictionary = world.towns[t]
	var head: int = int(tw["head"])
	if head == DEF.NONE or not people.is_alive(head):
		return {"text": "Nothing. There is nobody here to take it.", "dv": 0.05}
	if int(tw["pop"]) < 10:
		return {"text": "Nothing yet. We are too few for anyone to hold a hand out.",
			"dv": 0.05}
	var pct: int = int(round(float(tw["tax"]) * 100.0))
	var said: String = "A part in %d to %s" % [maxi(1, int(round(100.0 / maxf(1.0, float(pct))))),
		people.given_name[head]]
	var resent: float = float(tw["resent"])
	if resent > 0.5:
		said += ", and it is more than this place can carry"
	elif float(tw["spent_well"]) > 0.5:
		said += ", and he puts it back into the place"
	return {"text": said + ".", "dv": 0.05}

## Asked about a thing out of their own mouth. What they can say is bounded by how
## they came to hold it: a witness elaborates, someone at the end of a chain of
## retellings admits that is all they have. The honest limit is the answer here — "I
## only know what I was told" is a real reply, and a non-sequitur never was.
## The promise standing between this person and the player, straight off the book.
##
## Nothing here is composed. The terms, the day, what arrived and what state it ended
## in are all fields on the pact record, which is also what the journal shows and what
## the opinion change was computed from — so a man who says you did not come is saying
## the same thing the grudge against you says. Newest first, because the last thing
## that happened between two people is what either of them means by "the promise".
static func _pact(world, id: int) -> Dictionary:
	var people: SimPeople = world.people
	var me: int = world.player
	if me < 0:
		return {"text": "I have made no bargains with you.", "dv": 0.0}
	for p in SimPact.book_for(world, id):
		if int(p["from"]) != id or int(p["to"]) != me:
			continue
		var what: String = "%d %s" % [int(p["qty"]), str(p["kind"])]
		match int(p["state"]):
			SimPact.TAKEN:
				var left: int = int(p["due"]) - world.day
				if left < 0:
					return {"text": "You said %s, and the day is past." % what, "dv": -0.3}
				return {"text": "You are to bring me %s by day %d. %s" % [what,
					int(p["due"]), "Today, then." if left == 0 else "There is time yet."],
					"dv": 0.05}
			SimPact.KEPT:
				return {"text": "You kept it — %s." % str(p["evidence"]),
					"dv": 0.25, "joy": 0.1}
			SimPact.PART:
				return {"text": "Part of it came. %s" % str(p["evidence"]), "dv": -0.05}
			SimPact.BROKEN:
				# What the grudge was written for, said out loud.
				return {"text": "You promised me %s and you did not come." % what,
					"tag": SimTag.LIAR, "dv": -0.2, "anger": 0.3}
			SimPact.REFUSED:
				return {"text": "You went back on it. I say no more about it.",
					"tag": SimTag.LIAR, "dv": -0.15, "anger": 0.2}
	# Nothing settled between them — but they may still be asking for something, and a
	# person with a want says what it is rather than that there is nothing to discuss.
	for p in world.pacts:
		if int(p["from"]) == id and int(p["state"]) == SimPact.OPEN \
			and world.day <= int(p["due"]):
			return {"text": "%s I would pay %d copper to whoever did it by day %d." % [
				str(p["text"]), roundi(float(p["pay"]) * 100.0), int(p["due"])],
				"dv": 0.05}
	return {"text": "There is nothing owed between us.", "dv": 0.0}

static func _said(world, id: int, bi: int) -> Dictionary:
	var people: SimPeople = world.people
	var bl: Array = people.beliefs[id]
	if bi < 0 or bi >= bl.size():
		return {"text": "I could not tell you more than I have.", "dv": 0.0}
	var b: Dictionary = bl[bi]
	var hops: int = int(b["hops"])
	var txt: String = str(b["text"]).rstrip(".")
	var days: int = world.day - int(b["day"])
	var when: String = ""
	if days <= 1:
		when = " It was today"
	elif days < 6:
		when = " A few days back"
	elif days < 24:
		when = " This season"
	else:
		when = " A long while ago now"
	if hops == 0:
		return {"text": "I saw it. %s.%s." % [txt, when], "dv": 0.1}
	if hops == 1:
		return {"text": "%s. I had it from someone who was there.%s." % [txt, when],
			"dv": 0.05}
	return {"text": "%s. That is all I have, and it came a long way to me — I would not swear to it."
		% txt, "dv": 0.05}

## What they have actually heard, with how they heard it. A thing they saw themselves
## is told differently from a thing that reached them at third hand, and the version
## they repeat is their own — drift included.
static func _news(world, id: int) -> Dictionary:
	var people: SimPeople = world.people
	var rng: SimRng = world.rng
	var t: int = people.at[id]
	var q: String = world._town_name(t) if t >= 0 else ""
	var picked: Array = world.lore.recall(people, id, q, 3, world.tick)
	if picked.is_empty():
		return {"text": str(rng.pick([
			"Nothing worth repeating.",
			"It has been a quiet season here.",
			"No word in or out for a while.",
		])), "dv": 0.0}
	# Among the three recalled, not always the loudest.
	#
	# This took picked[0] every time, so a town spoke with one voice: eight residents
	# of a town whose granary had just failed were asked for news and all eight gave
	# the same killing, because it outranked everything any of them held. A town does
	# not have one piece of news, and which of the three somebody leads with is their
	# own business. Weighted, so the biggest thing is still the likeliest.
	var roll: float = rng.f()
	var pick_at: int = 0
	if picked.size() > 1 and roll > 0.55:
		pick_at = 1 if (picked.size() == 2 or roll < 0.85) else 2
	var b: Dictionary = picked[pick_at]
	var lead: String = "I saw it myself. " if int(b["hops"]) == 0 else str(rng.pick(
		["Word is, ", "They are saying ", "Heard at the well, "]))
	# What was passed on, so the listener can actually come away knowing it. Playing
	# the game found this: four people told me the grain was low, a man had been
	# killed and the stock had been taken, and my own ledger held nothing at all —
	# the gossip layer ran one way, and a player could be told a thing and the world
	# have no record two minutes later that they knew it.
	return {"text": lead + str(b["text"]), "dv": 0.05,
		"told": {"fact": int(b["fact"]), "text": str(b["text"]),
			"hops": int(b["hops"])}}

## The clock. A day is TICKS_PER_DAY ticks, so the hour is real and the person knows it
## the same way they know when to sleep.
static func _time(world) -> Dictionary:
	var hour: float = float(world.tick % DEF.TICKS_PER_DAY) / float(DEF.TICKS_PER_DAY) * 24.0
	var part: String = "night"
	if hour >= 5.0 and hour < 11.0:
		part = "morning"
	elif hour >= 11.0 and hour < 14.0:
		part = "the middle of the day"
	elif hour >= 14.0 and hour < 19.0:
		part = "afternoon"
	elif hour >= 19.0 and hour < 22.0:
		part = "evening"
	var year: int = int(float(world.day - 1) / float(DEF.YEAR_DAYS)) + 1
	return {"text": "%s, in %s. Year %d as we count them." % [
		part, DEF.season_of(world.day), year], "dv": 0.05}

static func _askable(world, id: int) -> Dictionary:
	return {"text": _edge(world, id), "dv": 0.05}

## A hello is answered out of the ledger, not from a list. What comes back is decided
## by whether they know your name at all, what they have hung on it, and what is
## loudest in them at that moment — so the same word gets a different answer from a
## man who thinks you dangerous and a woman who has been alone all winter.
static func _greeting(world, id: int, asker_name: String, o: Variant, cold: bool) -> Dictionary:
	var people: SimPeople = world.people
	var rng: SimRng = world.rng

	if cold:
		return {"text": str(rng.pick([
			"You again.",
			"Say what you came to say.",
			"I have nothing to say to you.",
		])), "dv": -0.05}

	var said: String = ""
	if o == null:
		# They have never heard the name. Whether a stranger gets greeted back at all
		# is their nerve and their curiosity — the same two numbers that decide
		# everything else they will risk.
		var open: float = people.trait_of(id, DEF.TR_CURIOSITY) * 0.6 \
			+ people.trait_of(id, DEF.TR_NERVE) * 0.4
		if open < 0.35:
			return {"text": str(rng.pick([
				"Do I know you?",
				"I am busy.",
				"Aye.",
			])), "dv": 0.0}
		said = str(rng.pick([
			"Well met. You are not from here.",
			"Good day to you, stranger.",
			"A new face. What brings you?",
		]))
	elif float(o["v"]) > 0.4:
		said = str(rng.pick([
			"%s. Good to see you." % asker_name,
			"Well met, %s." % asker_name,
			"Good day, %s." % asker_name,
		]))
	else:
		said = str(rng.pick([
			"Good day.",
			"Well met.",
			"Aye, good day to you.",
		]))

	# Whether they volunteer how they are. The report is built from L2, so it is wrong
	# exactly as often as they are wrong about themselves — a grieving man who cannot
	# feel his own grief says he is angry, and means it.
	if people.top_felt(id) >= 0 and rng.chance(0.55):
		said += " " + _sentence(people.conscious_report(id))
	return {"text": said, "dv": 0.12, "joy": 0.05}

## String.capitalize() title-cases every word, which turned a man's account of himself
## into a headline. Only the first letter moves.
static func _sentence(s: String) -> String:
	if s == "":
		return s
	return s.substr(0, 1).to_upper() + s.substr(1) + "."

static func _has_any(text: String, list: PackedStringArray) -> bool:
	for w in list:
		if text.contains(w):
			return true
	return false

static var _vocab: Dictionary = {}

static func _known(world, w: String) -> bool:
	if _vocab.is_empty():
		for s in ["the", "and", "who", "what", "where", "how", "why", "are", "you", "your",
			"was", "did", "has", "have", "hold", "holds", "here", "there", "this", "that",
			"him", "her", "them", "they", "with", "from", "about", "man", "woman", "people",
			"town", "road", "grain", "coin", "money", "work", "trade", "good", "bad", "news",
			"word", "heard", "say", "said", "tell", "know", "think", "feel", "well", "ill",
			"food", "hungry", "thirsty", "drink", "ale", "friend", "enemy", "please", "help",
			# greetings and the ordinary furniture of a sentence. Their absence was
			# why a hello counted as gibberish.
			"hello", "hallo", "hullo", "hey", "greetings", "morrow", "morning",
			"evening", "day", "night", "sir", "goodman", "goodwife", "stranger",
			"name", "called", "yours", "mine", "when", "which", "whose", "many",
			"much", "any", "all", "none", "not", "but", "for", "can", "will",
			"would", "could", "should", "may", "must", "let", "give", "take",
			"come", "goes", "going", "went", "see", "seen", "look", "hear",
			"like", "want", "need", "live", "lives", "living", "house", "home",
			"family", "wife", "husband", "son", "daughter", "child", "father",
			"mother", "brother", "sister", "god", "gods", "church", "priest",
			"lord", "land", "field", "wood", "stone", "iron", "price", "buy",
			"sell", "pay", "owe", "debt", "fight", "war", "dead", "died",
			"sick", "fine", "sorry", "yes", "aye", "nay", "old", "young",
			"today", "yesterday", "tomorrow", "year", "winter", "summer"]:
			_vocab[s] = true
	if _vocab.has(w):
		return true
	for nm in world.lore.all_names:
		if nm.to_lower() == w:
			return true
	for nm in world.lore.all_towns:
		if nm.to_lower() == w:
			return true
	return false

## The reply. Returns the words plus what saying it did to how they see you.
##
## Replies are assembled from fragments — a good's name, a verdict, a report of their
## own state — so plenty of them began in the middle of a sentence ("grain is to be
## had, at a price"). Every one passes through here, so the capital goes on here, once,
## rather than at nineteen return statements.
static func reply(world, id: int, utt: Dictionary, asker_name: String) -> Dictionary:
	var r: Dictionary = _reply(world, id, utt, asker_name)
	var t: String = str(r.get("text", ""))
	if t != "":
		r["text"] = t.substr(0, 1).to_upper() + t.substr(1)
	return r

static func _reply(world, id: int, utt: Dictionary, asker_name: String) -> Dictionary:
	var people: SimPeople = world.people
	var rng: SimRng = world.rng
	var cold: bool = false
	var o: Variant = people.op_get(id, asker_name)
	if o != null and (float(o["v"]) < -0.4 or (int(o["t"]) & SimTag.DANGEROUS)):
		cold = true

	# Asking the same thing again is a different event from asking it. How much of it
	# they will take is their temper, what they think of you and how hungry they are —
	# numbers that were already there for other reasons.
	var rec: Dictionary = utt.get("rec", {})
	var again: int = int(rec.get("again", 0))
	var tol: float = float(utt.get("patience", 1.0))
	if again > 0 and int(utt["topic"]) != TOPIC_NONE and int(utt["stance"]) == ST_NEUTRAL:
		var push: float = float(again) - tol
		if push >= 2.0:
			# pushed past what they will stand. This ends the conversation, which is a
			# consequence and not a failure to answer.
			return {"text": str(rng.pick([
				"Enough. I have work.",
				"You are not listening, and I am done.",
				"Ask someone else.",
			])), "dv": -0.35, "anger": 0.35, "leave": true}
		if push >= 0.0:
			return {"text": str(rng.pick([
				"I have told you that already.",
				"You asked me that. The answer has not changed.",
				"Again? I said what I know.",
			])), "dv": -0.12, "anger": 0.18}
		# within their patience: they repeat themselves, but they notice
		var r0: Dictionary = _answer(world, id, utt, asker_name, o, cold)
		r0["text"] = str(rng.pick([
			"As I said, ", "I told you — ", "Same as before. ",
		])) + str(r0["text"])
		r0["dv"] = float(r0.get("dv", 0.0)) - 0.04
		r0["anger"] = float(r0.get("anger", 0.0)) + 0.05
		return r0

	var r: Dictionary = _answer(world, id, utt, asker_name, o, cold)
	return _coloured(world, id, r, int(rec.get("n", 1)))

## How they are feeling comes through in the delivery, not as a separate sentence. This
## reads L2, so a man who cannot feel his own grief is curt and would tell you it is
## because he is angry.
static func _coloured(world, id: int, r: Dictionary, turns: int) -> Dictionary:
	var people: SimPeople = world.people
	if bool(r.get("plain", false)):
		return r
	var f: PackedFloat32Array = people.felt_feel(id)
	var t: String = str(r["text"])
	if f[DEF.EM_ANGER] > 0.45:
		r["text"] = t.rstrip(".") + "."        # clipped: nothing volunteered
	elif f[DEF.EM_FEAR] > 0.5:
		r["text"] = t + " Keep your voice down."
	elif f[DEF.EM_LONELY] > 0.5 and turns <= 2:
		r["text"] = t + " Stay and talk, if you have the time."
	elif f[DEF.EM_JOY] > 0.5 and turns <= 3:
		r["text"] = t + " It is a fair day for it."
	elif f[DEF.EM_GRIEF] > 0.5:
		r["text"] = t + " Forgive me, my mind is elsewhere."
	return r

static func _answer(world, id: int, utt: Dictionary, asker_name: String,
		o: Variant, cold: bool) -> Dictionary:
	var people: SimPeople = world.people
	var rng: SimRng = world.rng

	if float(utt["strange"]) > 0.55:
		return {"text": str(rng.pick([
			"I do not know those words.",
			"You talk like no one from this coast.",
			"That means nothing here. Are you well?",
			"Say that again in plain speech.",
		])), "tag": SimTag.STRANGE, "dv": -0.1}

	match int(utt["stance"]):
		ST_HOSTILE:
			return {"text": str(rng.pick([
				"Say that again and we will see.",
				"You threaten me in my own town?",
				"Get away from me.",
			])), "tag": SimTag.DANGEROUS, "dv": -0.9, "fear": 0.4, "anger": 0.5}
		ST_WARM:
			return {"text": str(rng.pick(["That is kindly said.", "Well met, then."])),
				"dv": 0.3, "joy": 0.1}
		ST_BOAST:
			if people.trait_of(id, DEF.TR_GREED) > 0.55:
				return {"text": "Then you can pay for what you want.", "tag": SimTag.RICH, "dv": 0.1}
			return {"text": "Big words travel badly here.", "dv": -0.2}
		ST_GREET:
			return _greeting(world, id, asker_name, o, cold)

	match int(utt["topic"]):
		TOPIC_SELF:
			# straight out of L3 — and wrong exactly as often as they are wrong about
			# themselves
			if cold:
				return {"text": "That is my own business.", "dv": -0.05}
			return {"text": people.conscious_report(id) + ".", "dv": 0.15}

		TOPIC_PERSON:
			var nm: String = str(utt["subject"])
			if nm == people.given_name[id]:
				return {"text": "That is my own name. What of it?", "dv": 0.0}
			var op: Variant = people.op_get(id, nm)
			if op == null:
				return {"text": "I have never heard of them.", "dv": 0.0}
			var v: float = float(op["v"])
			var verdict: String = "I know the name and little else"
			if v < -0.8:
				verdict = "I would not turn my back on them"
			elif v < -0.2:
				verdict = "I have no good word for them"
			elif v > 0.8:
				verdict = "They have been good to this town"
			elif v > 0.2:
				verdict = "Well enough, as far as I know"
			var tg: PackedStringArray = SimTag.tag_list(int(op["t"]))
			var tail: String = " — they say " + ", ".join(tg) if not tg.is_empty() else ""
			# and they will tell you how sure they are, which is the honest part
			var hedge: String = ". Mind, it is only talk." if float(op["c"]) < 0.3 else "."
			return {"text": verdict + tail + hedge, "dv": 0.05}

		TOPIC_TOWN:
			var tn: String = str(utt["subject"])
			var got: Variant = null
			for b in people.beliefs[id]:
				if str(b["text"]).contains(tn):
					got = b
					break
			if got == null:
				return {"text": "I have not been to " + tn + ".", "dv": 0.0}
			var lead: String = "I saw it myself. " if int(got["hops"]) == 0 else "Word is, "
			return {"text": lead + str(got["text"]), "dv": 0.05}

		TOPIC_GOOD:
			var g: String = str(utt["subject"])
			var t: int = people.at[id]
			var gi: int = SimJob.GOODS.find(g)
			if t < 0 or gi < 0:
				return {"text": "You would have to ask in a market.", "dv": 0.0}
			var have: float = world.stock_of(t, gi)
			return {"text": g + " is " + ("scarce here, and dear with it." if have < 0.25
				else ("common enough here." if have > 0.6 else "to be had, at a price.")), "dv": 0.05}

		TOPIC_HERE:
			return _here(world, id)
		TOPIC_RULER:
			return _ruler(world, id)
		TOPIC_NAME:
			return _who_are_you(world, id, cold)
		TOPIC_FAITH:
			return _faith(world, id, cold, str(utt["subject"]) == "place")
		TOPIC_KIN:
			return _kin(world, id, cold)
		TOPIC_AGE:
			return {"text": "%d winters." % people.winters(id, world.day), "dv": 0.05}
		TOPIC_WAY:
			return _way(world, id, str(utt["subject"]))
		TOPIC_NEED:
			return _need(world, id, str(utt["subject"]))
		TOPIC_TAX:
			return _tax(world, id)
		TOPIC_PACT:
			return _pact(world, id)
		TOPIC_SAID:
			return _said(world, id, int(str(utt["subject"])))
		TOPIC_NEWS:
			# Gossip belongs HERE, to the question that asked for it — not as the
			# catch-all it used to be, which answered "where are we?" with a rumour.
			return _news(world, id)
		TOPIC_YESTERDAY:
			return _yesterday(world, id)
		TOPIC_TIME:
			return _time(world)
		TOPIC_ASKABLE:
			return _askable(world, id)

		TOPIC_WORK:
			var jl: String = SimJob.label_of(people.job[id])
			var worth: float = people.worth(id)
			var how: String = " and it keeps me poor" if people.cls[id] == DEF.CLS_POOR \
				else (" and it has been good to me" if people.cls[id] == DEF.CLS_RICH else "")
			var trade: String = "No trade worth the name." if people.job[id] == 255 \
				else "I am a " + jl + how + "."
			# AND WHAT HE IS DOING WITH HIS HANDS RIGHT NOW.
			#
			# Asked about his work, a man gave his trade and his class and nothing
			# about the day he was having, because until the work became physical
			# there was no day to report: a farmer at noon in high summer and a
			# farmer at midnight in winter were the same row. `SimWork.doing` reads
			# the stage of his shift and what is in his hands, so the answer is the
			# thing the player can see him doing — which is the only kind of answer
			# this project allows.
			var now: String = SimWork.doing(world, id)
			if now != "":
				trade += " Just now I am " + now + "."
			# AND WHETHER HE WANTS SOMETHING DONE, which is the question that was not
			# being answered at all.
			#
			# A man could be standing there with four bread wanted by Thursday and
			# sixteen copper to pay for it, and asked for work he would say "I am a
			# miner." The errand existed, it was on the book, it was raised by him and
			# addressed to nobody — and the only way to find it was the journal, which
			# is the interface reading the ledger over the player's shoulder. Nothing a
			# player could SAY would surface it. That is the difference between a world
			# where people want things and a quest list with a man standing next to it.
			var mine: Variant = _own_offer(world, id)
			if mine == null:
				return {"text": trade, "dv": 0.1}
			var errand: Dictionary = mine
			return {"text": "%s As it happens, %s I would pay %d copper." % [trade,
				_errand_words(world, errand),
				roundi(float(errand["pay"]) * 100.0)], "dv": 0.1}

	# Nothing recognised. This used to fall through to a rumour, so every question the
	# parser could not read was answered with an unrelated piece of gossip — which is
	# what made the whole system read as witless. A person who did not follow you says
	# so, and a question gets told where the edge of their knowledge is.
	if bool(utt.get("q", false)):
		return {"text": str(rng.pick([
			"I do not take your meaning.",
			"That is beyond me. ",
			"You will have to ask that plainer.",
		])).strip_edges() + " " + _edge(world, id), "dv": 0.0}
	return {"text": str(rng.pick([
		"Aye.",
		"As you say.",
		"Mm.",
		"If you say so.",
	])), "dv": 0.0}

## What this particular person can be asked, which is not the same list for everyone: a
## head of a town knows who holds it because he does, a priest will talk about the
## creed, and a man with no trade will not offer his. Saying the boundary out loud is
## better than guessing wrong, and it is honest about what the simulation holds.
static func _edge(world, id: int) -> String:
	var people: SimPeople = world.people
	var can: PackedStringArray = ["this place", "folk here"]
	if people.job[id] != 255:
		can.append("my trade")
	if people.faith[id] != null:
		can.append("what I hold to")
	if people.hh[id] >= 0:
		can.append("my house")
	if world.player >= 0:
		for p in world.pacts:
			if int(p["from"]) == id and int(p["to"]) == world.player \
				and int(p["state"]) == SimPact.TAKEN:
				can.append("what you promised me")
				break
	can.append("the news")
	return "Ask me of " + _list(can) + "."

static func _list(a: PackedStringArray, joiner: String = "or") -> String:
	if a.is_empty():
		return ""
	if a.size() == 1:
		return a[0]
	var head: PackedStringArray = a.slice(0, a.size() - 1)
	return ", ".join(head) + " " + joiner + " " + a[a.size() - 1]

## The errand this person has standing and unclaimed, if any.
##
## Theirs, open, and not already past its day. `SimPact.offers_for` cannot answer this:
## it asks what is available to a TAKER standing in a town, which is the journal's
## question. This is the speaker's own question — what do I want done — and it is what
## a man would have in mind when somebody asks him for work.
## What this person saw or heard YESTERDAY, and nothing else.
##
## `TOPIC_NEWS` answers with whatever is loudest in them whenever it happened, which is
## why it would answer "what happened yesterday" with a killing from a season ago. This
## is scoped to the day, it keeps what they SAW apart from what they were TOLD, and when
## they have nothing from yesterday it says so rather than reaching further back —
## which is the whole point of the question as a test. Astra's assessment: ask three
## people and each should answer from what they saw, heard and stood to lose, and
## somebody who was told nothing should be able to say they do not know.
static func _yesterday(world, id: int) -> Dictionary:
	var people: SimPeople = world.people
	var when: int = world.day - 1
	var saw: Array = []
	var told: Array = []
	# The one that leads the answer, kept whole so the listener can come away holding
	# it rather than just having heard a sentence about it.
	var lead_b: Variant = null
	for b in people.beliefs[id]:
		if int(b["day"]) != when:
			continue
		if int(b["hops"]) == 0:
			if saw.is_empty():
				lead_b = b
			saw.append(str(b["text"]))
		else:
			if told.is_empty() and lead_b == null:
				lead_b = b
			told.append(str(b["text"]))
	var bits: PackedStringArray = PackedStringArray()
	if not saw.is_empty():
		bits.append("I saw it myself. " + str(saw[0]))
	if not told.is_empty():
		bits.append(("They are saying " if saw.is_empty() else "And ") + str(told[0]))
	# Their own day either way, because what a person did yesterday is a thing they
	# certainly know, and it is what they stood to lose in the counted sense.
	var own: String = _own_day(world, id)
	if bits.is_empty():
		return {"text": "Nothing I know of. " + own, "dv": 0.0}
	bits.append(own)
	var out: Dictionary = {"text": " ".join(bits), "dv": 0.05}
	if lead_b != null:
		out["told"] = {"fact": int(lead_b["fact"]), "text": str(lead_b["text"]),
			"hops": int(lead_b["hops"])}
	return out

## A person's own yesterday, out of their row. Nothing invented: hunger, the trade they
## hold, and whether they have something wanting doing.
static func _own_day(world, id: int) -> String:
	var people: SimPeople = world.people
	if people.need_of(id, DEF.ND_HUNGER) > 0.6:
		return "I went without, if you want the truth of it."
	var mine: Variant = _own_offer(world, id)
	if mine != null:
		return "I have something wanting doing and nobody to do it."
	if people.job[id] != 255:
		# A trade label is a role, not a place: "I was at the brewer" is not English.
		return "I did a %s's work, same as always." % SimJob.label_of(people.job[id])
	return "I kept to the house."

static func _own_offer(world, id: int) -> Variant:
	for p in world.pacts:
		if int(p["from"]) != id or int(p["state"]) != SimPact.OPEN:
			continue
		if world.day > int(p["due"]):
			continue
		return p
	return null

## An errand said the way a person would say it, rather than as a row of fields.
##
## Per kind, because "4 hand by day 304" is not something anybody has ever said. The
## carrying case names the town, since that is the whole of what makes it different
## work from the other two.
static func _errand_words(world, p: Dictionary) -> String:
	var qty: int = int(p["qty"])
	var due: int = int(p["due"])
	match str(p["kind"]):
		"bread":
			return "I want %d bread brought to me by day %d, and" % [qty, due]
		"hand":
			return "I want a hand at the tun by day %d, and" % due
		"haul":
			var g: int = int(p.get("good", -1))
			var what: String = SimJob.GOODS[g] if g >= 0 and g < SimJob.NGOOD else "a load"
			return "I want %s carried to %s by day %d, and" % [what,
				str(world.towns[int(p["dest"])]["name"]), due]
	return "I want %d %s by day %d, and" % [qty, str(p["kind"]), due]
