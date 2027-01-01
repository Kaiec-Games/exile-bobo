class_name RoomCode
extends RefCounted
## The code of a game that is played over the internet, and what follows from it: the name of the meeting place and the
## keys for everything said there. Strangers can listen at the meeting point, so the code itself is never sent.

const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" # 32, without the ones that look alike
const LENGTH := 8
const ROUNDS := 100000       # makes guessing codes slow

var place := ""              # all that others can see
var _lock: PackedByteArray
var _seal: PackedByteArray
var _crypto := Crypto.new()

static func fresh() -> String:
	var s := ""
	for b in Crypto.new().generate_random_bytes(LENGTH):
		s += LETTERS[b & 31]
	return s

static func clean(s: String) -> String:
	var out := ""
	for c in s.to_upper():
		if LETTERS.contains(c):
			out += c
	return out.left(LENGTH)

## Easier to read out: K7QM 4XRD
static func spaced(s: String) -> String:
	return s.left(4) + " " + s.substr(4)

func _init(code: String) -> void:
	var root := stretch(code.to_utf8_buffer(), "exile-dodo".to_utf8_buffer(), ROUNDS)
	place = _mac(root, "place".to_utf8_buffer()).slice(0, 16).hex_encode()
	_lock = _mac(root, "lock".to_utf8_buffer())
	_seal = _mac(root, "seal".to_utf8_buffer())

## PBKDF2 with SHA-256, first 32 bytes.
static func stretch(secret: PackedByteArray, salt: PackedByteArray, rounds: int) -> PackedByteArray:
	var u := _mac(secret, salt + PackedByteArray([0, 0, 0, 1]))
	var a := u.decode_s64(0)
	var b := u.decode_s64(8)
	var c := u.decode_s64(16)
	var d := u.decode_s64(24)
	var h := HMACContext.new()
	for i in rounds - 1:
		h.start(HashingContext.HASH_SHA256, secret)
		h.update(u)
		u = h.finish()
		a ^= u.decode_s64(0)
		b ^= u.decode_s64(8)
		c ^= u.decode_s64(16)
		d ^= u.decode_s64(24)
	u.encode_s64(0, a)
	u.encode_s64(8, b)
	u.encode_s64(16, c)
	u.encode_s64(24, d)
	return u

static func _mac(key: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, key)
	h.update(b)
	return h.finish()

## box: whom it is for; a message put into another box does not open.
func close(what: Dictionary, box: String) -> PackedByteArray:
	var b := var_to_bytes(what)
	var fill := 16 - b.size() % 16
	for i in fill:
		b.append(fill)
	var start := _crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _lock, start)
	var out := start + aes.update(b)
	aes.finish()
	return out + _mac(_seal, box.to_utf8_buffer() + out)

## Empty if it was not written by somebody with the same code.
func open(b: PackedByteArray, box: String) -> Dictionary:
	if b.size() < 64 or b.size() > 20000 or b.size() % 16 != 0:
		return {}
	var body := b.slice(0, -32)
	if not _crypto.constant_time_compare(_mac(_seal, box.to_utf8_buffer() + body), b.slice(-32)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _lock, body.slice(0, 16))
	var plain := aes.update(body.slice(16))
	aes.finish()
	var v: Variant = bytes_to_var(plain.slice(0, -plain[-1]))
	return v if v is Dictionary else {}
