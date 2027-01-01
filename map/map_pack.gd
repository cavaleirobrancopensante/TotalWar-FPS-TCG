class_name MapPack
extends RefCounted
## Reads the tile files made by tools/map (see write_pack in common.py). Safe to read from worker threads.

var _f: FileAccess
var _index := {}
var _lock := Mutex.new()

func _init(path: String) -> void:
	_f = FileAccess.open(path, FileAccess.READ)
	if _f == null:
		push_error("Map file missing: " + path)
		return
	_f.get_32()
	var n := _f.get_32()
	var t := _f.get_buffer(n * 16).to_int32_array()
	for i in n:
		_index[t[i * 4]] = Vector3i(t[i * 4 + 1], t[i * 4 + 2], t[i * 4 + 3])

static func key(z: int, x: int, y: int) -> int:
	return (z << 24) | (x << 12) | y

func has_tile(z: int, x: int, y: int) -> bool:
	return _index.has(key(z, x, y))

func read(z: int, x: int, y: int) -> PackedByteArray:
	var e = _index.get(key(z, x, y))
	if e == null:
		return PackedByteArray()
	_lock.lock()
	_f.seek(e.x)
	var b := _f.get_buffer(e.y)
	_lock.unlock()
	return b

## For packs whose tiles are compressed (everything but the relief, which is already WebP).
func read_raw(z: int, x: int, y: int) -> PackedByteArray:
	var e = _index.get(key(z, x, y))
	if e == null:
		return PackedByteArray()
	return read(z, x, y).decompress(e.z, FileAccess.COMPRESSION_ZSTD)
