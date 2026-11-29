class_name SimVoice
extends RefCounted

## The words a culture gives you for what is happening inside you.
##
## Two variants of each, because a person inherits one of them from a parent along
## with everything else. Nobody on this island says "I am sad"; they say the thing
## their people say, and a Mirefolk widow and a Salt Guild factor do not grieve in the
## same language even when the number underneath is identical.

const WORDS: Array[Dictionary] = [
	{   # ashani
		"fear": ["the ash is coming for me", "I have seen the mountain angry"],
		"anger": ["there is a debt owed me", "my blood is hot with it"],
		"grief": ["the fire has gone out of it", "I carry a dead weight up the slope"],
		"shame": ["I have burned what I was given", "the smoke knows what I did"],
		"joy": ["the vents are warm and so am I", "this is a good season to be alive"],
		"lonely": ["I speak and the ash takes it", "no one has said my name in days"],
	},
	{   # freehold
		"fear": ["I do not sleep easy", "something is coming over the fields"],
		"anger": ["I will not be used so", "that one has wronged me and knows it"],
		"grief": ["the house is too quiet", "I keep setting a place that is not needed"],
		"shame": ["I cannot look the neighbours in the face", "I did a poor thing and it is known"],
		"joy": ["the barn is full and the children are fed", "I would not trade this day"],
		"lonely": ["the road is empty both ways", "I talk to the stock for company"],
	},
	{   # mire
		"fear": ["the water is wrong this year", "there is something past the reeds"],
		"anger": ["the mire remembers what was done", "I am owed and the owing sits in me"],
		"grief": ["the fen took him and gave nothing back", "I am heavy as wet reed"],
		"shame": ["I have muddied my own water", "the fen saw it even if none did"],
		"joy": ["the reeds are singing, so am I", "the water is clean and so is my mind"],
		"lonely": ["I have been talking to the birds", "no boat has come by in a long while"],
	},
	{   # clan
		"fear": ["my hands are not steady on the stone", "there is ill on the high road"],
		"anger": ["this will be answered in kind", "the clan does not forget a slight"],
		"grief": ["the cairn has another stone in it", "I am less than I was"],
		"shame": ["I have dishonoured my own name", "my people will hear of it"],
		"joy": ["the heights are clear and my feet are sure", "there is strength in me today"],
		"lonely": ["I am far from my own", "the wind is the only voice up here"],
	},
	{   # guild
		"fear": ["the accounts will not come out right", "I have creditors and worse"],
		"anger": ["someone will pay the difference", "I have been cheated and I know by whom"],
		"grief": ["the ledger has a line I cannot close", "nothing balances since"],
		"shame": ["my name is worth less than it was", "word will travel and it should not"],
		"joy": ["the margin is good and the sea is calm", "everything is paid and paid well"],
		"lonely": ["no one is buying and no one is talking", "I keep my own company, badly"],
	},
]

static func say(culture: int, emo_name: String, variant: int) -> String:
	var d: Dictionary = WORDS[clampi(culture, 0, WORDS.size() - 1)]
	var opts: Array = d.get(emo_name, ["nothing I can put a name to"])
	return str(opts[variant % opts.size()])
