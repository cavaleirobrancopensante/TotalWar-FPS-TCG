extends Node
## Finds the modules and passes the word round. Nothing here knows what any of them does.

var all: Array[GameModule] = []  # each one after those it needs
var main: Control
var _by_id := {}

func _ready() -> void:
	var waiting := {}
	for d in folders():
		var m: GameModule = load("res://modules/%s/module.gd" % d).new()
		m.id = d
		m.name = d
		waiting[d] = m
	while not waiting.is_empty():
		var moved := false
		for d: String in waiting.keys():
			if waiting[d].needs().all(func(n): return _by_id.has(n)):
				all.append(waiting[d])
				_by_id[d] = waiting[d]
				waiting.erase(d)
				moved = true
		if not moved:
			for d: String in waiting: push_warning("Left out %s: it needs %s." % [d, ", ".join(waiting[d].needs())]); waiting[d].free()
			break
	for m in all: add_child(m)
	for m in all: m.setup()

static func folders() -> Array:
	var out := []
	for d in ResourceLoader.list_directory("res://modules"):
		if d.ends_with("/") and ResourceLoader.exists("res://modules/%smodule.gd" % d): out.append(d.trim_suffix("/"))
	out.sort()
	return out

func has(id: String) -> bool: return _by_id.has(id)
func of(id: String) -> GameModule: return _by_id.get(id)

## A number, after every module has had its say.
func modify(what: String, x: float, about := {}) -> float:
	for m in all: x = m.modify(what, x, about)
	return x

func rumour(i: int) -> String:
	for m in all:
		var r := m.rumour(i)
		if r != "": return r
	return ""

func pins() -> Array:
	var out := []
	for m in all: out.append_array(m.pins())
	return out

## Content files of every module, in its own folder: files("stories") is modules/*/stories/*.json.
func files(kind: String) -> Array:
	var out := []
	for m in all:
		var dir := "res://modules/%s/%s" % [m.id, kind]
		if not DirAccess.dir_exists_absolute(dir): continue
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"): out.append(dir + "/" + f)
	return out
