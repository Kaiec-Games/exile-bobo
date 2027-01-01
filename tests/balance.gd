extends SceneTree
## Numbers from bot matches, to tune by. One line of JSON per match; tests/balance.sh runs several processes and sums up.
##   godot --headless --path . --fixed-fps 60 -s tests/balance.gd -- 1 2 3     (seeds)
var pending := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_match(int(a))

func _match(s: int) -> void:
	pending += 1
	var v := SubViewport.new()
	v.own_world_3d = true
	root.add_child(v)
	var m := MatchSim.new()
	v.add_child(m)
	m.setup(s, [], 1)
	var n := {}
	var last := {}   # actor -> weapon that hit it last
	m.event.connect(_count.bind(m, n, last))
	m.start()

func _add(n: Dictionary, k: String) -> void:
	n[k] = n.get(k, 0) + 1

func _count(e: Dictionary, m: MatchSim, n: Dictionary, last: Dictionary) -> void:
	match e.type:
		"laid", "hatch", "stomp", "egg_kick":
			_add(n, e.type)
		"egg_taken":
			_add(n, "carried own" if e.egg == e.actor else "stolen")
		"egg_lost":
			_add(n, "egg lost: " + e.how + (" (by others)" if e.by >= 0 else ""))
		"hit":
			if e.by >= 0: last[e.actor] = e.get("weapon", m.actors[e.by].weapon)
		"fire":
			if e.weapon == Rules.Weapon.BOMB: _add(n, "bombs placed")
		"bomb_taken":
			_add(n, "bombs taken")
		"blast":
			_add(n, "blasts")
		"pickup":
			if e.loot.type == "weapon":
				_add(n, "found " + Rules.WEAPONS[e.loot.id].name)
		"down", "out":
			if e.by >= 0 and last.has(e.actor):
				_add(n, "knocked out by " + Rules.WEAPONS[last[e.actor]].name)
			elif e.by < 0:
				_add(n, "fell" if e.get("fell", false) else ("own bomb" if e.get("own", false) else "drowned"))
			last.erase(e.actor)
		"over":
			if m.actors[e.winner].chick:
				_add(n, "chick won")
			n["seconds"] = int(m.time)
			print("JSON" + JSON.stringify(n))
			pending -= 1
			if pending == 0:
				quit()
