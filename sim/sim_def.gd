class_name SimDef
extends RefCounted

## Names, indices and constants shared across sim/. Nothing here holds state.
##
## The index constants exist because simulation state is stored in flat packed arrays
## (see sim_people.gd), so every field access is an integer offset. Writing TR_GREED
## instead of 1 is the whole difference between that layout being maintainable and not.

# ---- time -------------------------------------------------------------------
const TICKS_PER_DAY: int = 300
const SEASON_DAYS: int = 6
const YEAR_DAYS: int = SEASON_DAYS * 4
const SEASONS: PackedStringArray = ["spring", "summer", "autumn", "winter"]

# ---- traits -----------------------------------------------------------------
const TRAITS: PackedStringArray = ["aggression", "greed", "loyalty", "curiosity", "honesty", "nerve"]
const NTRAIT: int = 6
## Names in the same order as TR_*, so temperament can be handed to anything that
## needs to read it rather than index it.
const TRAIT_NAMES: PackedStringArray = ["aggression", "greed", "loyalty",
	"curiosity", "honesty", "nerve"]
const TR_AGGRESSION: int = 0
const TR_GREED: int = 1
const TR_LOYALTY: int = 2
const TR_CURIOSITY: int = 3
const TR_HONESTY: int = 4
const TR_NERVE: int = 5

# ---- needs ------------------------------------------------------------------
const NEEDS: PackedStringArray = ["hunger", "coin", "rest", "fear"]
const NNEED: int = 4
const ND_HUNGER: int = 0
const ND_COIN: int = 1
const ND_REST: int = 2
const ND_FEAR: int = 3

# ---- emotions ---------------------------------------------------------------
## Fear lives in needs, not here, because it drives movement directly. The other five
## colour choice rather than forcing it.
const EMOS: PackedStringArray = ["fear", "anger", "grief", "shame", "joy", "lonely"]
const NEMO: int = 6
const EM_FEAR: int = 0
const EM_ANGER: int = 1
const EM_GRIEF: int = 2
const EM_SHAME: int = 3
const EM_JOY: int = 4
const EM_LONELY: int = 5
## How fast each one lets go. Joy burns off; grief does not. These numbers are the
## reason a death is still shaping a person's choices two years later.
const EMO_DECAY: PackedFloat32Array = [0.0018, 0.0011, 0.00028, 0.0007, 0.0016, 0.0006]

# ---- appetites --------------------------------------------------------------
const APPS: PackedStringArray = ["drink", "company", "standing", "lust"]
const NAPP: int = 4
const AP_DRINK: int = 0
const AP_COMPANY: int = 1
const AP_STANDING: int = 2
const AP_LUST: int = 3

# ---- class ------------------------------------------------------------------
const CLS_POOR: int = 0
const CLS_MIDDLING: int = 1
const CLS_RICH: int = 2
const CLS_NAMES: PackedStringArray = ["poor", "middling", "rich"]

# ---- orientation ------------------------------------------------------------
const OR_OTHER: int = 0
const OR_SAME: int = 1
const OR_BOTH: int = 2

# ---- life stage -------------------------------------------------------------
const STAGE_CHILD: int = 0
const STAGE_ADULT: int = 1
const STAGE_ELDER: int = 2
const COMES_OF_AGE: int = 14
const ELDER_AT: int = 52

const NONE: int = -1

static func season_of(day: int) -> String:
	return SEASONS[int(float((day - 1) % YEAR_DAYS) / float(SEASON_DAYS))]

static func clampf01(v: float) -> float:
	return clampf(v, 0.0, 1.0)
