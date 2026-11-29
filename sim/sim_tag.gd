class_name SimTag
extends RefCounted

## What people hang on a name, and how a piece of news turns into an opinion.
##
## Opinions are keyed by NAME, not by person id, and that is deliberate — it is the
## whole reason gossip matters. When a rumour drifts and swaps one name for another,
## the reputation lands on whoever the sentence now says did it. Nobody checks.

const TAGS: PackedStringArray = ["dangerous", "generous", "strange", "rich", "kinkiller",
	"liar", "outsider", "holy", "coward", "drunk", "lewd", "indebted",
	# Not a word anybody says about somebody — see `DEALT` below. It is last so the
	# bit positions of the twelve real tags do not move.
	"dealt with"]

const DANGEROUS: int = 1 << 0
const GENEROUS: int = 1 << 1
const STRANGE: int = 1 << 2
const RICH: int = 1 << 3
const KINKILLER: int = 1 << 4
const LIAR: int = 1 << 5
const OUTSIDER: int = 1 << 6
const HOLY: int = 1 << 7
const COWARD: int = 1 << 8
const DRUNK: int = 1 << 9
const LEWD: int = 1 << 10
const INDEBTED: int = 1 << 11
## You and this person have had dealings — a promise made, kept, part-kept or broken.
##
## Not a judgement, which is what every other tag here is. It is a statement about
## where the opinion CAME FROM: this one is first hand, out of something that happened
## between the two of you, rather than something you were told about a name.
##
## `_op_trim` weights it to survive, and that is the whole reason it exists. The
## grudge book already protects the negative half of this — "nobody forgets what they
## think of a man they are holding something against" — and the positive half had
## nothing, so a man could carry a load across the island into a starving town, be
## liked 0.160 better for it, and have his NAME trimmed out of the table of the man
## who hired him before two days were out. Measured: the asker`s eighteen slots were
## full and "You" was already gone.
##
## It is deliberately narrow. The thing this project already tried and reverted was
## protecting any name you have feelings about, which made a newly arrived stranger
## the cheapest entry in every full table — the one person the whole game is about.
## Having DEALT with somebody is narrow enough not to do that: it protects you in the
## table of the man you dealt with, and nowhere else.
const DEALT: int = 1 << 12

## How many names one person can hold an opinion about at once. A head full of
## strangers is not a head.
##
## Eighteen, not the twelve this was set at. Twelve was chosen when a person fell into
## talk once every forty minutes of the player's clock; they now meet somebody every
## twelve, and the project's own notes record the consequence twice — an opinion trimmed
## out from under a grudge, fixed by weighting the trim, and then "an opinion can still
## be trimmed out from under a kept promise", written down as seen rather than measured
## because it did not reproduce.
##
## It reproduces. Measured by playing: the player carries a load of grain across the
## island into a starving town, the asker's regard for them moves 0.000 -> 0.160, and
## two days later his opinion of their NAME reads 0.000 — so a man could like you for a
## job well done and be unable to say a word in your favour.
##
## The fix tried first was protecting an opinion by the affection held for that name,
## symmetric with the grudge weighting. It fixed this and broke the week probe, for a
## reason worth keeping: a newly arrived player has no relationship with anybody, so
## protecting every name you have feelings about makes the STRANGER the cheapest entry
## in every full table — the one person whose reputation the whole game is about. The
## cap itself was the thing that had gone stale, and it is the cap that moved.
const OPMAX: int = 18

static func tag_list(mask: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i in TAGS.size():
		if mask & (1 << i):
			out.append(TAGS[i])
	return out

## Reading a deed off a sentence. Order matters: the first match wins, so the worse
## readings are listed first.
## Returns [delta_to_opinion, tag_mask].
static func appraise(text: String) -> Array:
	if text.contains(" killed "):
		return [-1.6, DANGEROUS | KINKILLER]
	if text.contains(" carried ") and text.contains(" off"):
		return [-1.4, DANGEROUS]
	if text.contains(" robbed "):
		return [-0.85, DANGEROUS | LIAR]
	if text.contains(" struck ") or text.contains(" fought "):
		return [-0.5, DANGEROUS]
	if text.contains(" threatened "):
		return [-0.45, DANGEROUS]
	if text.contains(" fed the whole of "):
		return [1.4, GENEROUS | RICH]
	if text.contains(" fed "):
		return [0.7, GENEROUS]
	if text.contains(" ran from "):
		return [-1.0, COWARD]
	if text.contains(" was drunk again"):
		return [-0.6, DRUNK]
	if text.contains(" traded with "):
		return [0.25, 0]
	if text.contains(" died ") or text.contains(" found dead"):
		return [0.0, 0]
	return [0.0, 0]

## How loud a thing is. Decides what a person keeps when their head is full, and
## whether the news interrupts the rest of their day.
static func importance(text: String, valence: float) -> int:
	# The verbs keep their floors: how grave a killing is, is in the word.
	var least: int = 2
	# A person is what gets killed. A town eating its animals in a famine writes
	# "They killed 4 of the stock at Talrach", which took the murder floor of 9 and
	# then outranked everything anybody held — found by playing the game: three
	# residents of a starving town of fifty-six were asked for news and all three
	# answered with sheep, while the famine that caused the cull never came up at all.
	# What the cull is worth is what the caller said it was worth, which is -1.0.
	if text.contains(" killed ") and not text.contains("of the stock"):
		least = 9
	elif text.contains(" robbed ") or text.contains(" struck "):
		least = 6
	elif text.contains(" died ") or text.contains(" found dead"):
		least = 6
	elif text.contains(" fed ") or text.contains(" threatened "):
		least = 4
	elif absf(valence) > 0.0:
		least = 3
	# And then what the caller actually said it was worth, which this ignored except as
	# a test for zero.
	#
	# Every event the list did not name scored 3 however grave it was, so no new kind
	# of event could ever be important — which is the hand-written-list failure this
	# project has already recorded about the parser, in the layer that decides what
	# people talk about. Measured: a granary failing on a town of thirty-five was
	# weighted at -2.3 by the caller, scored 3 here, and all eight residents asked for
	# news answered with the same killing instead.
	return maxi(least, clampi(int(roundf(absf(valence) * 3.0)), 0, 9))
