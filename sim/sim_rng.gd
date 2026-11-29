class_name SimRng
extends RefCounted

## Seeded, serialisable, deterministic random source — xoshiro128** on four 32-bit words.
##
## The HTML prototype called Math.random() directly, so no run was ever reproducible:
## every bug was "I saw this once" and every measurement was a sample of a distribution
## that could not be drawn again. Everything in sim/ draws from an instance of this, and
## nothing in sim/ ever calls randf() or randi().
##
## 32-bit words on purpose: every intermediate stays far inside int64, so there is no
## overflow behaviour to reason about and the stream is identical on every platform.

const M: int = 0xFFFFFFFF

var _s: PackedInt64Array = PackedInt64Array([1, 2, 3, 4])

func _init(seed_text: String = "vellmark") -> void:
	seed_from(seed_text)

## Seed from a human-readable string, so runs can be named and spoken about.
func seed_from(seed_text: String) -> void:
	var h: int = 0x811C9DC5
	for i in seed_text.length():
		h = (h ^ seed_text.unicode_at(i)) & M
		h = (h * 16777619) & M
	var c: int = h
	for i in 4:
		c = (c + 0x9E3779B9) & M
		_s[i] = _mix32(c)
	# all-zero state is a fixed point of the generator
	if _s[0] == 0 and _s[1] == 0 and _s[2] == 0 and _s[3] == 0:
		_s[0] = 0x1234567
	# discard the first few, which correlate with a weak seed
	for i in 12:
		next_u32()

func _mix32(x: int) -> int:
	var z: int = x
	z = ((z ^ (z >> 16)) * 0x21F0AAAD) & M
	z = ((z ^ (z >> 15)) * 0x735A2D97) & M
	return (z ^ (z >> 15)) & M

func _rotl(x: int, k: int) -> int:
	return ((x << k) | (x >> (32 - k))) & M

func next_u32() -> int:
	var s1: int = _s[1]
	var result: int = (_rotl((s1 * 5) & M, 7) * 9) & M
	var t: int = (s1 << 9) & M
	_s[2] ^= _s[0]
	_s[3] ^= _s[1]
	_s[1] ^= _s[2]
	_s[0] ^= _s[3]
	_s[2] ^= t
	_s[3] = _rotl(_s[3], 11)
	return result

## [0, 1)
func f() -> float:
	return float(next_u32()) / 4294967296.0

## [0, n)
func i(n: int) -> int:
	if n <= 1:
		return 0
	return next_u32() % n

## [lo, hi)
func rf(lo: float, hi: float) -> float:
	return lo + (hi - lo) * f()

func chance(p: float) -> bool:
	return f() < p

func pick(a: Array) -> Variant:
	if a.is_empty():
		return null
	return a[i(a.size())]

## Sum of three draws, scaled — a cheap bell for traits, so most people are ordinary
## and the extremes are rare rather than uniform.
func bell() -> float:
	return (f() + f() + f()) / 3.0

func state() -> PackedInt64Array:
	return _s.duplicate()

func restore(s: PackedInt64Array) -> void:
	if s.size() == 4:
		_s = s.duplicate()
