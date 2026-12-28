class_name QrCode
extends RefCounted
## Liten QR-generator (byte-läge, felkorrigering L, version 1–5 = upp till 106 tecken).
## Egen kod, inga beroenden, fungerar offline och i exporterat spel.

const DATA: Array[int] = [19, 34, 55, 80, 108]
const EC: Array[int] = [7, 10, 15, 20, 26]

static var _exp := PackedInt32Array()
static var _log := PackedInt32Array()


static func _tables() -> void:
	if _exp.size():
		return
	_exp.resize(512)
	_log.resize(256)
	var x := 1
	for i in 255:
		_exp[i] = x
		_log[x] = i
		x <<= 1
		if x & 0x100:
			x ^= 0x11d
	for i in range(255, 512):
		_exp[i] = _exp[i - 255]


static func _mul(a: int, b: int) -> int:
	return 0 if a == 0 or b == 0 else _exp[_log[a] + _log[b]]


static func _ecc(data: PackedByteArray, n: int) -> PackedByteArray:
	var gen := PackedInt32Array([1])
	for i in n:
		var ng := PackedInt32Array()
		ng.resize(gen.size() + 1)
		for j in gen.size():
			ng[j] ^= gen[j]
			ng[j + 1] ^= _mul(gen[j], _exp[i])
		gen = ng
	var rem := PackedInt32Array()
	rem.resize(n)
	for d in data:
		var f := d ^ rem[0]
		for j in n - 1:
			rem[j] = rem[j + 1] ^ _mul(gen[j + 1], f)
		rem[n - 1] = _mul(gen[n], f)
	var out := PackedByteArray()
	for r in rem:
		out.append(r)
	return out


## Returnerar en matris [rad][kolumn] av bool (true = mörk), utan marginal.
static func encode(text: String) -> Array:
	_tables()
	var bytes := text.to_utf8_buffer()
	var ver := 0
	while ver < 5 and DATA[ver] < bytes.size() + 2:
		ver += 1
	if ver == 5:
		return []
	var bits: Array[int] = []
	var put := func(v: int, n: int) -> void:
		for i in range(n - 1, -1, -1):
			bits.append((v >> i) & 1)
	put.call(4, 4)
	put.call(bytes.size(), 8)
	for b in bytes:
		put.call(b, 8)
	put.call(0, mini(4, DATA[ver] * 8 - bits.size()))
	while bits.size() % 8:
		bits.append(0)
	var data := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var v := 0
		for j in 8:
			v = v << 1 | bits[i + j]
		data.append(v)
	var pad := 0xEC
	while data.size() < DATA[ver]:
		data.append(pad)
		pad = 0x11 if pad == 0xEC else 0xEC
	var all := data + _ecc(data, EC[ver])
	var n := 17 + 4 * (ver + 1)
	var m := []
	var fixed := []
	for y in n:
		var r1 := []
		r1.resize(n)
		r1.fill(false)
		m.append(r1)
		fixed.append(r1.duplicate())
	var setf := func(x: int, y: int, v: bool) -> void:
		if x >= 0 and y >= 0 and x < n and y < n:
			m[y][x] = v
			fixed[y][x] = true
	for c in [[3, 3], [n - 4, 3], [3, n - 4]]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var k := maxi(absi(dx), absi(dy))
				setf.call(c[0] + dx, c[1] + dy, k != 2 and k != 4)
	if ver > 0:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				setf.call(n - 7 + dx, n - 7 + dy, maxi(absi(dx), absi(dy)) != 1)
	for i in range(8, n - 8):
		setf.call(i, 6, i % 2 == 0)
		setf.call(6, i, i % 2 == 0)
	_format(m, fixed, n, 0)
	# data i sicksack
	var bi := 0
	var x := n - 1
	while x > 0:
		if x == 6:
			x -= 1
		for k in n:
			var up := ((x + 1) & 2) == 0
			var y := n - 1 - k if up else k
			for dx in 2:
				if not fixed[y][x - dx]:
					var on := false
					if bi < all.size() * 8:
						on = (all[bi >> 3] >> (7 - (bi & 7))) & 1 == 1
					m[y][x - dx] = on
					bi += 1
		x -= 2
	var best := []
	var best_p := 1 << 30
	for mask in 8:
		var t := []
		for y in n:
			t.append(m[y].duplicate())
		for y in n:
			for xx in n:
				if not fixed[y][xx] and _mask(mask, xx, y):
					t[y][xx] = not t[y][xx]
		_format(t, fixed, n, mask)
		var p := _penalty(t, n)
		if p < best_p:
			best_p = p
			best = t
	return best


static func _mask(k: int, x: int, y: int) -> bool:
	match k:
		0: return (x + y) % 2 == 0
		1: return y % 2 == 0
		2: return x % 3 == 0
		3: return (x + y) % 3 == 0
		4: return (x / 3 + y / 2) % 2 == 0
		5: return x * y % 2 + x * y % 3 == 0
		6: return (x * y % 2 + x * y % 3) % 2 == 0
	return ((x + y) % 2 + x * y % 3) % 2 == 0


static func _format(m: Array, fixed: Array, n: int, mask: int) -> void:
	var d := 1 << 3 | mask # nivå L = 01
	var rem := d
	for i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	var bits := (d << 10 | rem) ^ 0x5412
	var s := func(x: int, y: int, i: int) -> void:
		m[y][x] = (bits >> i) & 1 == 1
		fixed[y][x] = true
	for i in 6:
		s.call(8, i, i)
	s.call(8, 7, 6)
	s.call(8, 8, 7)
	s.call(7, 8, 8)
	for i in range(9, 15):
		s.call(14 - i, 8, i)
	for i in 8:
		s.call(n - 1 - i, 8, i)
	for i in range(8, 15):
		s.call(8, n - 15 + i, i)
	m[n - 8][8] = true
	fixed[n - 8][8] = true


static func _penalty(t: Array, n: int) -> int:
	var p := 0
	var dark := 0
	for y in n:
		var rx := 0
		var ry := 0
		for x in n:
			dark += int(t[y][x])
			rx = rx + 1 if x > 0 and t[y][x] == t[y][x - 1] else 1
			ry = ry + 1 if x > 0 and t[x][y] == t[x - 1][y] else 1
			p += 3 if rx == 5 else (1 if rx > 5 else 0)
			p += 3 if ry == 5 else (1 if ry > 5 else 0)
			if x > 0 and y > 0 and t[y][x] == t[y][x - 1] and t[y][x] == t[y - 1][x] and t[y][x] == t[y - 1][x - 1]:
				p += 3
	return p + absi(dark * 20 - n * n * 10) / (n * n) * 10


static func image(text: String, scale := 8) -> Image:
	var m := encode(text)
	var n := m.size() + 8
	var im := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	for y in m.size():
		for x in m.size():
			if m[y][x]:
				im.set_pixel(x + 4, y + 4, Color.BLACK)
	im.resize(n * scale, n * scale, Image.INTERPOLATE_NEAREST)
	return im


## QR med halvblock, svart på vitt, läsbar i Terminal och PowerShell.
static func terminal(text: String) -> String:
	var m := encode(text)
	var n := m.size()
	var at := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < n and y < n and m[y][x]
	var out := ""
	for y in range(-2, n + 2, 2):
		out += "\u001b[30;107m"
		for x in range(-2, n + 2):
			var a: bool = at.call(x, y)
			var b: bool = at.call(x, y + 1)
			out += "█" if a and b else ("▀" if a else ("▄" if b else " "))
		out += "\u001b[0m\n"
	return out
